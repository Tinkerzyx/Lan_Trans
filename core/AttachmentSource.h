#pragma once
#include <windows.h>
#include <string>
#include <vector>
#include <stdexcept>
#include <limits>

// Source links are materialized as ordinary files/directories on the wire.
// Only an identity already on THIS ancestor branch is a cycle.
namespace lt_source {
inline std::string Utf8(const std::wstring &s) {
    int n=WideCharToMultiByte(CP_UTF8,0,s.data(),(int)s.size(),nullptr,0,nullptr,nullptr);
    std::string out(n,'\0'); if(n) WideCharToMultiByte(CP_UTF8,0,s.data(),(int)s.size(),&out[0],n,nullptr,nullptr); return out;
}
inline std::runtime_error Error(const char *reason,const std::wstring &path,DWORD code=0) {
    return std::runtime_error(std::string(reason)+"："+Utf8(path)+(code?"（系统错误 "+std::to_string(code)+"）":""));
}
struct Handle {
    HANDLE value;
    explicit Handle(HANDLE h):value(h){}
    ~Handle(){if(value!=INVALID_HANDLE_VALUE) CloseHandle(value);}
    Handle(const Handle&)=delete; Handle& operator=(const Handle&)=delete;
};
inline BY_HANDLE_FILE_INFORMATION Info(const std::wstring &path) {
    Handle h(CreateFileW(path.c_str(),FILE_READ_ATTRIBUTES,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS,nullptr));
    if(h.value==INVALID_HANDLE_VALUE) throw Error("无法访问附件",path,GetLastError());
    BY_HANDLE_FILE_INFORMATION info={}; if(!GetFileInformationByHandle(h.value,&info)) throw Error("无法读取附件信息",path,GetLastError()); return info;
}
struct Branch {
    std::vector<BY_HANDLE_FILE_INFORMATION> ancestors;
    std::vector<HANDLE> handles;
    ~Branch(){while(!handles.empty()) Pop();}
    void Push(const std::wstring &path) {
        // Keep resolved ancestors open without delete/write sharing during enumeration.
        Handle h(CreateFileW(path.c_str(),FILE_READ_ATTRIBUTES,FILE_SHARE_READ,nullptr,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS,nullptr));
        if(h.value==INVALID_HANDLE_VALUE) throw Error("无法读取附件目录",path,GetLastError());
        BY_HANDLE_FILE_INFORMATION info={};
        if(!GetFileInformationByHandle(h.value,&info)) throw Error("无法识别附件目录",path,GetLastError());
        if(!(info.dwFileAttributes&FILE_ATTRIBUTE_DIRECTORY)) throw Error("附件目录已变化",path);
        for(const auto &a:ancestors) if(a.dwVolumeSerialNumber==info.dwVolumeSerialNumber && a.nFileIndexHigh==info.nFileIndexHigh && a.nFileIndexLow==info.nFileIndexLow) throw Error("检测到目录循环",path);
        ancestors.push_back(info); handles.push_back(h.value); h.value=INVALID_HANDLE_VALUE;
    }
    void Pop(){CloseHandle(handles.back());handles.pop_back();ancestors.pop_back();}
};
inline long long Count(const std::wstring &path,Branch &branch) {
    auto info=Info(path);
    if(!(info.dwFileAttributes&FILE_ATTRIBUTE_DIRECTORY)) return (static_cast<long long>(info.nFileSizeHigh)<<32)|info.nFileSizeLow;
    branch.Push(path);
    WIN32_FIND_DATAW entry={}; HANDLE search=FindFirstFileW((path+L"\\*").c_str(),&entry);
    if(search==INVALID_HANDLE_VALUE){DWORD e=GetLastError();branch.Pop();if(e==ERROR_FILE_NOT_FOUND)return 0;throw Error("无法枚举附件目录",path,e);}
    long long total=0;
    try {
        do { if(wcscmp(entry.cFileName,L".") && wcscmp(entry.cFileName,L"..")) {
            auto size=Count(path+L"\\"+entry.cFileName,branch);
            if(size> (std::numeric_limits<long long>::max)()-total) throw Error("附件总大小超出可表示范围",path);
            total+=size;
        }} while(FindNextFileW(search,&entry));
        DWORD e=GetLastError();if(e!=ERROR_NO_MORE_FILES)throw Error("附件目录枚举未完成",path,e);
    } catch(...){FindClose(search);branch.Pop();throw;}
    FindClose(search);branch.Pop();return total;
}
inline long long Count(const std::wstring &path){Branch branch;return Count(path,branch);}
template<class FindData> inline void Resolve(const std::wstring &path,FindData &data) {
    if(!(data.dwFileAttributes&FILE_ATTRIBUTE_REPARSE_POINT)) return;
    auto info=Info(path);
    data.dwFileAttributes=info.dwFileAttributes & ~FILE_ATTRIBUTE_REPARSE_POINT;
    data.nFileSizeHigh=info.nFileSizeHigh;data.nFileSizeLow=info.nFileSizeLow;
    if(info.dwFileAttributes&FILE_ATTRIBUTE_DIRECTORY) data.nFileSizeHigh=data.nFileSizeLow=0;
    data.ftCreationTime=info.ftCreationTime;data.ftLastWriteTime=info.ftLastWriteTime;data.ftLastAccessTime=info.ftLastAccessTime;
}
}
