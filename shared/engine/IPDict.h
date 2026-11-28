#ifndef LANTRANS_IPDICT_H
#define LANTRANS_IPDICT_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Opaque, library-owned containers. Free with LT_IPFree (NULL is allowed).
   Values have NO wire type. Select interpretations explicitly.
   No concurrent calls on the same handle. No runtime dependencies beyond C++17. */
typedef struct LT_IPContainer LT_IPContainer;
typedef struct LT_IPBytes { const uint8_t *data; uint32_t length; } LT_IPBytes;
enum { LT_IP_OK = 0, LT_IP_INVALID = 1, LT_IP_LIMIT = 2,
       LT_IP_NOT_FOUND = 3, LT_IP_BUFFER = 4, LT_IP_MEMORY = 5 };
enum { LT_IP_FRAME = 1, LT_IP_DICT = 2, LT_IP_LIST = 3 };
enum { LT_IP_MAX_BYTES = 1048576, LT_IP_MAX_ENTRIES = 1024,
       LT_IP_MAX_KEY = 256, LT_IP_MAX_DEPTH = 16 };
/* Create DICT or LIST (FRAME is a serialization, not a container kind). */
int32_t LT_IPCreate(uint32_t kind, LT_IPContainer **output);
void LT_IPFree(LT_IPContainer *container);
/* FRAME consumes exactly the first complete frame, permitting trailing bytes.
   DICT/LIST consume the entire input. Empty raw containers are valid.
   Input is copied, may be freed immediately. Depth starts at zero.
   Failure: *output=NULL and *consumed=0. */
int32_t LT_IPParse(const uint8_t *bytes, uint32_t length, uint32_t format,
                  LT_IPContainer **output, uint32_t *consumed);
/* Explicit nested interpretation. Requires full consumption of the selected
   value, carries parent depth + 1, rejects depth >16. Returns an owned copy. */
int32_t LT_IPReadContainer(const LT_IPContainer *parent, uint32_t index,
                          uint32_t format, LT_IPContainer **output);
int32_t LT_IPCount(const LT_IPContainer *container, uint32_t *count);
int32_t LT_IPFind(const LT_IPContainer *dict, const uint8_t *key, uint32_t key_length,
                 uint32_t *index);
/* Borrowed bytes valid until mutation/free of container. Empty bytes may be NULL.
   LIST has an empty key. Neither keys nor values have implicit NUL termination.
   Failure clears both spans. No UTF-8/text guessing or conversion is performed. */
int32_t LT_IPEntry(const LT_IPContainer *container, uint32_t index,
                  LT_IPBytes *key, LT_IPBytes *value);
int32_t LT_IPInt(const LT_IPContainer *container, uint32_t index, int64_t *value);
/* Dictionary upsert retains original insertion position. Keys: 1..256 bytes,
   no NUL or colon; no UTF-8 validation. Values may be arbitrary bytes.
   LIST append uses NULL/0 key. All mutations are transactional on failure. */
int32_t LT_IPPutBytes(LT_IPContainer *container, const uint8_t *key, uint32_t key_length,
                     const uint8_t *bytes, uint32_t length);
int32_t LT_IPPutInt(LT_IPContainer *container, const uint8_t *key, uint32_t key_length,
                   int64_t value);
int32_t LT_IPPutContainer(LT_IPContainer *container, const uint8_t *key, uint32_t key_length,
                         const LT_IPContainer *child, uint32_t format);
/* Full frame, raw dictionary, or list serialization. No terminator is written.
   NULL bytes with capacity 0 queries exact required length (OK).
   Insufficient capacity returns BUFFER, sets length to required size, writes
   nothing. Other failures set length=0. Output must not alias container memory.
   Every operation is bounded by 1 MiB encoded bytes and 1024 immediate entries.
   Nesting is only interpreted explicitly; opaque raw bytes are not traversed. */
int32_t LT_IPPack(const LT_IPContainer *container, uint32_t format,
                 uint8_t *bytes, uint32_t capacity, uint32_t *length);
#ifdef __cplusplus
}
#endif
#endif
