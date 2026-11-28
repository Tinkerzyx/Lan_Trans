#include "../upstream/ipmsg-master/src/ipmsg.h"
#include "DeviceIdentity.h"
#include <algorithm>
#include <cctype>
#include <stdexcept>
#include <vector>

namespace {
std::string Normalize(const std::string &value) {
    std::string result;
    for (unsigned char character : value) {
        if (std::isxdigit(character)) result += static_cast<char>(std::tolower(character));
        else if (character != '-' && character != '{' && character != '}' && !std::isspace(character)) return "";
    }
    if (result.size() != 32 || result == std::string(32, '0') || result == std::string(32, 'f')) return "";
    return result;
}
std::string MachineGuid() {
    HKEY key = NULL;
    if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, L"SOFTWARE\\Microsoft\\Cryptography", 0, KEY_READ | KEY_WOW64_64KEY, &key) != ERROR_SUCCESS)
        throw std::runtime_error("Cannot read the machine identity from Windows.");
    WCHAR value[128] = {};
    DWORD length = sizeof(value), type = 0;
    LONG status = RegQueryValueExW(key, L"MachineGuid", NULL, &type, reinterpret_cast<BYTE *>(value), &length);
    RegCloseKey(key);
    if (status != ERROR_SUCCESS || type != REG_SZ || length < sizeof(WCHAR) || length > sizeof(value))
        throw std::runtime_error("Windows MachineGuid is unavailable.");
    value[127] = 0;
    std::string result;
    for (const WCHAR *character = value; *character; character++) {
        if (*character > 127) throw std::runtime_error("Invalid Windows MachineGuid.");
        result += static_cast<char>(*character);
    }
    return result;
}
std::string SystemUuid() {
    const DWORD provider = 0x52534d42;
    UINT length = GetSystemFirmwareTable(provider, 0, NULL, 0);
    if (length < 8 || length > 1024 * 1024) return "";
    std::vector<BYTE> table(length);
    if (GetSystemFirmwareTable(provider, 0, table.data(), length) != length) return "";
    DWORD declared = 0;
    memcpy(&declared, table.data() + 4, sizeof(declared));
    size_t end = std::min<size_t>(length, static_cast<size_t>(declared) + 8);
    for (size_t offset = 8; offset + 4 <= end;) {
        BYTE type = table[offset], size = table[offset + 1];
        if (size < 4 || offset + size > end) return "";
        if (type == 1 && size >= 24) {
            const char *hex = "0123456789abcdef";
            std::string uuid;
            for (size_t index = offset + 8; index < offset + 24; index++) { uuid += hex[table[index] >> 4]; uuid += hex[table[index] & 15]; }
            return Normalize(uuid);
        }
        if (type == 127) break;
        offset += size;
        while (offset + 1 < end && (table[offset] || table[offset + 1])) offset++;
        offset += 2;
    }
    return "";
}
}

std::string DeviceIdentity::FromComponents(const std::string &machineGuid, const std::string &systemUuid) {
    std::string guid = Normalize(machineGuid);
    if (guid.empty()) throw std::runtime_error("Invalid machine identity; refusing to use a shared or random application identity.");
    std::string material = "LanTrans/device/v1\n" + guid + "\n" + Normalize(systemUuid);
    HCRYPTPROV provider = 0;
    HCRYPTHASH hash = 0;
    BYTE digest[32] = {};
    DWORD size = sizeof(digest);
    bool success = CryptAcquireContextW(&provider, NULL, NULL, PROV_RSA_AES, CRYPT_VERIFYCONTEXT) &&
        CryptCreateHash(provider, CALG_SHA_256, 0, 0, &hash) &&
        CryptHashData(hash, reinterpret_cast<const BYTE *>(material.data()), static_cast<DWORD>(material.size()), 0) &&
        CryptGetHashParam(hash, HP_HASHVAL, digest, &size, 0);
    if (hash) CryptDestroyHash(hash);
    if (provider) CryptReleaseContext(provider, 0);
    if (!success) throw std::runtime_error("Cannot hash the machine identity.");
    std::string token = "LT3-";
    const char *hex = "0123456789abcdef";
    for (BYTE value : digest) { token += hex[value >> 4]; token += hex[value & 15]; }
    return token;
}
std::string DeviceIdentity::Local() { return FromComponents(MachineGuid(), SystemUuid()); }
bool DeviceIdentity::IsToken(const char *value) {
    if (!value || strlen(value) != 68 || strncmp(value, "LT3-", 4)) return false;
    for (size_t index = 4; index < 68; index++) if (!(value[index] >= '0' && value[index] <= '9') && !(value[index] >= 'a' && value[index] <= 'f')) return false;
    return true;
}
std::string DeviceIdentity::Peer(const char *value) { return IsToken(value) ? "device-" + std::string(value + 4) : ""; }
