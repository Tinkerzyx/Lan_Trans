#include "../win7/Install.h"
#include <windows.h>
#include <fstream>
#include <iterator>
#include <iostream>
#include <vector>

int wmain(int argc,wchar_t** argv) {
    if(argc!=2 || FAILED(CoInitializeEx(nullptr,COINIT_APARTMENTTHREADED))) return 1;
    int result=1;
    try {
        std::ifstream file(argv[1],std::ios::binary); std::vector<BYTE> bytes((std::istreambuf_iterator<char>(file)),{}); if(bytes.empty()) throw std::runtime_error("fixture empty");
        if(Win7Running()) throw std::runtime_error("another LanTrans instance is running");
        std::wstring error; if(!InstallWin7Payload(bytes.data(),static_cast<DWORD>(bytes.size()),error)) throw std::runtime_error("installation failed");
        auto installed=Win7InstallRoot()+L"\\LanTrans.exe"; std::ifstream output(installed,std::ios::binary); std::vector<BYTE> copy((std::istreambuf_iterator<char>(output)),{});
        if(copy!=bytes) throw std::runtime_error("installed binary differs");
        wchar_t desktop[MAX_PATH],menu[MAX_PATH]; GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_DESKTOP",desktop,MAX_PATH); GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_MENU",menu,MAX_PATH);
        if(GetFileAttributesW((std::wstring(desktop)+L"\\LanTrans Win7.lnk").c_str())==INVALID_FILE_ATTRIBUTES || GetFileAttributesW((std::wstring(menu)+L"\\LanTrans Win7\\LanTrans Win7.lnk").c_str())==INVALID_FILE_ATTRIBUTES) throw std::runtime_error("shortcut missing");
        HKEY run=nullptr; if(RegOpenKeyExW(HKEY_CURRENT_USER,L"Software\\LanTransTests\\Win7Run",0,KEY_QUERY_VALUE|KEY_SET_VALUE|KEY_WOW64_64KEY,&run)!=ERROR_SUCCESS) throw std::runtime_error("startup registration missing");
        wchar_t value[1024]={}; DWORD type=0,size=sizeof(value);
        bool startup=RegQueryValueExW(run,L"LanTrans",nullptr,&type,reinterpret_cast<BYTE*>(value),&size)==ERROR_SUCCESS && type==REG_SZ && std::wstring(value)==L"\""+installed+L"\" --start-hidden";
        if(!startup) { RegCloseKey(run); throw std::runtime_error("startup target or hidden argument incorrect"); }
        if(!ConfigureWin7Startup(false)) { RegCloseKey(run); throw std::runtime_error("startup removal failed"); }
        size=sizeof(value); if(RegQueryValueExW(run,L"LanTrans",nullptr,&type,reinterpret_cast<BYTE*>(value),&size)!=ERROR_FILE_NOT_FOUND) { RegCloseKey(run); throw std::runtime_error("owned startup remained"); }
        const wchar_t* other=L"\"C:\\Other Edition\\LanTrans.exe\" --start-hidden";
        RegSetValueExW(run,L"LanTrans",0,REG_SZ,reinterpret_cast<const BYTE*>(other),static_cast<DWORD>((wcslen(other)+1)*sizeof(wchar_t)));
        if(!ConfigureWin7Startup(false)) { RegCloseKey(run); throw std::runtime_error("foreign startup cleanup failed"); }
        size=sizeof(value); bool preserved=RegQueryValueExW(run,L"LanTrans",nullptr,&type,reinterpret_cast<BYTE*>(value),&size)==ERROR_SUCCESS && wcscmp(value,other)==0; RegCloseKey(run);
        if(!preserved) throw std::runtime_error("another edition startup was removed");
        HANDLE mutex=CreateMutexW(nullptr,TRUE,L"Global\\LanTrans.SingleMachine");
        if(!mutex || GetLastError()==ERROR_ALREADY_EXISTS) throw std::runtime_error("mutex fixture");
        bool accepted=InstallWin7Payload(bytes.data(),static_cast<DWORD>(bytes.size()),error); ReleaseMutex(mutex); CloseHandle(mutex);
        if(accepted) throw std::runtime_error("installed while running");
        std::cout << "PASS isolated native installation, exact payload, shortcuts, startup registration/ownership cleanup and running-instance guard\n"; result=0;
    } catch(const std::exception& e) { std::cerr << "FAIL " << e.what() << "\n"; }
    CoUninitialize(); return result;
}
