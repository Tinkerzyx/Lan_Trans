#include "../../shared/engine/IPDict.h"
#include "../../shared/engine/WirePacket.h"
#include <stdio.h>
#include <string.h>

_Static_assert(sizeof(uint32_t) == 4, "32-bit ABI fields");
_Static_assert(sizeof(int64_t) == 8, "64-bit signed integers");
int main(void) {
    LT_IPContainer *dict = NULL;
    const uint8_t key[] = {'N'};
    uint32_t size = 0, used = 0;
    uint8_t bytes[64];
    LT_IPContainer *decoded = NULL;
    int64_t value = 0;
    if (LT_IPCreate(LT_IP_DICT, &dict) != LT_IP_OK) return 1;
    if (LT_IPPutInt(dict, key, 1, INT64_MIN) != LT_IP_OK) return 2;
    if (LT_IPPack(dict, LT_IP_FRAME, NULL, 0, &size) != LT_IP_OK || size >= sizeof(bytes)) return 3;
    memset(bytes, 0xcc, sizeof(bytes));
    if (LT_IPPack(dict, LT_IP_FRAME, bytes, size, &used) != LT_IP_OK || used != size || bytes[size] != 0xcc) return 4;
    if (LT_IPParse(bytes, used, LT_IP_FRAME, &decoded, &size) != LT_IP_OK || size != used) return 5;
    LT_IPFree(dict);
    if (LT_IPInt(decoded, 0, &value) != LT_IP_OK || value != INT64_MIN) return 6;
    LT_IPFree(decoded);
    puts("PASS C11 headers and C caller -> C++ IPDict ownership, length and INT64_MIN round trip");
    return 0;
}
