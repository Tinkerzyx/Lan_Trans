#include "EngineBridge.h"
#include <stdexcept>

std::string EngineBridge::Copy(char* value) {
    if (!value) throw std::runtime_error("Engine returned no result");
    try { std::string result(value); free_(value); return result; }
    catch (...) { free_(value); throw; }
}
EngineBridge::~EngineBridge() {
    if (running_) { try { Stop(); } catch (...) {} }
    if (module_) FreeLibrary(module_);
}
bool EngineBridge::Load(const std::wstring& path, std::wstring& error) {
    if (module_) { error = L"引擎已经加载。"; return false; }
    module_ = LoadLibraryExW(path.c_str(), NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
    if (!module_) { error = L"无法加载通信引擎，系统错误：" + std::to_wstring(GetLastError()); return false; }
#define LT_GET(field, type, name) field = reinterpret_cast<type>(GetProcAddress(module_, name)); if (!field) { error = L"通信引擎接口不完整。"; FreeLibrary(module_); module_ = nullptr; return false; }
    LT_GET(free_, Free, "LT_Free"); LT_GET(start_, Port, "LT_Start"); LT_GET(stop_, NoArgs, "LT_Stop");
    LT_GET(snapshot_, NoArgs, "LT_GetSnapshot"); LT_GET(refresh_, NoArgs, "LT_Refresh");
    LT_GET(profile_, One, "LT_SetProfile"); LT_GET(discover_, Discover, "LT_Discover");
    LT_GET(receive_, Two, "LT_ReceiveFiles"); LT_GET(cancel_, One, "LT_CancelTransfer");
    LT_GET(image_, Two, "LT_SendImage"); LT_GET(send_, Send, "LT_SendMessage");
#undef LT_GET
    return true;
}
std::string EngineBridge::Start(int port) { auto result = Copy(start_(port)); running_ = result.find("ok=\"0\"") == std::string::npos; return result; }
std::string EngineBridge::Stop() { auto result = Copy(stop_()); running_ = false; return result; }
std::string EngineBridge::Snapshot() { return Copy(snapshot_()); }
std::string EngineBridge::Refresh() { return Copy(refresh_()); }
std::string EngineBridge::SetProfile(const std::wstring& name) { return Copy(profile_(name.c_str())); }
std::string EngineBridge::DiscoverPeer(const std::wstring& address, int port) { return Copy(discover_(address.c_str(), port)); }
std::string EngineBridge::SendMessage(const std::wstring& peer, const std::wstring& body, const std::vector<std::wstring>& paths) {
    std::vector<const wchar_t*> names; for (const auto& path : paths) names.push_back(path.c_str());
    return Copy(send_(peer.c_str(), body.c_str(), names.empty() ? nullptr : names.data(), static_cast<int>(names.size())));
}
std::string EngineBridge::SendImage(const std::wstring& peer, const std::wstring& path) { return Copy(image_(peer.c_str(), path.c_str())); }
std::string EngineBridge::Receive(const std::wstring& id, const std::wstring& directory) { return Copy(receive_(id.c_str(), directory.c_str())); }
std::string EngineBridge::Cancel(const std::wstring& id) { return Copy(cancel_(id.c_str())); }
