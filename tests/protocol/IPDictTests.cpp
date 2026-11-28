#include "../../shared/engine/IPDict.h"
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <memory>
#include <string>
#include <vector>

namespace {
void check(bool ok, const char *message) {
    if (!ok) { std::cerr << "FAIL IPDict: " << message << '\n'; std::exit(1); }
}
void ok(int32_t status) { check(status == LT_IP_OK, "expected success"); }
using Owner = std::unique_ptr<LT_IPContainer, decltype(&LT_IPFree)>;
const uint8_t *ptr(const std::string &s) { return reinterpret_cast<const uint8_t *>(s.data()); }
Owner create(uint32_t kind = LT_IP_DICT) {
    LT_IPContainer *c = nullptr; ok(LT_IPCreate(kind, &c)); return Owner(c, LT_IPFree);
}
void bytes(LT_IPContainer *c, const std::string &key, const std::string &value) {
    ok(LT_IPPutBytes(c, key.empty() ? nullptr : ptr(key), static_cast<uint32_t>(key.size()), ptr(value), static_cast<uint32_t>(value.size())));
}
void integer(LT_IPContainer *c, const std::string &key, int64_t value) {
    ok(LT_IPPutInt(c, key.empty() ? nullptr : ptr(key), static_cast<uint32_t>(key.size()), value));
}
void nested(LT_IPContainer *c, const std::string &key, const LT_IPContainer *child, uint32_t f) {
    ok(LT_IPPutContainer(c, key.empty() ? nullptr : ptr(key), static_cast<uint32_t>(key.size()), child, f));
}
std::string pack(const LT_IPContainer *c, uint32_t f = LT_IP_FRAME) {
    uint32_t n = 999; ok(LT_IPPack(c, f, nullptr, 0, &n));
    std::vector<uint8_t> out(n + 1, 0xcd);
    uint32_t written = 0; ok(LT_IPPack(c, f, out.data(), n, &written));
    check(n == written && out[n] == 0xcd, "exact length excludes buffer terminator");
    return std::string(out.begin(), out.begin() + n);
}
Owner parse(const std::string &s, uint32_t f = LT_IP_FRAME, uint32_t expected = UINT32_MAX) {
    LT_IPContainer *c = nullptr; uint32_t used = 999;
    ok(LT_IPParse(ptr(s), static_cast<uint32_t>(s.size()), f, &c, &used));
    check(used == (expected == UINT32_MAX ? s.size() : expected), "consumed length");
    return Owner(c, LT_IPFree);
}
Owner read(const LT_IPContainer *c, uint32_t i, uint32_t f) {
    LT_IPContainer *out = nullptr; ok(LT_IPReadContainer(c, i, f, &out)); return Owner(out, LT_IPFree);
}
uint32_t count(const LT_IPContainer *c) { uint32_t n = 999; ok(LT_IPCount(c, &n)); return n; }
void entry(const LT_IPContainer *c, uint32_t i, const std::string &key, const std::string &value) {
    LT_IPBytes k = {}, v = {}; ok(LT_IPEntry(c, i, &k, &v));
    check(k.length == key.size() && (key.empty() || std::string(reinterpret_cast<const char *>(k.data), k.length) == key), "key and insertion order");
    check(v.length == value.size() && (value.empty() || std::string(reinterpret_cast<const char *>(v.data), v.length) == value), "raw value bytes");
}
void intAt(const LT_IPContainer *c, uint32_t i, int64_t expected) {
    int64_t v = 999; ok(LT_IPInt(c, i, &v)); check(v == expected, "typed signed integer");
}
Owner construct(const std::string &name) {
    auto c = create();
    if (name == "empty") return c;
    if (name == "integers") {
        integer(c.get(), "ZERO", 0); integer(c.get(), "NEG", -2000); integer(c.get(), "MAX", INT64_MAX);
    } else if (name == "utf8-empty") {
        bytes(c.get(), "BODY", u8"中文消息 👋:line1\nline2"); bytes(c.get(), "EMPTY", "");
    } else if (name == "binary-nul") {
        bytes(c.get(), "DATA", std::string("\0:\xffZ\0\x80", 6));
    } else if (name == "insertion-order" || name == "replace-key") {
        bytes(c.get(), "Z", "first"); bytes(c.get(), "A", "second");
        if (name == "replace-key") bytes(c.get(), "Z", "updated");
    } else if (name == "nested") {
        auto child = create(); bytes(child.get(), "NAME", u8"资料"); integer(child.get(), "SIZE", 17);
        nested(c.get(), "DICT", child.get(), LT_IP_DICT); nested(c.get(), "IPDICT", child.get(), LT_IP_FRAME);
    } else if (name == "integer-list") {
        auto list = create(LT_IP_LIST);
        integer(list.get(), "", -1); integer(list.get(), "", 0); integer(list.get(), "", 2048);
        nested(c.get(), "VALUES", list.get(), LT_IP_LIST);
    } else check(false, "unknown reference fixture");
    return c;
}
void semantic(const std::string &name, const LT_IPContainer *c) {
    if (name == "empty") check(count(c) == 0, "empty dictionary");
    else if (name == "integers") {
        check(count(c) == 3, "three integers");
        entry(c, 0, "ZERO", "0"); entry(c, 1, "NEG", "-7d0"); entry(c, 2, "MAX", "7fffffffffffffff");
        intAt(c, 0, 0); intAt(c, 1, -2000); intAt(c, 2, INT64_MAX);
    } else if (name == "utf8-empty") {
        check(count(c) == 2, "text entries"); entry(c, 0, "BODY", u8"中文消息 👋:line1\nline2"); entry(c, 1, "EMPTY", "");
    } else if (name == "binary-nul") {
        check(count(c) == 1, "binary entry"); entry(c, 0, "DATA", std::string("\0:\xffZ\0\x80", 6));
    } else if (name == "insertion-order" || name == "replace-key") {
        check(count(c) == 2, "replacement not appended");
        entry(c, 0, "Z", name == "replace-key" ? "updated" : "first"); entry(c, 1, "A", "second");
    } else if (name == "nested") {
        check(count(c) == 2, "nested entries");
        auto raw = read(c, 0, LT_IP_DICT), full = read(c, 1, LT_IP_FRAME);
        for (const auto *child : {raw.get(), full.get()}) {
            check(count(child) == 2, "nested count"); entry(child, 0, "NAME", u8"资料"); entry(child, 1, "SIZE", "11"); intAt(child, 1, 17);
        }
    } else if (name == "integer-list") {
        check(count(c) == 1, "list field"); auto list = read(c, 0, LT_IP_LIST);
        check(count(list.get()) == 3, "list length");
        entry(list.get(), 0, "", "-1"); entry(list.get(), 1, "", "0"); entry(list.get(), 2, "", "800");
        intAt(list.get(), 0, -1); intAt(list.get(), 1, 0); intAt(list.get(), 2, 2048);
    }
}
void invalid(const std::string &s, uint32_t f = LT_IP_FRAME) {
    auto sentinel = create(); LT_IPContainer *out = sentinel.get(); uint32_t used = 999;
    check(LT_IPParse(ptr(s), static_cast<uint32_t>(s.size()), f, &out, &used) != LT_IP_OK, "bad input rejected");
    check(!out && !used, "parse failure clears outputs");
}
std::string frame(const std::string &s) {
    const char *digits = "0123456789abcdef"; size_t n = s.size(); std::string h;
    do { h.insert(h.begin(), digits[n & 15]); n >>= 4; } while (n);
    return "IP2:" + h + ":" + s + ":Z";
}
void fixtures(const char *path) {
    std::ifstream input(path); check(input.good(), "reference file opens");
    std::string line; unsigned cases = 0;
    while (std::getline(input, line)) {
        if (line.empty() || line[0] == '#') continue;
        const size_t separator = line.find(' '); check(separator != std::string::npos, "fixture format");
        const std::string name = line.substr(0, separator), hex = line.substr(separator + 1);
        check(hex.size() % 2 == 0, "reference hex length"); std::string wire;
        for (size_t i = 0; i < hex.size(); i += 2) wire += static_cast<char>(std::stoul(hex.substr(i, 2), nullptr, 16));
        auto built = construct(name); check(pack(built.get()) == wire, "same construction order equals Windows bytes");
        auto decoded = parse(wire); semantic(name, decoded.get());
        check(pack(decoded.get()) == wire, "decode/encode equals reference");
        for (size_t n = 0; n < wire.size(); ++n) invalid(wire.substr(0, n));
        auto tail = parse(wire + std::string("\0ignored", 8), LT_IP_FRAME, static_cast<uint32_t>(wire.size()));
        check(pack(tail.get()) == wire, "buffer NUL and tail not consumed");
        auto pair = parse(wire + wire, LT_IP_FRAME, static_cast<uint32_t>(wire.size()));
        check(pack(pair.get()) == wire, "first concatenated frame only");
        // Exercise bounded malformed byte mutations, including opaque binary values.
        for (size_t i = 0; i < wire.size(); ++i) for (char value : {'\0', ':', 'Z', static_cast<char>(0xff)}) {
            std::string mutated = wire; mutated[i] = value;
            LT_IPContainer *out = nullptr; uint32_t used = 0;
            const int32_t status = LT_IPParse(ptr(mutated), static_cast<uint32_t>(mutated.size()), LT_IP_FRAME, &out, &used);
            Owner owner(out, LT_IPFree);
            if (!status) {
                check(used <= mutated.size(), "mutation consumption bounded");
                const std::string canonical = pack(out); auto again = parse(canonical);
                check(pack(again.get()) == canonical, "canonical mutation round trip");
            } else check(!out && !used, "mutation failure clears outputs");
        }
        ++cases;
    }
    check(cases == 8, "all Windows references tested");
}
void edges() {
    for (const auto &s : {"", "IP2:0:", "IP2::x:Z", "IP2:-1:x:Z", "IP2:0::X", "IP2:0x0::Z", "IP2:1g:x:Z", "IP2:ffffffffffffffff:x:Z", "IP2:ffffffff:x:Z", "IP2:100001:x:Z"}) invalid(s);
    for (const auto &s : {"A:1:x:", "A:1:x:A:1:y", ":1:x", "A::x", "A:-1:x", "A:1g:x", "A:0x1:x", "A:2:x", "A:ffffffffffffffff:x", "A:0::", "A:1:x!B:1:y"}) invalid(frame(s));
    invalid(frame(std::string("A\0B:1:x", 7)));
    invalid(frame(std::string(LT_IP_MAX_KEY + 1, 'K') + ":0:"));
    invalid("1:x:", LT_IP_LIST); invalid("-1:x", LT_IP_LIST); invalid("2:x", LT_IP_LIST);
    auto emptyDict = parse("", LT_IP_DICT), emptyList = parse("", LT_IP_LIST);
    check(pack(emptyDict.get(), LT_IP_DICT).empty() && pack(emptyList.get(), LT_IP_LIST).empty(), "empty raw containers");
    auto uppercase = parse("IP2:A:K:05:HELLO:Z"); // 10 content bytes, noncanonical length padding accepted.
    entry(uppercase.get(), 0, "K", "HELLO");
    check(pack(uppercase.get()) == "IP2:9:K:5:HELLO:Z", "canonical lowercase minimal lengths");
    auto c = create();
    integer(c.get(), "MIN", INT64_MIN); intAt(c.get(), 0, INT64_MIN);
    check(pack(c.get()).find("-8000000000000000") != std::string::npos, "INT64_MIN encoding without negation overflow");
    for (const auto &text : {"", "-", "+1", "0x1", "1q", " 1", "8000000000000000", "-8000000000000001", "fffffffffffffffff"}) {
        bytes(c.get(), "BAD", text); int64_t value = 999;
        check(LT_IPInt(c.get(), 1, &value) == LT_IP_INVALID && value == 0, "invalid signed int and clear output");
    }
    bytes(c.get(), "BAD", "-0"); intAt(c.get(), 1, 0);
    bytes(c.get(), "BAD", "000A"); intAt(c.get(), 1, 10);
    uint32_t index = 999; ok(LT_IPFind(c.get(), ptr("MIN"), 3, &index)); check(index == 0, "find key index");
    index = 999; check(LT_IPFind(c.get(), ptr("missing"), 7, &index) == LT_IP_NOT_FOUND && !index, "find failure clears");
    const std::string saved = pack(c.get());
    for (const auto &key : {std::string(), std::string("a:b"), std::string("a\0b", 3), std::string(LT_IP_MAX_KEY + 1, 'k')}) {
        check(LT_IPPutBytes(c.get(), ptr(key), static_cast<uint32_t>(key.size()), nullptr, 0) != 0, "illegal builder key");
        check(pack(c.get()) == saved, "failed mutation unchanged");
    }
    check(LT_IPPutBytes(c.get(), ptr("X"), 1, nullptr, 1) == LT_IP_INVALID, "null nonempty value");
    auto list = create(LT_IP_LIST); check(LT_IPPutBytes(list.get(), ptr("X"), 1, nullptr, 0) == LT_IP_INVALID, "list rejects key");
    bytes(list.get(), "", ""); bytes(list.get(), "", std::string("\0:\xff", 3));
    auto copy = parse(pack(list.get(), LT_IP_LIST), LT_IP_LIST);
    entry(copy.get(), 0, "", ""); entry(copy.get(), 1, "", std::string("\0:\xff", 3));
    auto binaryDict = create(); nested(list.get(), "", binaryDict.get(), LT_IP_DICT);
    auto emptyNested = read(list.get(), 2, LT_IP_DICT); check(count(emptyNested.get()) == 0, "empty nested raw dictionary");
    nested(binaryDict.get(), "L", list.get(), LT_IP_LIST);
    auto listRead = read(binaryDict.get(), 0, LT_IP_LIST); check(count(listRead.get()) == 3, "nested lists");
    bytes(c.get(), "TAIL", "IP2:0::Zextra");
    LT_IPContainer *badChild = c.get(); check(LT_IPReadContainer(c.get(), 2, LT_IP_FRAME, &badChild) == LT_IP_INVALID && !badChild, "nested frame must consume full value");
    uint32_t n = 999; std::vector<uint8_t> dest(saved.size(), 0xce);
    check(LT_IPPack(c.get(), LT_IP_FRAME, dest.data(), 1, &n) == LT_IP_BUFFER && n == pack(c.get()).size(), "small buffer reports required length");
    for (auto b : dest) check(b == 0xce, "small output untouched");
    n = 999; check(LT_IPPack(c.get(), LT_IP_LIST, dest.data(), 1, &n) == LT_IP_INVALID && !n, "wrong pack type clears length");
    LT_IPBytes key = {ptr("x"), 1}, val = key;
    check(LT_IPEntry(c.get(), 999, &key, &val) == LT_IP_NOT_FOUND && !key.data && !key.length && !val.data && !val.length, "entry failure clears spans");
    int64_t value = 999; check(LT_IPInt(c.get(), 999, &value) == LT_IP_NOT_FOUND && !value, "integer missing output");
    n = 999; check(LT_IPCount(nullptr, &n) == LT_IP_INVALID && !n, "count invalid clears");
    LT_IPContainer *out = c.get(); check(LT_IPCreate(LT_IP_FRAME, &out) == LT_IP_INVALID && !out, "create failure clears");
    n = 999; out = c.get(); check(LT_IPParse(nullptr, 1, LT_IP_FRAME, &out, &n) == LT_IP_INVALID && !out && !n, "null parse clears");
    check(LT_IPParse(nullptr, 0, LT_IP_DICT, nullptr, &n) == LT_IP_INVALID, "null parse output");
    check(LT_IPReadContainer(nullptr, 0, LT_IP_DICT, &out) == LT_IP_INVALID && !out, "null parent");
    LT_IPFree(nullptr);
    // Copied input and child snapshots do not retain external buffer lifetimes.
    std::string mutableWire = "IP2:5:A:1:x:Z"; auto owned = parse(mutableWire);
    mutableWire.assign(mutableWire.size(), '!'); entry(owned.get(), 0, "A", "x");
    auto child = create(); bytes(child.get(), "A", "before"); auto parent = create(); nested(parent.get(), "C", child.get(), LT_IP_FRAME);
    bytes(child.get(), "A", "after"); child.reset(); auto ownedChild = read(parent.get(), 0, LT_IP_FRAME); parent.reset(); entry(ownedChild.get(), 0, "A", "before");
}
void limits() {
    auto dict = create();
    for (uint32_t i = 0; i < LT_IP_MAX_ENTRIES; ++i) integer(dict.get(), "K" + std::to_string(i), i);
    const auto saved = pack(dict.get());
    check(LT_IPPutInt(dict.get(), ptr("EXTRA"), 5, 1) == LT_IP_LIMIT && pack(dict.get()) == saved, "builder entry limit");
    integer(dict.get(), "K0", -1); intAt(dict.get(), 0, -1); // updates at the count limit remain legal.
    auto decoded = parse(pack(dict.get())); check(count(decoded.get()) == LT_IP_MAX_ENTRIES, "parse max entries");
    std::string content;
    for (uint32_t i = 0; i <= LT_IP_MAX_ENTRIES; ++i) { if (i) content += ':'; content += "K" + std::to_string(i) + ":0:"; }
    invalid(frame(content));
    std::string list;
    for (uint32_t i = 0; i <= LT_IP_MAX_ENTRIES; ++i) { if (i) list += ':'; list += "0:"; }
    invalid(list, LT_IP_LIST);
    auto large = create(); std::string block(LT_IP_MAX_BYTES, 'x');
    check(LT_IPPutBytes(large.get(), ptr("K"), 1, ptr(block), static_cast<uint32_t>(block.size())) == LT_IP_LIMIT, "builder byte budget includes framing");
    check(count(large.get()) == 0, "failed large mutation unchanged");
    invalid(block + 'x', LT_IP_DICT);
    // Largest allowed full frame at this key/value length uses 20 bytes overhead.
    block.resize(LT_IP_MAX_BYTES - 20); bytes(large.get(), "K", block);
    const std::string largeWire = pack(large.get()); check(largeWire.size() == LT_IP_MAX_BYTES, "exact byte budget accepted");
    auto largeRead = parse(largeWire); entry(largeRead.get(), 0, "K", block);
    auto deep = create();
    for (uint32_t i = 0; i < LT_IP_MAX_DEPTH; ++i) { auto parent = create(); nested(parent.get(), "C", deep.get(), LT_IP_DICT); deep = std::move(parent); }
    auto tooDeep = create(); check(LT_IPPutContainer(tooDeep.get(), ptr("C"), 1, deep.get(), LT_IP_DICT) == LT_IP_LIMIT && count(tooDeep.get()) == 0, "builder depth budget");
    auto walk = parse(pack(deep.get()));
    for (uint32_t i = 0; i < LT_IP_MAX_DEPTH; ++i) walk = read(walk.get(), 0, LT_IP_DICT);
    check(count(walk.get()) == 0, "reader depth 16 accepted");
    // Opaque bytes deliberately carry no type. Reading as nested containers enforces depth.
    std::string raw;
    for (uint32_t i = 0; i <= LT_IP_MAX_DEPTH; ++i) raw = "C:" + [&]() { const auto f = frame(raw); return f.substr(4, f.find(':', 4) - 4); }() + ":" + raw;
    walk = parse(raw, LT_IP_DICT);
    for (uint32_t i = 0; i < LT_IP_MAX_DEPTH; ++i) walk = read(walk.get(), 0, LT_IP_DICT);
    LT_IPContainer *out = walk.get(); check(LT_IPReadContainer(walk.get(), 0, LT_IP_DICT, &out) == LT_IP_LIMIT && !out, "reader depth 17 refused");
}
}
int main(int argc, char **argv) {
    check(argc == 2, "fixture path required"); fixtures(argv[1]); edges(); limits();
    std::cout << "PASS 8 Windows IPDict vectors: semantic decode and exact encode; binary/nested/list values, truncation/mutations, limits, transactional failures and C ABI ownership\n";
}
