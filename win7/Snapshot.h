#pragma once
#include <string>
#include <vector>

struct PeerInfo { std::wstring id, name, address, machine; bool online = false; };
struct MessageInfo {
    std::wstring id, peer, name, direction, body, files, kind, transfer, delivery, directory;
    std::wstring imagePath, imageState;
    long long time = 0, imageSize = 0;
};
struct EngineSnapshot { std::wstring deviceId, nickname; std::vector<PeerInfo> peers; std::vector<MessageInfo> messages; };

bool ParseSnapshot(const std::string& xml, EngineSnapshot& result, std::wstring& error);
bool ParseResult(const std::string& xml, std::wstring& error, std::wstring* packet = nullptr);
