#ifndef LANTRANS_MAC_IDENTITY_INTERNAL_H
#define LANTRANS_MAC_IDENTITY_INTERNAL_H
// Private implementation/test seam, not a production C ABI or installed SDK.
#include "MacIdentity.h"
#include <array>
#include <string_view>
namespace lt_mac_identity {
using UuidReader=int32_t (*)(uint8_t *,uint32_t,uint32_t *);
using Sha256=bool (*)(const uint8_t *,uint32_t,uint8_t *);
bool normalize(std::string_view input,std::array<uint8_t,32> &out);
std::array<uint8_t,57> material(const std::array<uint8_t,32> &uuid);
int32_t readUsing(UuidReader read,Sha256 hash,uint8_t *out,uint32_t capacity,uint32_t *length);
}
#endif
