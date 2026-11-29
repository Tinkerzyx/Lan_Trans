#include "IPDict.h"
#include <algorithm>
#include <cstring>
#include <memory>
#include <new>
#include <string>
#include <vector>

namespace {
// Wipe values and serialization temporaries on deallocation, including error
// paths and vector reallocations. Container types remain opaque across C ABI.
template<class T> struct WipingAllocator {
    using value_type = T;
    WipingAllocator() noexcept = default;
    template<class U> WipingAllocator(const WipingAllocator<U> &) noexcept {}
    template<class U> struct rebind { using other = WipingAllocator<U>; };
    T *allocate(size_t n) { return std::allocator<T>{}.allocate(n); }
    void deallocate(T *p, size_t n) noexcept {
        volatile unsigned char *bytes = reinterpret_cast<volatile unsigned char *>(p);
        for (size_t i = 0; i < n * sizeof(T); ++i) bytes[i] = 0;
        std::allocator<T>{}.deallocate(p, n);
    }
};
template<class T, class U> bool operator==(const WipingAllocator<T> &, const WipingAllocator<U> &) { return true; }
template<class T, class U> bool operator!=(const WipingAllocator<T> &, const WipingAllocator<U> &) { return false; }
using ByteVector = std::vector<uint8_t, WipingAllocator<uint8_t>>;
struct Entry { std::string key; ByteVector value; uint32_t height = 0; };
}
struct LT_IPContainer {
    uint32_t kind = LT_IP_DICT;
    uint32_t depth = 0;
    std::vector<Entry> entries;
};
namespace {
template<class F> int32_t boundary(F action) noexcept {
    try { return action(); }
    catch (const std::bad_alloc &) { return LT_IP_MEMORY; }
    catch (...) { return LT_IP_INVALID; }
}
bool buffer(const uint8_t *p, uint32_t n) { return p || n == 0; }
bool formatOK(const LT_IPContainer *c, uint32_t f) {
    return c && ((c->kind == LT_IP_DICT && (f == LT_IP_FRAME || f == LT_IP_DICT)) ||
                 (c->kind == LT_IP_LIST && f == LT_IP_LIST));
}
bool keyOK(const uint8_t *p, uint32_t n) {
    if (!p || n == 0 || n > LT_IP_MAX_KEY) return false;
    for (uint32_t i = 0; i < n; ++i) if (!p[i] || p[i] == ':') return false;
    return true;
}
std::string hex(uint64_t n) {
    char bytes[16]; unsigned count = 0;
    do { bytes[count++] = "0123456789abcdef"[n & 15]; n >>= 4; } while (n);
    return std::string(std::reverse_iterator<char *>(bytes + count), std::reverse_iterator<char *>(bytes));
}
uint64_t digits(uint64_t n) { uint64_t count = 1; while (n >>= 4) ++count; return count; }
bool parseHex(const uint8_t *p, uint32_t start, uint32_t end, uint64_t limit, uint64_t &n) {
    if (start == end) return false;
    n = 0;
    for (uint32_t i = start; i < end; ++i) {
        const uint8_t c = p[i];
        const uint32_t d = c >= '0' && c <= '9' ? c - '0' :
            c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : 16;
        if (d == 16 || d > limit || n > (limit - d) / 16) return false;
        n = n * 16 + d;
    }
    return true;
}
uint64_t entrySize(const Entry &e, bool dict) {
    return (dict ? e.key.size() + 1 : 0) + digits(e.value.size()) + 1 + e.value.size();
}
uint64_t contentSize(const LT_IPContainer &c) {
    uint64_t n = c.entries.empty() ? 0 : c.entries.size() - 1;
    for (const auto &e : c.entries) n += entrySize(e, c.kind == LT_IP_DICT);
    return n;
}
uint64_t totalSize(uint64_t n, uint32_t f) { return f == LT_IP_FRAME ? n + 7 + digits(n) : n; }
uint32_t height(const LT_IPContainer &c) {
    uint32_t h = 0;
    for (const auto &e : c.entries) h = std::max(h, e.height);
    return h;
}
ByteVector serialize(const LT_IPContainer &c, uint32_t f) {
    ByteVector result;
    result.reserve(static_cast<size_t>(totalSize(contentSize(c), f)));
    auto append = [&](const std::string &s) { result.insert(result.end(), s.begin(), s.end()); };
    if (f == LT_IP_FRAME) append("IP2:" + hex(contentSize(c)) + ":");
    bool first = true;
    for (const auto &e : c.entries) {
        if (!first) result.push_back(':');
        first = false;
        if (c.kind == LT_IP_DICT) append(e.key + ":");
        append(hex(e.value.size()) + ":");
        result.insert(result.end(), e.value.begin(), e.value.end());
    }
    if (f == LT_IP_FRAME) append(":Z");
    return result;
}
// No recursive guessing: every value stays opaque until ReadContainer is called.
int32_t parse(const uint8_t *p, uint32_t n, uint32_t f, uint32_t depth,
              LT_IPContainer **out, uint32_t *used) {
    if (!buffer(p, n) || f < LT_IP_FRAME || f > LT_IP_LIST) return LT_IP_INVALID;
    if (depth > LT_IP_MAX_DEPTH) return LT_IP_LIMIT;
    uint32_t start = 0, end = n, consumed = n;
    if (f == LT_IP_FRAME) {
        if (n < 8 || std::memcmp(p, "IP2:", 4)) return LT_IP_INVALID;
        uint32_t colon = 4;
        // At most eight hexadecimal length digits; avoids scans of huge inputs.
        while (colon < n && colon < 13 && p[colon] != ':') ++colon;
        uint64_t length = 0;
        if (colon == n || colon == 13 || p[colon] != ':' ||
            !parseHex(p, 4, colon, UINT32_MAX, length)) return LT_IP_INVALID;
        if (length > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
        start = colon + 1;
        if (length + start + 2 > n) return LT_IP_INVALID;
        end = start + static_cast<uint32_t>(length);
        consumed = end + 2;
        if (consumed > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
        if (p[end] != ':' || p[end + 1] != 'Z') return LT_IP_INVALID;
    } else if (n > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
    auto c = std::make_unique<LT_IPContainer>();
    c->kind = f == LT_IP_LIST ? LT_IP_LIST : LT_IP_DICT;
    c->depth = depth;
    uint32_t pos = start;
    while (pos < end) {
        if (c->entries.size() == LT_IP_MAX_ENTRIES) return LT_IP_LIMIT;
        Entry e;
        if (c->kind == LT_IP_DICT) {
            uint32_t k = pos;
            while (pos < end && pos - k <= LT_IP_MAX_KEY && p[pos] != ':') ++pos;
            if (pos == end || !keyOK(p + k, pos - k)) return LT_IP_INVALID;
            e.key.assign(reinterpret_cast<const char *>(p + k), pos - k);
            for (const auto &previous : c->entries) if (previous.key == e.key) return LT_IP_INVALID;
            ++pos;
        }
        uint32_t number = pos;
        while (pos < end && pos - number < 8 && p[pos] != ':') ++pos;
        uint64_t length = 0;
        if (pos == end || p[pos] != ':' || !parseHex(p, number, pos, UINT32_MAX, length)) return LT_IP_INVALID;
        if (length > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
        ++pos;
        if (length > end - pos) return LT_IP_INVALID;
        e.value.assign(p + pos, p + pos + static_cast<uint32_t>(length));
        c->entries.push_back(std::move(e));
        pos += static_cast<uint32_t>(length);
        if (pos == end) break;
        if (p[pos++] != ':' || pos == end) return LT_IP_INVALID;
    }
    *out = c.release(); *used = consumed;
    return LT_IP_OK;
}
int32_t put(LT_IPContainer *c, const uint8_t *key, uint32_t kn,
            const uint8_t *p, uint32_t n, uint32_t childHeight) {
    if (!c || !buffer(p, n) ||
        (c->kind == LT_IP_DICT ? !keyOK(key, kn) : (key != nullptr || kn != 0))) return LT_IP_INVALID;
    if (n > LT_IP_MAX_BYTES || childHeight > LT_IP_MAX_DEPTH - c->depth) return LT_IP_LIMIT;
    const std::string k = c->kind == LT_IP_DICT ? std::string(reinterpret_cast<const char *>(key), kn) : "";
    size_t index = c->entries.size();
    if (c->kind == LT_IP_DICT)
        for (size_t i = 0; i < c->entries.size(); ++i) if (c->entries[i].key == k) { index = i; break; }
    if (index == c->entries.size() && index == LT_IP_MAX_ENTRIES) return LT_IP_LIMIT;
    uint64_t size = contentSize(*c);
    if (index < c->entries.size()) size -= entrySize(c->entries[index], c->kind == LT_IP_DICT);
    else if (index) ++size;
    size += (c->kind == LT_IP_DICT ? kn + 1 : 0) + digits(n) + 1 + n;
    if (totalSize(size, c->kind == LT_IP_DICT ? LT_IP_FRAME : LT_IP_LIST) > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
    Entry e; e.key = k; e.height = childHeight;
    if (n) e.value.assign(p, p + n);
    if (index == c->entries.size()) c->entries.push_back(std::move(e));
    else c->entries[index] = std::move(e);
    return LT_IP_OK;
}
}
extern "C" {
int32_t LT_IPCreate(uint32_t kind, LT_IPContainer **out) {
    if (out) *out = nullptr;
    return boundary([&]() -> int32_t {
        if (!out || (kind != LT_IP_DICT && kind != LT_IP_LIST)) return LT_IP_INVALID;
        auto c = std::make_unique<LT_IPContainer>(); c->kind = kind; *out = c.release(); return LT_IP_OK;
    });
}
void LT_IPFree(LT_IPContainer *c) { delete c; }
int32_t LT_IPParse(const uint8_t *p, uint32_t n, uint32_t f, LT_IPContainer **out, uint32_t *used) {
    if (out) *out = nullptr;
    if (used) *used = 0;
    return boundary([&]() -> int32_t { return out && used ? parse(p, n, f, 0, out, used) : LT_IP_INVALID; });
}
int32_t LT_IPReadContainer(const LT_IPContainer *c, uint32_t index, uint32_t f, LT_IPContainer **out) {
    if (out) *out = nullptr;
    return boundary([&]() -> int32_t {
        if (!c || !out) return LT_IP_INVALID;
        if (index >= c->entries.size()) return LT_IP_NOT_FOUND;
        const auto &v = c->entries[index].value;
        LT_IPContainer *child = nullptr; uint32_t used = 0;
        int32_t status = parse(v.data(), static_cast<uint32_t>(v.size()), f, c->depth + 1, &child, &used);
        std::unique_ptr<LT_IPContainer> owner(child);
        if (status) return status;
        if (used != v.size()) return LT_IP_INVALID;
        *out = owner.release(); return LT_IP_OK;
    });
}
int32_t LT_IPCount(const LT_IPContainer *c, uint32_t *n) {
    if (n) *n = 0;
    if (!c || !n) return LT_IP_INVALID;
    *n = static_cast<uint32_t>(c->entries.size()); return LT_IP_OK;
}
int32_t LT_IPFind(const LT_IPContainer *c, const uint8_t *key, uint32_t kn, uint32_t *index) {
    if (index) *index = 0;
    if (!c || !index || c->kind != LT_IP_DICT || !keyOK(key, kn)) return LT_IP_INVALID;
    for (uint32_t i = 0; i < c->entries.size(); ++i) {
        const auto &k = c->entries[i].key;
        if (k.size() == kn && std::memcmp(k.data(), key, kn) == 0) { *index = i; return LT_IP_OK; }
    }
    return LT_IP_NOT_FOUND;
}
int32_t LT_IPEntry(const LT_IPContainer *c, uint32_t index, LT_IPBytes *key, LT_IPBytes *value) {
    if (key) *key = {};
    if (value) *value = {};
    if (!c || !key || !value) return LT_IP_INVALID;
    if (index >= c->entries.size()) return LT_IP_NOT_FOUND;
    const auto &e = c->entries[index];
    *key = {reinterpret_cast<const uint8_t *>(e.key.data()), static_cast<uint32_t>(e.key.size())};
    *value = {e.value.data(), static_cast<uint32_t>(e.value.size())}; return LT_IP_OK;
}
int32_t LT_IPInt(const LT_IPContainer *c, uint32_t index, int64_t *out) {
    if (out) *out = 0;
    if (!c || !out) return LT_IP_INVALID;
    if (index >= c->entries.size()) return LT_IP_NOT_FOUND;
    const auto &v = c->entries[index].value;
    bool negative = !v.empty() && v[0] == '-';
    uint64_t n = 0;
    const uint64_t max = uint64_t(INT64_MAX) + (negative ? 1 : 0);
    if (!parseHex(v.data(), negative ? 1 : 0, static_cast<uint32_t>(v.size()), max, n)) return LT_IP_INVALID;
    *out = negative ? (n == uint64_t(INT64_MAX) + 1 ? INT64_MIN : -static_cast<int64_t>(n)) : static_cast<int64_t>(n);
    return LT_IP_OK;
}
int32_t LT_IPPutBytes(LT_IPContainer *c, const uint8_t *key, uint32_t kn, const uint8_t *p, uint32_t n) {
    return boundary([&]() { return put(c, key, kn, p, n, 0); });
}
int32_t LT_IPPutInt(LT_IPContainer *c, const uint8_t *key, uint32_t kn, int64_t v) {
    return boundary([&]() {
        const uint64_t magnitude = v < 0 ? uint64_t(-(v + 1)) + 1 : uint64_t(v);
        std::string text = (v < 0 ? "-" : "") + hex(magnitude);
        return put(c, key, kn, reinterpret_cast<const uint8_t *>(text.data()), static_cast<uint32_t>(text.size()), 0);
    });
}
int32_t LT_IPPutContainer(LT_IPContainer *c, const uint8_t *key, uint32_t kn, const LT_IPContainer *child, uint32_t f) {
    return boundary([&]() -> int32_t {
        if (!formatOK(child, f)) return LT_IP_INVALID;
        const uint32_t h = height(*child) + 1;
        if (!c || c->depth + h > LT_IP_MAX_DEPTH) return c ? LT_IP_LIMIT : LT_IP_INVALID;
        if (totalSize(contentSize(*child), f) > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
        auto bytes = serialize(*child, f);
        return put(c, key, kn, bytes.data(), static_cast<uint32_t>(bytes.size()), h);
    });
}
int32_t LT_IPPack(const LT_IPContainer *c, uint32_t f, uint8_t *p, uint32_t cap, uint32_t *n) {
    if (n) *n = 0;
    return boundary([&]() -> int32_t {
        if (!n || !formatOK(c, f) || (!p && cap)) return LT_IP_INVALID;
        const uint64_t size = totalSize(contentSize(*c), f);
        if (size > LT_IP_MAX_BYTES) return LT_IP_LIMIT;
        if (!p && !cap) { *n = static_cast<uint32_t>(size); return LT_IP_OK; }
        if (cap < size) { *n = static_cast<uint32_t>(size); return LT_IP_BUFFER; }
        const auto bytes = serialize(*c, f);
        if (size) std::memcpy(p, bytes.data(), bytes.size());
        *n = static_cast<uint32_t>(size); return LT_IP_OK;
    });
}
}
