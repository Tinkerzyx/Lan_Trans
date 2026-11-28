#pragma once
#include <string>

class DeviceIdentity {
public:
    static std::string Local();
    static std::string FromComponents(const std::string &machineGuid, const std::string &systemUuid);
    static bool IsToken(const char *value);
    static std::string Peer(const char *value);
};
