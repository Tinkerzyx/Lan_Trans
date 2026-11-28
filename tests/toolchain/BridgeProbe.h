#pragma once
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Toolchain fixture only. These functions are not the LanTrans engine API. */
char *LT_ProbeCopyUtf8(const char *input, size_t length);
void LT_ProbeFree(void *value);

#ifdef __cplusplus
}
#endif
