#define WIN32_LEAN_AND_MEAN
#include "Install.h"
#include "../build/ProductVersion.h"
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <wrl/client.h>
#include <cstring>
#include <vector>
using Microsoft::WRL::ComPtr;

static std::wstring Folder(int csidl) { wchar_t value[MAX_PATH]={}; return SUCCEEDED(SHGetFolderPathW(nullptr,csidl,nullptr,SHGFP_TYPE_CURRENT,value)) ? value : L""; }
std::wstring Win7InstallRoot() {
#ifdef LANTRANS_WIN7_TESTING
    wchar_t overridePath[MAX_PATH]={}; DWORD count=GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_INSTALL_ROOT",overridePath,MAX_PATH);
    if(count>0 && count<MAX_PATH) return overridePath;
#endif
    auto path=Folder(CSIDL_LOCAL_APPDATA); return path.empty() ? L"" : path+L"\\Programs\\LanTrans-Win7";
}
bool Win7Running() { HANDLE mutex=OpenMutexW(SYNCHRONIZE,FALSE,L"Global\\LanTrans.SingleMachine"); if(mutex) { CloseHandle(mutex); return true; } return GetLastError()==ERROR_ACCESS_DENIED; }
bool ConfigureWin7Startup(bool enable) {
#ifdef LANTRANS_WIN7_TESTING
    const wchar_t* path=L"Software\\LanTransTests\\Win7Run";
#else
    const wchar_t* path=L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
#endif
    std::wstring command=L"\""+Win7InstallRoot()+L"\\LanTrans.exe\" --start-hidden";
    HKEY key=nullptr; LONG status=enable ? RegCreateKeyExW(HKEY_CURRENT_USER,path,0,nullptr,0,KEY_QUERY_VALUE|KEY_SET_VALUE|KEY_WOW64_64KEY,nullptr,&key,nullptr) : RegOpenKeyExW(HKEY_CURRENT_USER,path,0,KEY_QUERY_VALUE|KEY_SET_VALUE|KEY_WOW64_64KEY,&key);
    if(status==ERROR_FILE_NOT_FOUND && !enable) return true;
    if(status!=ERROR_SUCCESS) return false;
    bool ok=true;
    if(enable) ok=RegSetValueExW(key,L"LanTrans",0,REG_SZ,reinterpret_cast<const BYTE*>(command.c_str()),static_cast<DWORD>((command.size()+1)*sizeof(wchar_t)))==ERROR_SUCCESS;
    else {
        wchar_t value[1024]={}; DWORD type=0,size=sizeof(value);
        LONG read=RegQueryValueExW(key,L"LanTrans",nullptr,&type,reinterpret_cast<BYTE*>(value),&size);
        if(read==ERROR_SUCCESS && type==REG_SZ && size>=sizeof(wchar_t) && size<=sizeof(value) && value[(size/sizeof(wchar_t))-1]==0 && _wcsicmp(value,command.c_str())==0) ok=RegDeleteValueW(key,L"LanTrans")==ERROR_SUCCESS;
    }
    RegCloseKey(key); return ok;
}
static std::wstring DesktopShortcut() {
#ifdef LANTRANS_WIN7_TESTING
    wchar_t path[MAX_PATH]={}; DWORD n=GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_DESKTOP",path,MAX_PATH); if(n && n<MAX_PATH) return std::wstring(path)+L"\\LanTrans Win7.lnk";
#endif
    return Folder(CSIDL_DESKTOPDIRECTORY)+L"\\LanTrans Win7.lnk";
}
static std::wstring MenuDirectory() {
#ifdef LANTRANS_WIN7_TESTING
    wchar_t path[MAX_PATH]={}; DWORD n=GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_MENU",path,MAX_PATH); if(n && n<MAX_PATH) return std::wstring(path)+L"\\LanTrans Win7";
#endif
    return Folder(CSIDL_PROGRAMS)+L"\\LanTrans Win7";
}
static const wchar_t* UninstallRegistry() {
#ifdef LANTRANS_WIN7_TESTING
    return L"Software\\LanTransTests\\Win7Uninstall";
#else
    return L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\LanTransWin7";
#endif
}
static bool Shortcut(const std::wstring& path,const std::wstring& target,bool create) {
    ComPtr<IShellLinkW> link; if(FAILED(CoCreateInstance(CLSID_ShellLink,nullptr,CLSCTX_INPROC_SERVER,IID_PPV_ARGS(&link)))) return false;
    ComPtr<IPersistFile> persist; if(FAILED(link.As(&persist))) return false;
    if(!create) { wchar_t value[MAX_PATH]={}; WIN32_FIND_DATAW data={}; return SUCCEEDED(persist->Load(path.c_str(),STGM_READ)) && SUCCEEDED(link->GetPath(value,MAX_PATH,&data,SLGP_RAWPATH)) && _wcsicmp(value,target.c_str())==0; }
    if(GetFileAttributesW(path.c_str())!=INVALID_FILE_ATTRIBUTES && !Shortcut(path,target,false)) return false;
    return SUCCEEDED(link->SetPath(target.c_str())) && SUCCEEDED(link->SetWorkingDirectory(Win7InstallRoot().c_str())) && SUCCEEDED(link->SetIconLocation(target.c_str(),0)) && SUCCEEDED(persist->Save(path.c_str(),TRUE));
}
static bool AllowsInstall(const std::wstring& target) {
    if(GetFileAttributesW(target.c_str())==INVALID_FILE_ATTRIBUTES) return true;
    DWORD ignored=0, size=GetFileVersionInfoSizeW(target.c_str(),&ignored); if(!size || size>1024*1024) return false;
    std::vector<BYTE> bytes(size); if(!GetFileVersionInfoW(target.c_str(),0,size,bytes.data())) return false;
    VS_FIXEDFILEINFO* info=nullptr; UINT length=0; if(!VerQueryValueW(bytes.data(),L"\\",reinterpret_cast<void**>(&info),&length) || !info || length<sizeof(*info)) return false;
    std::wstring title=LT_WINDOW_TITLE_W, version=title.substr(title.find(L"Ver. ")+5); unsigned major=0,minor=0,patch=0;
    if(swscanf_s(version.c_str(),L"%u.%u.%u",&major,&minor,&patch)!=3) return false;
    ULONGLONG old=(static_cast<ULONGLONG>(info->dwFileVersionMS)<<32)|info->dwFileVersionLS;
    ULONGLONG current=(static_cast<ULONGLONG>((major<<16)|minor)<<32)|(static_cast<ULONGLONG>(patch)<<16);
    return old<=current;
}
bool InstallWin7Payload(const BYTE* data,DWORD size,std::wstring& error) {
    if(!data || !size || Win7InstallRoot().empty()) { error=L"无法读取安装文件或用户目录。"; return false; }
    if(Win7Running()) { error=L"请先从托盘退出当前 LanTrans，再进行安装。"; return false; }
    auto root=Win7InstallRoot(); int created=SHCreateDirectoryExW(nullptr,root.c_str(),nullptr);
    if(created!=ERROR_SUCCESS && created!=ERROR_FILE_EXISTS && created!=ERROR_ALREADY_EXISTS) { error=L"无法创建安装目录。"; return false; }
    std::wstring target=root+L"\\LanTrans.exe", stage=root+L"\\LanTrans.new";
    if(!AllowsInstall(target)) { error=L"检测到较新或无法验证的已安装程序，拒绝覆盖。"; return false; }
    for(const auto& shortcut:{DesktopShortcut(),MenuDirectory()+L"\\LanTrans Win7.lnk"}) if(GetFileAttributesW(shortcut.c_str())!=INVALID_FILE_ATTRIBUTES && !Shortcut(shortcut,target,false)) { error=L"已有同名快捷方式指向其他程序，请先处理该快捷方式。"; return false; }
    HANDLE file=CreateFileW(stage.c_str(),GENERIC_WRITE,0,nullptr,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr); if(file==INVALID_HANDLE_VALUE) { error=L"无法写入安装目录。"; return false; }
    DWORD written=0; bool ok=WriteFile(file,data,size,&written,nullptr) && written==size && FlushFileBuffers(file); CloseHandle(file);
    if(ok) {
        HANDLE check=CreateFileW(stage.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,0,nullptr); ok=check!=INVALID_HANDLE_VALUE;
        if(ok) { BYTE buffer[65536]; DWORD offset=0, read=0; while(offset<size && ok) { DWORD expected=min(static_cast<DWORD>(sizeof(buffer)),size-offset); ok=ReadFile(check,buffer,expected,&read,nullptr) && read==expected && memcmp(buffer,data+offset,read)==0; offset+=read; } CloseHandle(check); }
    }
    if(ok) ok=MoveFileExW(stage.c_str(),target.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)!=FALSE;
    if(!ok) { DeleteFileW(stage.c_str()); error=L"无法写入程序文件，请检查磁盘空间和权限。"; return false; }
    auto menu=MenuDirectory(); created=SHCreateDirectoryExW(nullptr,menu.c_str(),nullptr);
    if((created!=ERROR_SUCCESS && created!=ERROR_FILE_EXISTS && created!=ERROR_ALREADY_EXISTS) || !Shortcut(DesktopShortcut(),target,true) || !Shortcut(menu+L"\\LanTrans Win7.lnk",target,true)) { error=L"程序已写入，但快捷方式创建失败；请检查权限。"; return false; }
    HKEY key=nullptr;
    if(RegCreateKeyExW(HKEY_CURRENT_USER,UninstallRegistry(),0,nullptr,0,KEY_SET_VALUE,nullptr,&key,nullptr)!=ERROR_SUCCESS) { error=L"程序已写入，但无法创建卸载信息。"; return false; }
    std::wstring title=LT_WINDOW_TITLE_W, version=title.substr(title.find(L"Ver. ")+5);
    auto set=[&](const wchar_t* name,const std::wstring& value) { return RegSetValueExW(key,name,0,REG_SZ,reinterpret_cast<const BYTE*>(value.c_str()),static_cast<DWORD>((value.size()+1)*sizeof(wchar_t)))==ERROR_SUCCESS; };
    ok=set(L"DisplayName",L"LanTrans Win7") && set(L"DisplayVersion",version) && set(L"Publisher",L"LanTrans") && set(L"InstallLocation",root) && set(L"DisplayIcon",target) && set(L"UninstallString",L"\""+target+L"\" --uninstall");
    DWORD yes=1; RegSetValueExW(key,L"NoModify",0,REG_DWORD,reinterpret_cast<const BYTE*>(&yes),sizeof(yes)); RegSetValueExW(key,L"NoRepair",0,REG_DWORD,reinterpret_cast<const BYTE*>(&yes),sizeof(yes)); RegCloseKey(key);
    if(!ok) { error=L"无法保存完整的卸载信息。"; return false; }
    if(!ConfigureWin7Startup(true)) { error=L"程序已安装，但无法添加登录自启动项。"; return false; } return true;
}
static bool SameFile(const std::wstring& one,const std::wstring& two) {
    HANDLE a=CreateFileW(one.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,0,nullptr),b=CreateFileW(two.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,0,nullptr);
    if(a==INVALID_HANDLE_VALUE || b==INVALID_HANDLE_VALUE) { if(a!=INVALID_HANDLE_VALUE)CloseHandle(a); if(b!=INVALID_HANDLE_VALUE)CloseHandle(b); return false; }
    BYTE left[65536],right[65536]; DWORD n=0,m=0; bool equal=true;
    do { if(!ReadFile(a,left,sizeof(left),&n,nullptr)||!ReadFile(b,right,sizeof(right),&m,nullptr)||n!=m||memcmp(left,right,n)!=0) { equal=false; break; } } while(n);
    CloseHandle(a); CloseHandle(b); return equal;
}
int UninstallWin7(const std::wstring& self) {
    auto installed=Win7InstallRoot()+L"\\LanTrans.exe"; if(_wcsicmp(self.c_str(),installed.c_str())!=0) return 1;
    if(Win7Running()) { MessageBoxW(nullptr,L"请先从托盘退出 LanTrans，再卸载。",L"LanTrans",MB_ICONWARNING); return 1; }
    if(MessageBoxW(nullptr,L"卸载 LanTrans Win7？聊天记录、设置和接收文件会保留。",L"LanTrans",MB_OKCANCEL|MB_ICONQUESTION)!=IDOK) return 0;
    HANDLE mutex=CreateMutexW(nullptr,FALSE,L"Local\\LanTrans.Win7.InstallUpdate"); DWORD lock=mutex ? WaitForSingleObject(mutex,0) : WAIT_FAILED;
    if(lock!=WAIT_OBJECT_0 && lock!=WAIT_ABANDONED) { if(mutex)CloseHandle(mutex); MessageBoxW(nullptr,L"更新正在进行，请稍后再卸载。",L"LanTrans",MB_ICONWARNING); return 1; }
    wchar_t folder[MAX_PATH],temp[MAX_PATH]; if(!GetTempPathW(MAX_PATH,folder) || !GetTempFileNameW(folder,L"LTU",0,temp)) { ReleaseMutex(mutex); CloseHandle(mutex); return 1; }
    DeleteFileW(temp); std::wstring helper=std::wstring(temp)+L".exe"; if(!CopyFileW(self.c_str(),helper.c_str(),TRUE)) { ReleaseMutex(mutex); CloseHandle(mutex); return 1; }
    std::wstring args=L"--finish-uninstall "+std::to_wstring(GetCurrentProcessId());
    SHELLEXECUTEINFOW run={}; run.cbSize=sizeof(run); run.fMask=SEE_MASK_NOCLOSEPROCESS; run.lpFile=helper.c_str(); run.lpParameters=args.c_str(); run.nShow=SW_HIDE;
    if(!ShellExecuteExW(&run)) { DeleteFileW(helper.c_str()); ReleaseMutex(mutex); CloseHandle(mutex); return 1; } if(run.hProcess)CloseHandle(run.hProcess); ReleaseMutex(mutex); CloseHandle(mutex); return 0;
}
int FinishUninstallWin7(const std::wstring& self,DWORD parentId) {
    wchar_t temp[MAX_PATH]; if(!GetTempPathW(MAX_PATH,temp) || _wcsnicmp(self.c_str(),temp,wcslen(temp))!=0) return 1;
    auto root=Win7InstallRoot(); std::wstring installed=root+L"\\LanTrans.exe"; if(!SameFile(self,installed)) return 1;
    HANDLE parent=OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION|SYNCHRONIZE,FALSE,parentId);
    if(parent) { wchar_t path[MAX_PATH]; DWORD count=MAX_PATH; bool valid=QueryFullProcessImageNameW(parent,0,path,&count) && _wcsicmp(path,installed.c_str())==0; if(!valid || WaitForSingleObject(parent,15000)!=WAIT_OBJECT_0) { CloseHandle(parent); return 1; } CloseHandle(parent); }
    HANDLE mutex=CreateMutexW(nullptr,FALSE,L"Local\\LanTrans.Win7.InstallUpdate"); DWORD lock=mutex ? WaitForSingleObject(mutex,15000) : WAIT_FAILED;
    if(lock!=WAIT_OBJECT_0 && lock!=WAIT_ABANDONED) { if(mutex)CloseHandle(mutex); return 1; }
    if(Win7Running()) { ReleaseMutex(mutex); CloseHandle(mutex); MessageBoxW(nullptr,L"LanTrans 仍在运行，卸载已取消。",L"LanTrans",MB_ICONWARNING); return 1; }
    if(!ConfigureWin7Startup(false)) { ReleaseMutex(mutex); CloseHandle(mutex); MessageBoxW(nullptr,L"无法清理自启动项，卸载已停止。",L"LanTrans",MB_ICONWARNING); return 1; }
    if(!DeleteFileW(installed.c_str())) { ReleaseMutex(mutex); CloseHandle(mutex); MessageBoxW(nullptr,L"卸载程序文件失败，请稍后重试。",L"LanTrans",MB_ICONWARNING); return 1; }
    for(const auto& path:{DesktopShortcut(),MenuDirectory()+L"\\LanTrans Win7.lnk"}) if(Shortcut(path,installed,false)) DeleteFileW(path.c_str());
    RemoveDirectoryW(MenuDirectory().c_str());
    HKEY key=nullptr; wchar_t location[MAX_PATH]={}; DWORD type=0,size=sizeof(location);
    if(RegOpenKeyExW(HKEY_CURRENT_USER,UninstallRegistry(),0,KEY_READ,&key)==ERROR_SUCCESS) {
        bool own=RegQueryValueExW(key,L"InstallLocation",nullptr,&type,reinterpret_cast<BYTE*>(location),&size)==ERROR_SUCCESS && type==REG_SZ && _wcsicmp(location,root.c_str())==0; RegCloseKey(key);
        if(own) RegDeleteKeyW(HKEY_CURRENT_USER,UninstallRegistry());
    }
    RemoveDirectoryW(root.c_str()); ReleaseMutex(mutex); CloseHandle(mutex); return 0;
}
