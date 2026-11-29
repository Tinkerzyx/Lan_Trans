#include "../../shared/engine/FileWire.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    LT_FGrant grant = {0};
    LT_FRequest a = {0}, b = {0};
    a.offer = 100; a.file_id = 7; a.packet = 900000; a.mode = 0x62;
    b.offer = 101; b.file_id = 7; b.packet = 12; b.mode = 0x60;
    assert(LT_FGrantBegin(&grant, 1, 1, a.offer, a.file_id, 0) == 0);
    assert(LT_FGrantAuthorize(&grant, &a, 1, 1, 1) == 0);
    assert(LT_FGrantAuthorize(&grant, &a, 1, 1, 2) != 0);
    LT_FGrantEnd(&grant);
    assert(LT_FGrantBegin(&grant, 1, 2, b.offer, b.file_id, 3) == 0);
    assert(LT_FGrantAuthorize(&grant, &a, 1, 2, 4) != 0);
    assert(LT_FGrantAuthorize(&grant, &b, 1, 2, 4) == 0);
    LT_FGrantEnd(&grant);
    assert(LT_FGrantBegin(&grant, 1, 3, a.offer, a.file_id, 5) != 0);
    for (uint32_t i = 0; i < 20; ++i) {
        LT_FRequest next = {0}; next.offer = 200 + i; next.file_id = i; next.mode = 0x60;
        next.packet = (i % 2 == 0) ? 800000 - i : 20 + i;
        assert(LT_FGrantBegin(&grant, 1, 10 + i, next.offer, next.file_id, 10 + i) == 0);
        assert(LT_FGrantAuthorize(&grant, &a, 1, 10 + i, 10 + i) != 0);
        assert(LT_FGrantAuthorize(&grant, &next, 1, 10 + i, 10 + i) == 0);
        LT_FGrantEnd(&grant);
    }
    puts("PASS true C11 new offer accepts lower packet, old offer cannot fetch new file, consumed/reused offer denied");
    return 0;
}
