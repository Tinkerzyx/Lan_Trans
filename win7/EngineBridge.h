#pragma once
#include <windows.h>
#include <string>
#include <vector>

// Owns the DLL and all C ABI function pointers. Results are copied before LT_Free.
class EngineBridge {
    HMODULE module_ = nullptr;
    using NoArgs = char* (__cdecl*)();
    using Port = char* (__cdecl*)(int);
    using One = char* (__cdecl*)(const wchar_t*);
    using Two = char* (__cdecl*)(const wchar_t*, const wchar_t*);
    using Discover = char* (__cdecl*)(const wchar_t*, int);
    using Send = char* (__cdecl*)(const wchar_t*, const wchar_t*, const wchar_t* const*, int);
    using Free = void (__cdecl*)(void*);
    Port start_ = nullptr; NoArgs stop_ = nullptr, snapshot_ = nullptr, refresh_ = nullptr;
    One profile_ = nullptr, cancel_ = nullptr; Two receive_ = nullptr, image_ = nullptr;
    Discover discover_ = nullptr; Send send_ = nullptr; Free free_ = nullptr;
    bool running_ = false;
    std::string Copy(char* value);
public:
    EngineBridge() = default;
    EngineBridge(const EngineBridge&) = delete;
    EngineBridge& operator=(const EngineBridge&) = delete;
    ~EngineBridge();
    bool Load(const std::wstring& absolutePath, std::wstring& error);
    std::string Start(int port);
    std::string Stop();
    std::string Snapshot();
    std::string Refresh();
    std::string SetProfile(const std::wstring& name);
    std::string DiscoverPeer(const std::wstring& address, int port);
    std::string SendMessage(const std::wstring& peer, const std::wstring& body, const std::vector<std::wstring>& paths);
    std::string SendImage(const std::wstring& peer, const std::wstring& path);
    std::string Receive(const std::wstring& id, const std::wstring& directory);
    std::string Cancel(const std::wstring& id);
};
