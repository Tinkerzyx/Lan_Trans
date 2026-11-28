#include "../win7/UpdateService.h"
#include "../build/ProductVersion.h"
#include <windows.h>
#include <fstream>
#include <string>
#include <iostream>

std::wstring Win7InstallRoot() {
    wchar_t path[MAX_PATH]={}; DWORD n=GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_INSTALL_ROOT",path,MAX_PATH); return n && n<MAX_PATH ? path : L"";
}
static void Marker(const std::wstring& path,const std::wstring& value) {
    HANDLE f=CreateFileW(path.c_str(),GENERIC_WRITE,0,nullptr,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr); if(f==INVALID_HANDLE_VALUE) return;
    DWORD written=0; WriteFile(f,value.data(),static_cast<DWORD>(value.size()*sizeof(wchar_t)),&written,nullptr); CloseHandle(f);
}
int wmain(int argc,wchar_t** argv) {
    if(FAILED(CoInitializeEx(nullptr,COINIT_MULTITHREADED))) return 1;
    int result=0;
    if(argc==4 && (wcscmp(argv[1],L"--apply-update")==0 || wcscmp(argv[1],L"--recover-update")==0)) result=ApplyWin7Update(argv[2],wcstoul(argv[3],nullptr,10),wcscmp(argv[1],L"--recover-update")==0);
    else if(argc==3 && (wcscmp(argv[1],L"--parent")==0 || wcscmp(argv[1],L"--cancel-parent")==0)) {
        Win7UpdateResult update; update.directory=argv[2]; update.release.version=L"test"; std::wstring error;
        if(!StartWin7Update(update,error)) result=1;
        else if(wcscmp(argv[1],L"--cancel-parent")==0) Marker(std::wstring(argv[2])+L"\\cancelled",L"cancelled");
    } else if(argc==3 && wcscmp(argv[1],L"--online-check")==0) {
        auto update=CheckWin7Update(L"0.0.0"); std::wstring error;
        if(!update.error.empty() || update.release.version!=argv[2] || update.directory.empty() || !VerifyWin7Payload(update.directory+L"\\payload.exe",update.release,error)) { std::wcerr << L"FAIL " << update.error << L" " << error << L"\n"; result=1; }
        else std::wcout << L"PASS WinHTTP feed, pinned RSA signature and downloaded Win7 payload " << update.release.version << L"\n";
    } else if(argc==2 && wcscmp(argv[1],L"--recover-parent")==0) {
        result=RecoverInterruptedWin7Update()==1 ? 0 : 1;
    } else if(argc==3 && wcscmp(argv[1],L"--update-health")==0) {
#ifdef WIN7_TEST_HEALTH
        wchar_t version[64]={}; DWORD n=GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_NEXT_VERSION",version,64);
        if(!n || n>=64) result=1; else { Marker(std::wstring(argv[2])+L"\\healthy",std::wstring(version)+L":"+std::to_wstring(GetCurrentProcessId())); Sleep(1500); }
#else
        result=1;
#endif
    } else Marker(Win7InstallRoot()+L"\\restored",L"restored");
    CoUninitialize(); return result;
}
