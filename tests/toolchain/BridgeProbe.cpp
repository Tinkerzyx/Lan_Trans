#include "BridgeProbe.h"
#include <cstdlib>
#include <cstring>
#include <limits>

char *LT_ProbeCopyUtf8(const char *input, size_t length) {
    if ((!input && length) || length == std::numeric_limits<size_t>::max()) return nullptr;
    char *result = static_cast<char *>(std::malloc(length + 1));
    if (!result) return nullptr;
    if (length) std::memcpy(result, input, length);
    result[length] = '\0';
    return result;
}

void LT_ProbeFree(void *value) { std::free(value); }
