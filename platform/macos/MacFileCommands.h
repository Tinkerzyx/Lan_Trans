#pragma once
#include "../../shared/engine/CryptoBackend.h"
#include <vector>
#include <cstdint>
namespace lt_session {
struct Command {
 enum Kind { Send, Accept, Reject, Note, FileOffer, FileSave, FileCancel, FileReject, ImageOffer } kind;
 uint64_t request=0;uint32_t note=0;std::vector<uint8_t> bytes;
 ~Command(){if(!bytes.empty())lt_crypto::wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));}
 Command(Kind k):kind(k){} Command(Command &&)=default;
 Command &operator=(Command &&s) noexcept {if(!bytes.empty())lt_crypto::wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));kind=s.kind;request=s.request;note=s.note;bytes=std::move(s.bytes);return *this;}
 Command(const Command &)=delete;Command &operator=(const Command &)=delete;
};
}
