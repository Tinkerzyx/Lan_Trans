#pragma once
#include "UpdateContract.h"
#include <string>

struct Win7UpdateResult { Win7Release release; std::wstring directory; std::wstring error; };
Win7UpdateResult CheckWin7Update(const std::wstring& currentVersion);
bool StartWin7Update(const Win7UpdateResult& update, std::wstring& error);
int ApplyWin7Update(const std::wstring& job, DWORD parentId, bool recover);
int RecoverInterruptedWin7Update();
bool MarkWin7UpdateHealthy(const std::wstring& job);
