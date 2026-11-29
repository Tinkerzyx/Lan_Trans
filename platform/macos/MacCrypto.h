#ifndef LANTRANS_MAC_CRYPTO_H
#define LANTRANS_MAC_CRYPTO_H
#include "../../shared/engine/Crypto.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_MacCtr LT_MacCtr;
/* Strict canonical PKCS#1 DER, RSA2048/e65537 only. private_key is 0 or 1.
   Input borrowed for the call; output owns a SecKey, release with KeyFree.
   No keychain writes; no built-in/default keys. Failure sets *output=NULL. */
int32_t LT_MacCryptoKeyImport(const uint8_t *der,uint32_t length,uint32_t private_key,LT_CKey **output);
/* Ephemeral system RSA2048 generation; no Keychain writes or default key.
   Export copies canonical PKCS#1 DER. Private DER is caller-sensitive.
   NULL/0 queries; BUFFER reports required length. Failure clears up to 4096. */
int32_t LT_MacCryptoKeyGenerate(LT_CKey **output);
int32_t LT_MacCryptoKeyExport(const LT_CKey *,uint32_t private_key,uint8_t *output,uint32_t capacity,uint32_t *written);
void LT_MacCryptoKeyFree(LT_CKey *key);
/* Stateful CTR update; key=32 and IV=16 explicit byte lengths; no padding.
   Max total 60000 bytes/context. Output may equal input for CTR only.
   Short buffer does not advance stream; failure clears writable output and
   sets written=0 (BUFFER reports needed size). A crypto failure poisons stream. */
int32_t LT_MacCtrCreate(const uint8_t *key,uint32_t key_length,const uint8_t *iv,uint32_t iv_length,LT_MacCtr **output);
int32_t LT_MacCtrUpdate(LT_MacCtr *,const uint8_t *input,uint32_t length,uint8_t *output,uint32_t capacity,uint32_t *written);
/* File-only stream, capped at 64GiB + bounded header; ordinary CTR remains 60000. */
int32_t LT_MacFileCtrCreate(const uint8_t *key,const uint8_t *iv,LT_MacCtr **out);
void LT_MacCtrFree(LT_MacCtr *stream);
#ifdef __cplusplus
}
#endif
#endif
