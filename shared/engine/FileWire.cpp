#include "FileWire.h"
#include <algorithm>
#include <cstring>
#include <string>
#include <vector>

namespace {
bool validUtf8(const uint8_t *bytes, uint32_t length) {
    for (uint32_t i = 0; i < length;) {
        const uint8_t lead = bytes[i++];
        if (lead < 128) continue;
        uint32_t count = 0, code = 0, minimum = 0;
        if (lead >= 0xc2 && lead <= 0xdf) { count = 1; code = lead & 31; minimum = 0x80; }
        else if (lead >= 0xe0 && lead <= 0xef) { count = 2; code = lead & 15; minimum = 0x800; }
        else if (lead >= 0xf0 && lead <= 0xf4) { count = 3; code = lead & 7; minimum = 0x10000; }
        else return false;
        if (count > length - i) return false;
        while (count--) {
            const auto byte = bytes[i++];
            if ((byte & 0xc0) != 0x80) return false;
            code = (code << 6) | (byte & 63);
        }
        if (code < minimum || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) return false;
    }
    return true;
}

bool hexNumber(const std::string &text, uint64_t &value) {
    value = 0;
    if (text.empty() || text.size() > 16) return false;
    for (const char c : text) {
        const unsigned digit = c >= '0' && c <= '9' ? c - '0' :
            c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : 16;
        if (digit > 15 || value > (UINT64_MAX - digit) / 16) return false;
        value = value * 16 + digit;
    }
    return true;
}

std::vector<std::string> splitFields(const uint8_t *bytes, uint32_t length) {
    std::vector<std::string> fields;
    uint32_t start = 0;
    for (uint32_t i = 0; i < length; ++i) {
        if (bytes[i] != ':') continue;
        fields.emplace_back(reinterpret_cast<const char *>(bytes + start), i - start);
        start = i + 1;
    }
    fields.emplace_back(reinterpret_cast<const char *>(bytes + start), length - start);
    return fields;
}
}

extern "C" int32_t LT_FName(const uint8_t *bytes, uint32_t length) {
    if (!bytes || !length || length > 255 || !validUtf8(bytes, length) ||
        (length == 1 && bytes[0] == '.')) return 1;
    for (uint32_t i = 0; i < length; ++i) {
        const auto c = bytes[i];
        if (c < 32 || c == 127 || c == '/' || c == '\\' || c == ':' ||
            (c == '.' && i + 1 < length && bytes[i + 1] == '.')) return 1;
    }
    return 0;
}

extern "C" int32_t LT_FImageValid(const LT_FMeta *meta) {
    try {
        if (!meta || (meta->attribute & 255) != 1 || !(meta->attribute & LT_F_IMAGE) ||
            !meta->size || meta->size > LT_F_IMAGE_LIMIT || LT_FName(meta->name, meta->name_length)) return 1;
        std::string name(reinterpret_cast<const char *>(meta->name), meta->name_length);
        const auto dot = name.rfind('.');
        if (dot == std::string::npos) return 1;
        auto extension = name.substr(dot);
        for (char &c : extension) if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
        return extension == ".png" || extension == ".jpg" || extension == ".jpeg" ||
            extension == ".gif" || extension == ".bmp" ? 0 : 1;
    } catch (...) { return 1; }
}

extern "C" int32_t LT_FRequestParse(const uint8_t *bytes, uint32_t length,
                                    uint32_t mode, uint32_t packet, LT_FRequest *out) {
    if (out) *out = {};
    try {
        if (!out || !bytes || !length || length > 256 || (mode != 0x60 && mode != 0x62) ||
            !packet || packet > INT32_MAX || std::memchr(bytes, 0, length)) return 1;
        const auto fields = splitFields(bytes, length);
        if (fields.size() != (mode == 0x60 ? 6u : 5u)) return 1;
        const unsigned keyIndex = mode == 0x60 ? 4 : 3;
        uint64_t values[6] = {};
        for (unsigned i = 0; i < fields.size(); ++i) {
            if (i != keyIndex && !hexNumber(fields[i], values[i])) return 1;
        }
        if (!values[0] || values[0] > INT32_MAX || values[1] > UINT32_MAX ||
            (mode == 0x60 && values[2]) || values[keyIndex - 1] != 0x900000 ||
            values[keyIndex + 1] != packet || fields[keyIndex].size() != 64) return 1;
        LT_FRequest request = {};
        request.offer = static_cast<uint32_t>(values[0]);
        request.file_id = static_cast<uint32_t>(values[1]);
        request.packet = packet;
        request.mode = mode;
        for (unsigned i = 0; i < 32; ++i) {
            uint64_t byte = 0;
            if (!hexNumber(fields[keyIndex].substr(i * 2, 2), byte)) return 1;
            request.key[i] = static_cast<uint8_t>(byte);
        }
        *out = request;
        return 0;
    } catch (...) { return 1; }
}

extern "C" int32_t LT_FHeaderCheck(const uint8_t *bytes, uint32_t length, const LT_FMeta *meta) {
    try {
        if (!bytes || !meta || length < 8 || length > 8192 || std::memchr(bytes, 0, length) ||
            LT_FName(meta->name, meta->name_length)) return 1;
        const auto fields = splitFields(bytes, length);
        uint64_t declaredLength = 0, size = 0, attribute = 0;
        if (fields.size() < 5 || fields[0].size() != 4 || !hexNumber(fields[0], declaredLength) ||
            declaredLength != length || fields[1] != std::string(reinterpret_cast<const char *>(meta->name), meta->name_length) ||
            !hexNumber(fields[2], size) || size != meta->size || !hexNumber(fields[3], attribute) ||
            (attribute & 255) != 1 || !fields.back().empty()) return 1;
        for (unsigned i = 4; i + 1 < fields.size(); ++i) {
            const auto separator = fields[i].find('=');
            uint64_t key = 0, value = 0;
            if (separator == std::string::npos || !hexNumber(fields[i].substr(0, separator), key) ||
                !hexNumber(fields[i].substr(separator + 1), value)) return 1;
            if (key == 0x14 && value != meta->mtime) return 1;
        }
        return 0;
    } catch (...) { return 1; }
}

extern "C" int32_t LT_FGrantBegin(LT_FGrant *grant, uint64_t generation, uint64_t transfer,
                                  uint32_t offer, uint32_t fileId, uint64_t now) {
    if (!grant || !generation || !transfer || !offer || offer > INT32_MAX || grant->phase ||
        generation < grant->generation) return 1;
    // The caller binds this state to one trusted peer/key. A new generation is
    // a new session. Finished offer IDs stay reserved for the entire generation.
    if (generation != grant->generation) *grant = {};
    if (grant->used_count >= LT_F_OFFERS) return 1;
    for (uint32_t i = 0; i < grant->used_count; ++i) if (grant->used_offers[i] == offer) return 1;
    grant->generation = generation;
    grant->transfer = transfer;
    grant->created = now;
    grant->offer = offer;
    grant->file_id = fileId;
    grant->last_replay = 0;
    grant->used_offers[grant->used_count++] = offer;
    grant->phase = 1;
    return 0;
}

extern "C" int32_t LT_FGrantAuthorize(LT_FGrant *grant, const LT_FRequest *request,
                                      uint64_t generation, uint64_t transfer, uint64_t now) {
    if (!grant || !request || grant->phase != 1 || grant->generation != generation ||
        grant->transfer != transfer || now < grant->created || now - grant->created >= 120000 ||
        request->offer != grant->offer || request->file_id != grant->file_id || !request->packet ||
        request->packet > INT32_MAX || request->packet <= grant->last_replay ||
        (request->mode != 0x60 && request->mode != 0x62)) return 1;
    // Only this offer's request number participates; there is no cross-offer
    // ordering requirement. Consumption, identity checks and lifetime remain.
    grant->last_replay = request->packet;
    grant->phase = 2;
    return 0;
}

extern "C" void LT_FGrantEnd(LT_FGrant *grant) {
    if (!grant) return;
    grant->transfer = grant->created = 0;
    grant->offer = grant->file_id = grant->last_replay = grant->phase = 0;
}
