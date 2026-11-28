#include "../core/DeviceIdentity.h"
#include <iostream>
#include <stdexcept>

int main() {
    try {
        const std::string guidA = "12345678-1234-1234-1234-123456789abc";
        const std::string guidB = "abcdefab-1234-1234-1234-123456789abc";
        const std::string uuidA = "11111111-2222-3333-4444-555555555555";
        const std::string uuidB = "99999999-2222-3333-4444-555555555555";
        auto identity = DeviceIdentity::FromComponents(guidA, uuidA);
        if (!DeviceIdentity::IsToken(identity.c_str()) || DeviceIdentity::Peer(identity.c_str()).size() != 71) throw std::runtime_error("Invalid device token");
        if (identity != DeviceIdentity::FromComponents("{12345678123412341234123456789ABC}", uuidA)) throw std::runtime_error("Normalization changed identity");
        if (identity == DeviceIdentity::FromComponents(guidB, uuidA)) throw std::runtime_error("Different OS installations were merged");
        if (identity == DeviceIdentity::FromComponents(guidA, uuidB)) throw std::runtime_error("Cloned MachineGuid with distinct firmware UUID was merged");
        if (DeviceIdentity::FromComponents(guidA, "") != DeviceIdentity::FromComponents(guidA, "00000000-0000-0000-0000-000000000000")) throw std::runtime_error("Missing firmware normalization failed");
        bool rejected = false;
        try { DeviceIdentity::FromComponents("invalid", uuidA); } catch (const std::exception &) { rejected = true; }
        if (!rejected) throw std::runtime_error("Invalid machine identity must fail closed");
        if (DeviceIdentity::Local() != DeviceIdentity::Local()) throw std::runtime_error("Local machine identity is not stable");
        std::cout << "PASS machine identity normalization, independent machine/firmware components, invalid data rejection and repeated reads\n";
        return 0;
    } catch (const std::exception &failure) { std::cerr << failure.what() << '\n'; return 1; }
}
