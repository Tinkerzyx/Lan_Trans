#include "WirePacket.h"
#include <limits>

namespace {
bool decimal(const uint8_t *bytes, LT_WireSpan span, uint32_t &value) {
    value = 0;
    for (uint32_t i = 0; i < span.length; ++i) {
        const uint8_t c = bytes[span.offset + i];
        if (c < '0' || c > '9') return false;
        const uint32_t digit = c - '0';
        if (value > (std::numeric_limits<uint32_t>::max() - digit) / 10) return false;
        value = value * 10 + digit;
    }
    return true;
}
}
extern "C" int32_t LT_WireParseV1(const uint8_t *bytes, uint32_t length, LT_WirePacket *output) {
    if (!output) return 1;
    *output = {};
    if (!bytes || !length || length > 65507) return 1;
    LT_WireSpan fields[5] = {};
    uint32_t cursor = 0;
    for (auto &field : fields) {
        const uint32_t start = cursor;
        while (cursor < length && bytes[cursor] != ':' && bytes[cursor] != 0) ++cursor;
        if (cursor == length || bytes[cursor] != ':' || cursor == start) return 1;
        field = {start, cursor - start};
        ++cursor;
    }
    if (fields[0].length != 1 || bytes[0] != '1') return 2;
    LT_WirePacket parsed = {};
    if (!decimal(bytes, fields[1], parsed.sequence) || !decimal(bytes, fields[4], parsed.command)) return 1;
    parsed.sequence_text = fields[1];
    parsed.user = fields[2];
    parsed.host = fields[3];
    const uint32_t start = cursor;
    while (cursor < length && bytes[cursor]) ++cursor;
    if (cursor == length) return 1;
    parsed.body = {start, cursor - start};
    parsed.extension = {cursor + 1, length - cursor - 1};
    *output = parsed;
    return 0;
}
