#pragma once
#include <windows.h>
#include <string>
#include <vector>

struct Win7Release { std::wstring version, url, sha256, signature; unsigned long long length=0; };
int Win7VersionNumber(const std::wstring& version);
bool ParseWin7Release(const std::string& xml, const std::vector<BYTE>& publicKey, Win7Release& release, std::wstring& error);
bool VerifyWin7Payload(const std::wstring& path, const Win7Release& release, std::wstring& error);
