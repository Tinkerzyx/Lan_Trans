#pragma once
#include <windows.h>
#include <string>
std::wstring Win7InstallRoot();
bool Win7Running();
bool ConfigureWin7Startup(bool enable);
bool InstallWin7Payload(const BYTE* data, DWORD size, std::wstring& error);
int UninstallWin7(const std::wstring& self);
int FinishUninstallWin7(const std::wstring& self, DWORD parentId);
