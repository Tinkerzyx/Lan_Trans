#include "../../shared/engine/WirePacket.h"
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>

void check(bool ok, const char *message) {
    if (!ok) { std::cerr << "FAIL " << message << '\n'; std::exit(1); }
}
std::string span(const std::vector<uint8_t> &bytes, LT_WireSpan value) {
    check(value.offset <= bytes.size() && value.length <= bytes.size() - value.offset, "span bounds");
    return std::string(bytes.begin() + value.offset, bytes.begin() + value.offset + value.length);
}
void invalid(const std::string &bytes, int32_t expected = 1) {
    LT_WirePacket out = {};
    out.sequence = 99;
    check(LT_WireParseV1(reinterpret_cast<const uint8_t *>(bytes.data()), static_cast<uint32_t>(bytes.size()), &out) == expected, "malformed packet status");
    check(out.sequence == 0 && out.command == 0 && out.body.length == 0 && out.extension.length == 0, "failure clears output");
}
int main(int argc, char **argv) {
    check(argc == 2, "fixture path required");
    std::ifstream fixtures(argv[1]);
    check(fixtures.good(), "fixture file opens");
    std::string line;
    unsigned count = 0;
    while (std::getline(fixtures, line)) {
        if (line.empty() || line[0] == '#') continue;
        auto separator = line.find(' ');
        check(separator != std::string::npos, "fixture delimiter");
        std::string name = line.substr(0, separator), hex = line.substr(separator + 1);
        check(hex.size() % 2 == 0, "fixture hex length");
        std::vector<uint8_t> bytes;
        for (size_t i = 0; i < hex.size(); i += 2) bytes.push_back(static_cast<uint8_t>(std::stoul(hex.substr(i, 2), nullptr, 16)));
        const auto original = bytes;
        LT_WirePacket out = {};
        check(LT_WireParseV1(bytes.data(), static_cast<uint32_t>(bytes.size()), &out) == 0, "golden packet parses");
        check(bytes == original, "input is immutable");
        check(!span(bytes, out.user).empty() && !span(bytes, out.host).empty(), "identity spans");
        const std::string body = span(bytes, out.body), extra = span(bytes, out.extension);
        if (name == "entry") {
            check(out.sequence == 42 && out.command == 0x1c00001, "entry fields");
            check(body == u8"测试设备" && extra == std::string("QA\0\nUN:", 7) + "LT3-" + std::string(64, 'a') + "\nHN:MAC", "discovery multi-NUL extension preserved");
        } else if (name == "chat") {
            check(out.sequence == 43 && out.command == 0x800120, "chat fields");
            check(span(bytes, out.sequence_text) == "00043", "IV sequence spelling preserved");
            check(body == u8"中文:你好 👋\n第二行" && extra.empty(), "UTF-8, colon and newline preserved");
        } else if (name == "ack") check(out.command == 0x21 && body == "43", "receipt references sequence");
        else if (name == "offer") check(out.command == 0xa00120 && extra == u8"7:图片.png:43:6553f100:1000001:\a", "image offer bytes");
        else if (name == "getfile") check(out.command == 0x60 && body == "2d:7:0:", "hex transfer references");
        else if (name == "getdir") check(out.command == 0x800062 && body == "2d:7:", "directory request");
        else if (name == "empty") check(out.sequence == 0 && out.command == UINT32_MAX && body.empty(), "uint32 and unknown flags");
        else check(false, "unrecognized fixture");
        // Truncation before the required body NUL must never read past the buffer.
        for (uint32_t length = 0; length <= out.body.offset + out.body.length; ++length) {
            LT_WirePacket truncated = {};
            check(LT_WireParseV1(bytes.data(), length, &truncated) != 0, "truncated input rejected");
        }
        ++count;
    }
    check(count == 7, "all seven golden fixtures ran");
    const std::string nul(1, '\0');
    for (const auto &bad : {"1::u:h:32:", "1:-1:u:h:32:", "1:4294967296:u:h:32:", "1:1:u:h:4294967296:", "1:1:u:h:32x:", "1:1::h:32:", "1:1:u::32:", "1:1:u:h::"}) invalid(bad + nul);
    invalid("2:1:u:h:32:" + nul, 2);
    invalid(std::string("1:1:u\0h:host:32:", 16) + nul);
    invalid(std::string(65508, 'x'));
    LT_WirePacket output = {};
    check(LT_WireParseV1(nullptr, 10, &output) == 1, "null input");
    check(LT_WireParseV1(nullptr, 0, nullptr) == 1, "null output");
    std::cout << "PASS 7 synthetic v1 fixtures, UTF-8 byte spans, metadata, IV spelling, malformed/truncated packets and uint32 boundaries\n";
}
