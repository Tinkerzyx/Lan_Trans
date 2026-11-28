#include "UpdateService.h"
#include "Install.h"
#include "../build/ProductVersion.h"
#include <winhttp.h>
#include <shlobj.h>
#include <vector>
#include <memory>
#include <algorithm>
#include <shellapi.h>

static const wchar_t* feed=L"https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/lan_win7_latest.xml";
static std::wstring UpdateRoot();
struct HttpClose { void operator()(void* handle) const { if(handle) WinHttpCloseHandle(handle); } };
using HttpHandle=std::unique_ptr<void,HttpClose>;
static bool Download(const std::wstring& url,size_t limit,std::vector<BYTE>& output) {
    URL_COMPONENTSW parts={}; parts.dwStructSize=sizeof(parts); parts.dwHostNameLength=static_cast<DWORD>(-1); parts.dwUrlPathLength=static_cast<DWORD>(-1); parts.dwExtraInfoLength=static_cast<DWORD>(-1);
    if(!WinHttpCrackUrl(url.c_str(),static_cast<DWORD>(url.size()),0,&parts) || parts.nScheme!=INTERNET_SCHEME_HTTPS || !parts.dwHostNameLength) return false;
    std::wstring host(parts.lpszHostName,parts.dwHostNameLength),path(parts.lpszUrlPath,parts.dwUrlPathLength);
    if(parts.lpszExtraInfo && parts.dwExtraInfoLength) path.append(parts.lpszExtraInfo,parts.dwExtraInfoLength);
    HttpHandle session(WinHttpOpen(L"LanTrans-Win7-Updater/1",WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,WINHTTP_NO_PROXY_NAME,WINHTTP_NO_PROXY_BYPASS,0)); if(!session) return false;
    WinHttpSetTimeouts(session.get(),15000,15000,30000,30000); DWORD tls=WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_2; if(!WinHttpSetOption(session.get(),WINHTTP_OPTION_SECURE_PROTOCOLS,&tls,sizeof(tls))) return false;
    HttpHandle connection(WinHttpConnect(session.get(),host.c_str(),parts.nPort,0)); if(!connection) return false;
    HttpHandle request(WinHttpOpenRequest(connection.get(),L"GET",path.c_str(),nullptr,WINHTTP_NO_REFERER,WINHTTP_DEFAULT_ACCEPT_TYPES,WINHTTP_FLAG_SECURE|WINHTTP_FLAG_REFRESH)); if(!request) return false;
    DWORD redirect=WINHTTP_OPTION_REDIRECT_POLICY_NEVER; if(!WinHttpSetOption(request.get(),WINHTTP_OPTION_REDIRECT_POLICY,&redirect,sizeof(redirect))) return false;
    if(!WinHttpSendRequest(request.get(),WINHTTP_NO_ADDITIONAL_HEADERS,0,WINHTTP_NO_REQUEST_DATA,0,0,0) || !WinHttpReceiveResponse(request.get(),nullptr)) return false;
    DWORD status=0,size=sizeof(status); if(!WinHttpQueryHeaders(request.get(),WINHTTP_QUERY_STATUS_CODE|WINHTTP_QUERY_FLAG_NUMBER,WINHTTP_HEADER_NAME_BY_INDEX,&status,&size,WINHTTP_NO_HEADER_INDEX) || status!=200) return false;
    BYTE buffer[65536]; DWORD read=0; output.clear();
    do { if(!WinHttpReadData(request.get(),buffer,sizeof(buffer),&read) || output.size()+read>limit) return false; output.insert(output.end(),buffer,buffer+read); } while(read);
    return true;
}
static bool WriteNew(const std::wstring& path,const std::vector<BYTE>& bytes) {
    HANDLE file=CreateFileW(path.c_str(),GENERIC_WRITE,0,nullptr,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,nullptr); if(file==INVALID_HANDLE_VALUE) return false;
    DWORD wrote=0; bool ok=WriteFile(file,bytes.data(),static_cast<DWORD>(bytes.size()),&wrote,nullptr) && wrote==bytes.size() && FlushFileBuffers(file); CloseHandle(file); if(!ok) DeleteFileW(path.c_str()); return ok;
}
static std::vector<BYTE> PublicKey() {
    HRSRC r=FindResourceW(nullptr,MAKEINTRESOURCEW(102),RT_RCDATA); HGLOBAL h=r ? LoadResource(nullptr,r) : nullptr; DWORD n=r ? SizeofResource(nullptr,r) : 0;
    const BYTE* data=h ? static_cast<const BYTE*>(LockResource(h)) : nullptr; return data && n ? std::vector<BYTE>(data,data+n) : std::vector<BYTE>();
}
Win7UpdateResult CheckWin7Update(const std::wstring& currentVersion) {
    Win7UpdateResult result; std::vector<BYTE> manifest;
    std::wstring url=std::wstring(feed)+L"?check="+std::to_wstring(GetTickCount64());
    if(!Download(url,32768,manifest)) { result.error=L"更新检查失败，请检查网络。"; return result; }
    if(!ParseWin7Release(std::string(manifest.begin(),manifest.end()),PublicKey(),result.release,result.error)) return result;
    if(Win7VersionNumber(result.release.version)<=Win7VersionNumber(currentVersion)) { result.release=Win7Release(); return result; }
    std::wstring base=UpdateRoot(); if(base.empty()) { result.error=L"无法创建更新目录。"; return result; }
    int created=SHCreateDirectoryExW(nullptr,base.c_str(),nullptr);
    if(created!=ERROR_SUCCESS && created!=ERROR_ALREADY_EXISTS && created!=ERROR_FILE_EXISTS) { result.error=L"无法创建更新目录。"; return result; }
    GUID id; wchar_t name[40]; if(FAILED(CoCreateGuid(&id)) || !StringFromGUID2(id,name,40) || !CreateDirectoryW((base+L"\\"+name).c_str(),nullptr)) { result.error=L"无法创建更新目录。"; return result; }
    result.directory=base+L"\\"+name; std::vector<BYTE> payload;
    if(!Download(result.release.url,static_cast<size_t>(result.release.length),payload) || payload.size()!=result.release.length || !WriteNew(result.directory+L"\\payload.exe",payload) || !VerifyWin7Payload(result.directory+L"\\payload.exe",result.release,result.error) || !WriteNew(result.directory+L"\\release.xml",manifest)) {
        DeleteFileW((result.directory+L"\\payload.exe").c_str()); DeleteFileW((result.directory+L"\\release.xml").c_str()); RemoveDirectoryW(result.directory.c_str()); result.directory.clear(); if(result.error.empty()) result.error=L"更新下载或校验失败。";
    }
    return result;
}
static std::wstring UpdateRoot() {
#ifdef LANTRANS_WIN7_TESTING
    wchar_t overridePath[MAX_PATH]={}; DWORD length=GetEnvironmentVariableW(L"LANTRANS_WIN7_TEST_UPDATE_ROOT",overridePath,MAX_PATH);
    if(length>0 && length<MAX_PATH) return overridePath;
#endif
    wchar_t local[MAX_PATH]={}; if(FAILED(SHGetFolderPathW(nullptr,CSIDL_LOCAL_APPDATA,nullptr,SHGFP_TYPE_CURRENT,local))) return L"";
    return std::wstring(local)+L"\\LanTrans\\win7\\updates";
}
static bool ValidJob(const std::wstring& job) {
    wchar_t full[MAX_PATH]={}, root[MAX_PATH]={}; auto base=UpdateRoot(); if(base.empty() || !GetFullPathNameW(base.c_str(),MAX_PATH,root,nullptr) || !GetFullPathNameW(job.c_str(),MAX_PATH,full,nullptr)) return false;
    std::wstring prefix=std::wstring(root)+L"\\", path=full; if(path.size()<=prefix.size() || _wcsnicmp(path.c_str(),prefix.c_str(),prefix.size())!=0) return false;
    std::wstring name=path.substr(prefix.size()); GUID guid; if(name.find_first_of(L"\\/")!=std::wstring::npos || CLSIDFromString(name.c_str(),&guid)!=S_OK) return false;
    DWORD attr=GetFileAttributesW(path.c_str()); return attr!=INVALID_FILE_ATTRIBUTES && (attr&FILE_ATTRIBUTE_DIRECTORY) && !(attr&FILE_ATTRIBUTE_REPARSE_POINT);
}
static bool ReadLimited(const std::wstring& path,size_t limit,std::vector<BYTE>& bytes) {
    HANDLE f=CreateFileW(path.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,0,nullptr); if(f==INVALID_HANDLE_VALUE) return false;
    LARGE_INTEGER size={}; bool ok=GetFileSizeEx(f,&size) && size.QuadPart>=0 && static_cast<ULONGLONG>(size.QuadPart)<=limit;
    if(ok) { bytes.resize(static_cast<size_t>(size.QuadPart)); DWORD got=0; ok=ReadFile(f,bytes.data(),static_cast<DWORD>(bytes.size()),&got,nullptr) && got==bytes.size(); } CloseHandle(f); return ok;
}
static bool ReadJob(std::wstring& job) {
    std::vector<BYTE> bytes; if(!ReadLimited(Win7InstallRoot()+L"\\pending-update",MAX_PATH*sizeof(wchar_t),bytes) || bytes.empty() || bytes.size()%sizeof(wchar_t)) return false;
    job.assign(reinterpret_cast<const wchar_t*>(bytes.data()),bytes.size()/sizeof(wchar_t)); return ValidJob(job);
}
static bool WriteJob(const std::wstring& job) {
    auto path=Win7InstallRoot()+L"\\pending-update", temp=path+L".tmp"; DeleteFileW(temp.c_str());
    auto* begin=reinterpret_cast<const BYTE*>(job.data()); std::vector<BYTE> bytes(begin,begin+job.size()*sizeof(wchar_t));
    if(!WriteNew(temp,bytes)) return false;
    if(!MoveFileExW(temp.c_str(),path.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)) { DeleteFileW(temp.c_str()); return false; } return true;
}
static std::wstring SelfPath() { wchar_t path[MAX_PATH]={}; DWORD len=GetModuleFileNameW(nullptr,path,MAX_PATH); return len && len<MAX_PATH ? std::wstring(path,len) : L""; }
static bool EqualFiles(const std::wstring& a,const std::wstring& b) {
    std::vector<BYTE> left,right; return ReadLimited(a,50*1024*1024,left) && ReadLimited(b,50*1024*1024,right) && left==right;
}
static bool ValidParent(DWORD id, const std::wstring& installed, HANDLE& process) {
    process=OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION|SYNCHRONIZE,FALSE,id); if(!process) return false;
    wchar_t path[MAX_PATH]={}; DWORD count=MAX_PATH;
    if(!QueryFullProcessImageNameW(process,0,path,&count) || _wcsicmp(path,installed.c_str())!=0) { CloseHandle(process); process=nullptr; return false; } return true;
}
static bool StartProcess(const std::wstring& exe,const std::wstring& arguments,PROCESS_INFORMATION& process) {
    std::wstring cmd=L"\""+exe+L"\" "+arguments; std::vector<wchar_t> line(cmd.begin(),cmd.end()); line.push_back(0);
    STARTUPINFOW startup={}; startup.cb=sizeof(startup); return CreateProcessW(exe.c_str(),line.data(),nullptr,nullptr,FALSE,0,nullptr,Win7InstallRoot().c_str(),&startup,&process)!=FALSE;
}
static void LaunchInstalled() { PROCESS_INFORMATION p={}; if(StartProcess(Win7InstallRoot()+L"\\LanTrans.exe",L"",p)) { CloseHandle(p.hThread); CloseHandle(p.hProcess); } }
bool StartWin7Update(const Win7UpdateResult& update,std::wstring& error) {
    if(!ValidJob(update.directory) || update.release.version.empty()) { error=L"更新任务无效。"; return false; }
    auto exe=Win7InstallRoot()+L"\\LanTrans.exe", helper=update.directory+L"\\updater.exe";
    if(_wcsicmp(SelfPath().c_str(),exe.c_str())!=0 || !CopyFileW(exe.c_str(),helper.c_str(),TRUE)) { error=L"无法准备更新程序。"; return false; }
    PROCESS_INFORMATION process={}; std::wstring args=L"--apply-update \""+update.directory+L"\" "+std::to_wstring(GetCurrentProcessId());
    if(!StartProcess(helper,args,process)) { error=L"无法启动更新程序。"; return false; } CloseHandle(process.hThread);
    bool ready=false; auto deadline=GetTickCount64()+10000;
    while(GetTickCount64()<deadline && WaitForSingleObject(process.hProcess,100)==WAIT_TIMEOUT) if(GetFileAttributesW((update.directory+L"\\ready").c_str())!=INVALID_FILE_ATTRIBUTES) { ready=true; break; }
    CloseHandle(process.hProcess); if(!ready) error=L"更新程序未就绪。"; return ready;
}
static bool ReadRelease(const std::wstring& job,Win7Release& release) {
    std::vector<BYTE> bytes; std::wstring error; return ReadLimited(job+L"\\release.xml",32768,bytes) && ParseWin7Release(std::string(bytes.begin(),bytes.end()),PublicKey(),release,error);
}
static bool Rollback(const std::wstring& installed,const std::wstring& backup) {
    if(GetFileAttributesW(backup.c_str())==INVALID_FILE_ATTRIBUTES) return false;
    bool ok=GetFileAttributesW(installed.c_str())==INVALID_FILE_ATTRIBUTES ? MoveFileExW(backup.c_str(),installed.c_str(),MOVEFILE_WRITE_THROUGH)!=FALSE : ReplaceFileW(installed.c_str(),backup.c_str(),nullptr,REPLACEFILE_WRITE_THROUGH,nullptr,nullptr)!=FALSE;
    if(ok) DeleteFileW((Win7InstallRoot()+L"\\pending-update").c_str()); return ok;
}
int ApplyWin7Update(const std::wstring& job,DWORD parentId,bool recover) {
    if(!ValidJob(job) || _wcsicmp(SelfPath().c_str(),(job+L"\\updater.exe").c_str())!=0) return 1;
    HANDLE mutex=CreateMutexW(nullptr,FALSE,L"Local\\LanTrans.Win7.InstallUpdate"); if(!mutex) return 1;
    DWORD lock=WaitForSingleObject(mutex,60000); if(lock!=WAIT_OBJECT_0 && lock!=WAIT_ABANDONED) { CloseHandle(mutex); return 1; }
    int result=1; HANDLE parent=nullptr; auto installed=Win7InstallRoot()+L"\\LanTrans.exe", backup=job+L"\\previous.exe";
    do {
        if(!ValidParent(parentId,installed,parent)) break;
        Win7Release release; if(!ReadRelease(job,release)) break;
        if(recover) {
            std::wstring recorded; if(!ReadJob(recorded) || _wcsicmp(recorded.c_str(),job.c_str())!=0 || !EqualFiles(SelfPath(),backup)) break;
            if(!WriteNew(job+L"\\recover-ready",std::vector<BYTE>{'1'})) break;
        } else {
            std::wstring error, title=LT_WINDOW_TITLE_W, current=title.substr(title.find(L"Ver. ")+5);
            if(Win7VersionNumber(release.version)<=Win7VersionNumber(current) || !VerifyWin7Payload(job+L"\\payload.exe",release,error) || !EqualFiles(SelfPath(),installed)) break;
            if(!WriteNew(job+L"\\ready",std::vector<BYTE>{'1'})) break;
        }
        bool exited=false; auto deadline=GetTickCount64()+60000;
        while(GetTickCount64()<deadline) {
            if(GetFileAttributesW((job+L"\\cancelled").c_str())!=INVALID_FILE_ATTRIBUTES) break;
            if(WaitForSingleObject(parent,100)==WAIT_OBJECT_0) { exited=true; break; }
        }
        if(!exited || GetFileAttributesW((job+L"\\cancelled").c_str())!=INVALID_FILE_ATTRIBUTES) break;
        if(recover) { if(Rollback(installed,backup)) { LaunchInstalled(); result=0; } break; }
        if(!WriteJob(job)) break;
        if(!ReplaceFileW(installed.c_str(),(job+L"\\payload.exe").c_str(),backup.c_str(),REPLACEFILE_WRITE_THROUGH,nullptr,nullptr)) {
            if(GetFileAttributesW(backup.c_str())!=INVALID_FILE_ATTRIBUTES) Rollback(installed,backup); else DeleteFileW((Win7InstallRoot()+L"\\pending-update").c_str()); LaunchInstalled(); break;
        }
        PROCESS_INFORMATION child={}; std::wstring args=L"--update-health \""+job+L"\"";
        bool started=StartProcess(installed,args,child), healthy=false;
        if(started) {
            CloseHandle(child.hThread); auto until=GetTickCount64()+45000;
            std::wstring expected=release.version+L":"+std::to_wstring(child.dwProcessId);
            while(GetTickCount64()<until && WaitForSingleObject(child.hProcess,100)==WAIT_TIMEOUT) {
                std::vector<BYTE> bytes; if(ReadLimited(job+L"\\healthy",1024,bytes) && bytes.size()%sizeof(wchar_t)==0 && std::wstring(reinterpret_cast<const wchar_t*>(bytes.data()),bytes.size()/sizeof(wchar_t))==expected) { healthy=true; break; }
            }
            if(!healthy && WaitForSingleObject(child.hProcess,0)==WAIT_TIMEOUT) { TerminateProcess(child.hProcess,1); WaitForSingleObject(child.hProcess,10000); }
            CloseHandle(child.hProcess);
        }
        if(healthy) { DeleteFileW((Win7InstallRoot()+L"\\pending-update").c_str()); result=0; }
        else if(Rollback(installed,backup)) LaunchInstalled();
    } while(false);
    if(parent) CloseHandle(parent); ReleaseMutex(mutex); CloseHandle(mutex); return result;
}
int RecoverInterruptedWin7Update() {
    std::wstring job; auto marker=Win7InstallRoot()+L"\\pending-update";
    if(GetFileAttributesW(marker.c_str())==INVALID_FILE_ATTRIBUTES) return 0;
    if(!ReadJob(job)) return -1;
    if(GetFileAttributesW((job+L"\\previous.exe").c_str())==INVALID_FILE_ATTRIBUTES) { DeleteFileW(marker.c_str()); return 0; }
    DeleteFileW((job+L"\\recover-ready").c_str());
    PROCESS_INFORMATION process={}; std::wstring args=L"--recover-update \""+job+L"\" "+std::to_wstring(GetCurrentProcessId());
    if(!StartProcess(job+L"\\updater.exe",args,process)) return -1;
    CloseHandle(process.hThread); bool ready=false; auto deadline=GetTickCount64()+10000;
    while(GetTickCount64()<deadline && WaitForSingleObject(process.hProcess,100)==WAIT_TIMEOUT) if(GetFileAttributesW((job+L"\\recover-ready").c_str())!=INVALID_FILE_ATTRIBUTES) { ready=true; break; }
    CloseHandle(process.hProcess); return ready ? 1 : -1;
}
bool MarkWin7UpdateHealthy(const std::wstring& job) {
    std::wstring recorded; if(!ValidJob(job) || !ReadJob(recorded) || _wcsicmp(job.c_str(),recorded.c_str())!=0) return false;
    std::wstring title=LT_WINDOW_TITLE_W, value=title.substr(title.find(L"Ver. ")+5)+L":"+std::to_wstring(GetCurrentProcessId());
    auto* begin=reinterpret_cast<const BYTE*>(value.data()); std::vector<BYTE> bytes(begin,begin+value.size()*sizeof(wchar_t));
    auto temp=job+L"\\healthy.tmp", target=job+L"\\healthy"; if(!WriteNew(temp,bytes)) return false;
    if(!MoveFileExW(temp.c_str(),target.c_str(),MOVEFILE_WRITE_THROUGH)) { DeleteFileW(temp.c_str()); return false; } return true;
}
