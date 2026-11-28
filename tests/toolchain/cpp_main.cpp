#include "BridgeProbe.h"
#include <cstring>
#include <iostream>

int main() {
    const char *expected = u8"LanTrans 中文互传 👋 / UTF-8";
    char *copied = LT_ProbeCopyUtf8(expected, std::strlen(expected));
    if (!copied) return 1;
    const bool same = std::strcmp(copied, expected) == 0;
    LT_ProbeFree(copied);
    if (!same) return 1;
    std::cout << "PASS C++ executable and UTF-8 C ABI round trip" << std::endl;
    return 0;
}
