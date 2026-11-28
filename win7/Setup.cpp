#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <objbase.h>
#include "Install.h"

int WINAPI wWinMain(HINSTANCE,HINSTANCE,PWSTR,int) {
    int argc=0; LPWSTR* argv=CommandLineToArgvW(GetCommandLineW(),&argc);
    bool verify=argv && argc==2 && wcscmp(argv[1],L"--verify-bundle")==0; if(argv) LocalFree(argv);
    HRSRC resource=FindResourceW(nullptr,MAKEINTRESOURCEW(101),RT_RCDATA); HGLOBAL loaded=resource ? LoadResource(nullptr,resource) : nullptr;
    DWORD size=resource ? SizeofResource(nullptr,resource) : 0; const BYTE* data=loaded ? static_cast<const BYTE*>(LockResource(loaded)) : nullptr;
    if(!data || size<1024 || data[0]!='M' || data[1]!='Z') { if(!verify) MessageBoxW(nullptr,L"安装包不完整。",L"LanTrans Win7",MB_ICONERROR); return 1; }
    if(verify) return 0;
    if(FAILED(CoInitializeEx(nullptr,COINIT_APARTMENTTHREADED))) return 1;
    if(MessageBoxW(nullptr,L"安装 LanTrans Win7 64 位版本？\n\n创建桌面和开始菜单快捷方式，登录时自动启动到托盘。",L"LanTrans Win7 安装程序",MB_OKCANCEL|MB_ICONQUESTION)!=IDOK) { CoUninitialize(); return 0; }
    HANDLE mutex=CreateMutexW(nullptr,FALSE,L"Local\\LanTrans.Win7.InstallUpdate"); DWORD lock=mutex ? WaitForSingleObject(mutex,0) : WAIT_FAILED;
    if(lock!=WAIT_OBJECT_0 && lock!=WAIT_ABANDONED) { if(mutex)CloseHandle(mutex); MessageBoxW(nullptr,L"正在安装或更新，请稍后重试。",L"LanTrans Win7",MB_ICONWARNING); CoUninitialize(); return 1; }
    std::wstring error; if(!InstallWin7Payload(data,size,error)) { ReleaseMutex(mutex); CloseHandle(mutex); MessageBoxW(nullptr,error.c_str(),L"LanTrans Win7",MB_ICONWARNING); CoUninitialize(); return 1; }
    ReleaseMutex(mutex); CloseHandle(mutex);
    std::wstring app=Win7InstallRoot()+L"\\LanTrans.exe"; HINSTANCE result=ShellExecuteW(nullptr,L"open",app.c_str(),nullptr,Win7InstallRoot().c_str(),SW_SHOWNORMAL);
    if(reinterpret_cast<INT_PTR>(result)<=32) { MessageBoxW(nullptr,L"安装完成，但无法自动启动。请使用桌面快捷方式。",L"LanTrans Win7",MB_ICONWARNING); CoUninitialize(); return 1; }
    CoUninitialize(); return 0;
}
