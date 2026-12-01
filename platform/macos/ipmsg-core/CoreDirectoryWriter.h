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

#ifdef __OBJC__
@class NSArray, NSDictionary, NSFileManager, NSString;
#ifdef __cplusplus
extern "C" {
#endif
// No active producer: original Foundation behavior. Active producer: consume
// its budgeted list and reject cancellation/unsupported metadata immediately.
NSArray *LTIPDirectoryChildren(NSFileManager *,NSString *);
NSDictionary *LTIPDirectoryAttributes(NSFileManager *,NSString *);
#ifdef __cplusplus
}
#endif
#endif
