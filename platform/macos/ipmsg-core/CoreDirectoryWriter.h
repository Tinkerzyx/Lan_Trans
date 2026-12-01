#pragma once
#include <sys/types.h>
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
// Original methods keep their formatter/traversal. Producer thread supplies a
// bounded sink; ordinary original IPC tests retain the original send behavior.
ssize_t LTIPDirectoryWrite(int,const void *,size_t,int);
#ifdef __cplusplus
}
#endif
