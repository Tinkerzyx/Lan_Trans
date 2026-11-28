#include "../../upstream/ipmsg-master/src/TLib/tlib.h"
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

// Reference serializer used by the existing Windows engine; not a packet capture.
static void emit(std::ostream &output, const char *name, const IPDict &dict) {
    std::vector<BYTE> bytes(dict.pack_size());
    const size_t count = dict.pack(bytes.data(), bytes.size());
    if (!count || count + 1 != bytes.size() || bytes[count] != 0) throw std::runtime_error("Reference pack failed");
    bytes.resize(count); // pack_size includes a scratch NUL; pack's wire length excludes it.
    IPDict decoded;
    if (decoded.unpack(bytes.data(), count) != count) throw std::runtime_error("Reference unpack failed");
    std::vector<BYTE> again(decoded.pack_size());
    if (decoded.pack(again.data(), again.size()) != count)
        throw std::runtime_error("Reference round trip changed size");
    again.resize(count);
    if (again != bytes)
        throw std::runtime_error("Reference round trip changed bytes");
    const char *hex = "0123456789abcdef";
    output << name << ' ';
    for (BYTE value : bytes) output << hex[value >> 4] << hex[value & 15];
    output << '\n';
}

int main(int argc, char **argv) {
    try {
        if (argc != 2) throw std::runtime_error("Expected output path");
        std::ofstream output(argv[1], std::ios::binary);
        if (!output) throw std::runtime_error("Cannot open output");
        output << "# Windows upstream IPDict serializer reference; synthetic inputs, not network captures\n";
        IPDict empty; emit(output, "empty", empty);
        IPDict integers;
        integers.put_int("ZERO", 0); integers.put_int("NEG", -2000);
        integers.put_int("MAX", 0x7fffffffffffffffLL);
        emit(output, "integers", integers);
        IPDict text;
        text.put_str("BODY", u8"中文消息 👋:line1\nline2"); text.put_str("EMPTY", "");
        emit(output, "utf8-empty", text);
        const BYTE binary[] = {0, ':', 0xff, 'Z', 0, 0x80};
        IPDict bytes; bytes.put_bytes("DATA", binary, sizeof(binary)); emit(output, "binary-nul", bytes);
        IPDict order; order.put_str("Z", "first"); order.put_str("A", "second");
        emit(output, "insertion-order", order);
        order.put_str("Z", "updated"); emit(output, "replace-key", order);
        IPDict child; child.put_str("NAME", u8"资料"); child.put_int("SIZE", 17);
        IPDict nested; nested.put_dict("DICT", child); nested.put_ipdict("IPDICT", child);
        emit(output, "nested", nested);
        IPDictIntList values; values.push_back(-1); values.push_back(0); values.push_back(2048);
        IPDict list; list.put_int_list("VALUES", values); emit(output, "integer-list", list);
        output.flush(); if (!output) throw std::runtime_error("Cannot write output");
        std::cout << "PASS 8 upstream IPDict serializer vectors and exact-byte upstream round trips\n";
        return 0;
    } catch (const std::exception &error) { std::cerr << error.what() << '\n'; return 1; }
}
