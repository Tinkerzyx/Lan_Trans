#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <windowsx.h>
#include <commctrl.h>
#include <commdlg.h>
#include <shellapi.h>
#include <shlobj.h>
#include <richedit.h>
#include <gdiplus.h>
#include <imm.h>
#include <wininet.h>
#include <algorithm>
#include <cwctype>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <vector>
#include <thread>
#include "EngineBridge.h"
#include "Snapshot.h"
#include "Install.h"
#include "UpdateService.h"
#include "../build/ProductVersion.h"
#include "Theme.h"

#pragma comment(lib, "comctl32.lib")
#pragma comment(lib, "comdlg32.lib")
#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "shlwapi.lib")
#pragma comment(lib, "gdiplus.lib")
#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "imm32.lib")
#pragma comment(lib, "wininet.lib")

namespace {
enum { ID_PEERS=100, ID_MESSAGES, ID_INPUT, ID_SEND, ID_FILE, ID_FOLDER, ID_REMOVE, ID_ATTACH, ID_RECEIVE, ID_REFRESH, ID_VIEW, ID_SETTINGS, ID_EXIT };
const UINT WM_TRAY = WM_APP + 7;
const UINT WM_UPDATE_READY = WM_APP + 8;
HWND mainWindow, peersBox, messagesBox, inputBox, attachmentBox, heading, statusText, portText, peerTitle, peerSubtitle, headerStatus, composerHint, attachmentTitle, settingsWindow;
int listenPort=2425;
HFONT font, linkFont, smallFont, titleFont; HICON appIcon; WNDPROC originalInput, originalMessages;
EngineBridge engine; EngineSnapshot snapshot;
std::map<std::wstring, MessageInfo> history;
std::map<std::wstring, std::wstring> pendingImages;
std::vector<std::wstring> peerIds, messageIds, attachments;
std::wstring selectedPeer, notifiedPeer, dataRoot;
std::wstring renderedMessages;
bool exiting = false, firstSnapshot = true, closeToTray = true, historyWritable = true;
bool notifications=true, transferNotifications=true, previewNotifications=false, playSound=false, askDirectory=true;
int notificationMode=0;
std::wstring displayName, receiveDirectory;
ULONG_PTR gdiplusToken = 0;
bool checkingUpdate=false, applyingUpdate=false;
ULONGLONG nextUpdateCheck=0;
std::unique_ptr<Win7UpdateResult> pendingUpdate;

void CenterOwned(HWND window) {
    RECT owner,child; GetWindowRect(mainWindow,&owner); GetWindowRect(window,&child);
    MONITORINFO monitor={sizeof(monitor)}; GetMonitorInfoW(MonitorFromWindow(mainWindow,MONITOR_DEFAULTTONEAREST),&monitor);
    int width=child.right-child.left,height=child.bottom-child.top;
    int x=max(monitor.rcWork.left,min(monitor.rcWork.right-width,owner.left+(owner.right-owner.left-width)/2));
    int y=max(monitor.rcWork.top,min(monitor.rcWork.bottom-height,owner.top+(owner.bottom-owner.top-height)/2));
    SetWindowPos(window,nullptr,x,y,0,0,SWP_NOSIZE|SWP_NOZORDER|SWP_NOACTIVATE);
}

void Error(const std::wstring& value) { MessageBoxW(mainWindow, value.c_str(), L"LanTrans", MB_OK | MB_ICONWARNING); }
std::wstring WindowText(HWND control) {
    int length = GetWindowTextLengthW(control); std::vector<wchar_t> data(length + 1);
    GetWindowTextW(control, data.data(), static_cast<int>(data.size())); return data.data();
}
bool Good(const std::string& reply, std::wstring* packet = nullptr) {
    std::wstring error; if (ParseResult(reply, error, packet)) return true; Error(error); return false;
}
std::wstring Parent(const std::wstring& path) { auto slash = path.find_last_of(L"\\/"); return slash == std::wstring::npos ? L"" : path.substr(0,slash); }
std::wstring FileName(const std::wstring& path) { auto slash = path.find_last_of(L"\\/"); return slash == std::wstring::npos ? path : path.substr(slash + 1); }
bool EnsureDirectory(const std::wstring& path);
std::wstring Extension(const std::wstring& name) {
    auto dot=name.find_last_of(L'.'); std::wstring result=dot==std::wstring::npos ? L"" : name.substr(dot);
    std::transform(result.begin(),result.end(),result.begin(),towlower); return result;
}
bool ImageExtension(const std::wstring& name) { auto e=Extension(name); return e==L".png" || e==L".jpg" || e==L".jpeg" || e==L".gif" || e==L".bmp"; }
bool IsDeviceId(const std::wstring& value) {
    return value.size()==71 && value.compare(0,7,L"device-")==0 && std::all_of(value.begin()+7,value.end(),[](wchar_t c){ return (c>=L'0' && c<=L'9') || (c>=L'a' && c<=L'f'); });
}
long long FileSize(const std::wstring& path) {
    WIN32_FILE_ATTRIBUTE_DATA data; if (!GetFileAttributesExW(path.c_str(),GetFileExInfoStandard,&data) || (data.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))) return -1;
    return (static_cast<long long>(data.nFileSizeHigh)<<32) | data.nFileSizeLow;
}
long long DirectorySize(const std::wstring& path, int depth=0) {
    if (depth>4) return 256LL*1024*1024; WIN32_FIND_DATAW data;
    HANDLE search=FindFirstFileW((path+L"\\*").c_str(),&data); if (search==INVALID_HANDLE_VALUE) return 0;
    long long total=0; do {
        if (wcscmp(data.cFileName,L".")==0 || wcscmp(data.cFileName,L"..")==0 || (data.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) continue;
        std::wstring child=path+L"\\"+data.cFileName;
        total += data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY ? DirectorySize(child,depth+1) : ((static_cast<long long>(data.nFileSizeHigh)<<32)|data.nFileSizeLow);
        if (total>=256LL*1024*1024) break;
    } while (FindNextFileW(search,&data)); FindClose(search); return total;
}
bool ValidImage(const std::wstring& path) {
    long long size=FileSize(path); if (size<=0 || size>50LL*1024*1024 || !ImageExtension(path)) return false;
    Gdiplus::Bitmap image(path.c_str(),FALSE); if (image.GetLastStatus()!=Gdiplus::Ok || !image.GetWidth() || !image.GetHeight() || static_cast<unsigned long long>(image.GetWidth())*image.GetHeight()>40000000ULL) return false;
    GUID format; if (image.GetRawFormat(&format)!=Gdiplus::Ok) return false;
    std::wstring ext=Extension(path);
    return (ext==L".png" && IsEqualGUID(format,Gdiplus::ImageFormatPNG)) || ((ext==L".jpg"||ext==L".jpeg") && IsEqualGUID(format,Gdiplus::ImageFormatJPEG)) || (ext==L".gif" && IsEqualGUID(format,Gdiplus::ImageFormatGIF)) || (ext==L".bmp" && IsEqualGUID(format,Gdiplus::ImageFormatBMP));
}
std::wstring NewImageDirectory(long long bytes) {
    std::wstring root=dataRoot+L"\\images";
    if (bytes<=0 || bytes>50LL*1024*1024 || DirectorySize(root)+bytes>256LL*1024*1024 || !EnsureDirectory(root)) return L"";
    GUID id; if (FAILED(CoCreateGuid(&id))) return L""; wchar_t text[40]; if (!StringFromGUID2(id,text,40)) return L"";
    std::wstring directory=root+L"\\"+text; return CreateDirectoryW(directory.c_str(),nullptr) ? directory : L"";
}
std::wstring ImportImage(const std::wstring& source) {
    if (!ValidImage(source)) return L""; auto folder=NewImageDirectory(FileSize(source)); if (folder.empty()) return L"";
    auto target=folder+L"\\"+FileName(source); if (!CopyFileW(source.c_str(),target.c_str(),TRUE) || !ValidImage(target)) { DeleteFileW(target.c_str()); RemoveDirectoryW(folder.c_str()); return L""; }
    return target;
}
bool PasteImage() {
    if(!IsClipboardFormatAvailable(CF_BITMAP) || !OpenClipboard(mainWindow)) return false;
    bool saved=false; HBITMAP bitmap=static_cast<HBITMAP>(GetClipboardData(CF_BITMAP));
    if(bitmap) {
        Gdiplus::Bitmap image(bitmap,nullptr); UINT width=image.GetWidth(),height=image.GetHeight();
        if(image.GetLastStatus()==Gdiplus::Ok && width && height && static_cast<unsigned long long>(width)*height<=40000000ULL) {
            UINT count=0,bytes=0; Gdiplus::GetImageEncodersSize(&count,&bytes); std::vector<BYTE> buffer(bytes);
            if(count && Gdiplus::GetImageEncoders(count,bytes,reinterpret_cast<Gdiplus::ImageCodecInfo*>(buffer.data()))==Gdiplus::Ok) {
                auto* encoders=reinterpret_cast<Gdiplus::ImageCodecInfo*>(buffer.data());
                for(UINT i=0;i<count;i++) if(wcscmp(encoders[i].MimeType,L"image/png")==0) {
                    auto directory=NewImageDirectory(1); if(directory.empty()) break;
                    auto path=directory+L"\\clipboard.png";
                    if(image.Save(path.c_str(),&encoders[i].Clsid,nullptr)==Gdiplus::Ok && ValidImage(path) && DirectorySize(dataRoot+L"\\images")<=256LL*1024*1024) { attachments.push_back(path); saved=true; }
                    else { DeleteFileW(path.c_str()); RemoveDirectoryW(directory.c_str()); }
                    break;
                }
            }
        }
    }
    CloseClipboard(); return saved;
}
bool EnsureDirectory(const std::wstring& path) { int result = SHCreateDirectoryExW(nullptr,path.c_str(),nullptr); return result == ERROR_SUCCESS || result == ERROR_ALREADY_EXISTS || result == ERROR_FILE_EXISTS; }
std::wstring LocalRoot() {
    wchar_t buffer[MAX_PATH]; if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, SHGFP_TYPE_CURRENT, buffer))) return L"";
    return std::wstring(buffer) + L"\\LanTrans\\win7";
}
std::wstring DefaultDirectory() {
    wchar_t path[MAX_PATH]; if (FAILED(SHGetFolderPathW(nullptr,CSIDL_PERSONAL,nullptr,SHGFP_TYPE_CURRENT,path))) return dataRoot+L"\\downloads";
    return std::wstring(path)+L"\\LanTrans Downloads";
}
void LoadPreferences() {
    wchar_t user[256]={}; DWORD count=256; GetUserNameW(user,&count); displayName=user; receiveDirectory=DefaultDirectory();
    std::wstring file=dataRoot+L"\\settings.ini"; wchar_t value[32768];
    GetPrivateProfileStringW(L"LanTrans",L"name",displayName.c_str(),value,32768,file.c_str()); displayName=value;
    GetPrivateProfileStringW(L"LanTrans",L"receiveDirectory",receiveDirectory.c_str(),value,32768,file.c_str()); receiveDirectory=value;
    closeToTray=GetPrivateProfileIntW(L"LanTrans",L"closeToTray",1,file.c_str())!=0;
    notifications=GetPrivateProfileIntW(L"LanTrans",L"notifications",1,file.c_str())!=0;
    transferNotifications=GetPrivateProfileIntW(L"LanTrans",L"transferNotifications",1,file.c_str())!=0;
    previewNotifications=GetPrivateProfileIntW(L"LanTrans",L"preview",0,file.c_str())!=0;
    playSound=GetPrivateProfileIntW(L"LanTrans",L"sound",0,file.c_str())!=0;
    askDirectory=GetPrivateProfileIntW(L"LanTrans",L"askDirectory",1,file.c_str())!=0;
    notificationMode=GetPrivateProfileIntW(L"LanTrans",L"notificationMode",0,file.c_str()); if(notificationMode<0 || notificationMode>2) notificationMode=0;
}
bool SavePreferences() {
    if(!EnsureDirectory(dataRoot)) return false;
    std::wstring file=dataRoot+L"\\settings.ini", temp=file+L".tmp"; DeleteFileW(temp.c_str());
    HANDLE stream=CreateFileW(temp.c_str(),GENERIC_WRITE,0,nullptr,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,nullptr); if(stream==INVALID_HANDLE_VALUE) return false;
    WORD bom=0xfeff; DWORD written=0; bool ok=WriteFile(stream,&bom,sizeof(bom),&written,nullptr) && written==sizeof(bom); CloseHandle(stream);
    auto write=[&](const wchar_t* key,const std::wstring& value){ return WritePrivateProfileStringW(L"LanTrans",key,value.c_str(),temp.c_str())!=FALSE; };
    if(ok) ok=write(L"name",displayName) && write(L"receiveDirectory",receiveDirectory) && write(L"closeToTray",closeToTray?L"1":L"0") && write(L"notifications",notifications?L"1":L"0") && write(L"transferNotifications",transferNotifications?L"1":L"0") && write(L"preview",previewNotifications?L"1":L"0") && write(L"sound",playSound?L"1":L"0") && write(L"askDirectory",askDirectory?L"1":L"0") && write(L"notificationMode",std::to_wstring(notificationMode));
    WritePrivateProfileStringW(nullptr,nullptr,nullptr,temp.c_str());
    if(ok) ok=MoveFileExW(temp.c_str(),file.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)!=FALSE;
    if(!ok) DeleteFileW(temp.c_str()); return ok;
}
bool ReadFileBytes(const std::wstring& path, std::vector<BYTE>& bytes) {
    HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;
    LARGE_INTEGER size; bool ok = GetFileSizeEx(file,&size) && size.QuadPart >= 0 && size.QuadPart <= 32*1024*1024;
    if (ok) { bytes.resize(static_cast<size_t>(size.QuadPart)); DWORD read = 0; ok = ReadFile(file, bytes.data(), static_cast<DWORD>(bytes.size()), &read, nullptr) && read == bytes.size(); }
    CloseHandle(file); return ok;
}
bool ExtractEngine(std::wstring& path) {
    HRSRC resource = FindResourceW(nullptr, MAKEINTRESOURCEW(101), RT_RCDATA); HGLOBAL loaded = resource ? LoadResource(nullptr, resource) : nullptr;
    DWORD size = resource ? SizeofResource(nullptr, resource) : 0; const BYTE* bytes = loaded ? static_cast<const BYTE*>(LockResource(loaded)) : nullptr;
    if (!bytes || !size || !EnsureDirectory(dataRoot + L"\\runtime")) return false;
    path = dataRoot + L"\\runtime\\LanTrans.Engine.dll";
    std::vector<BYTE> existing; if (ReadFileBytes(path, existing) && existing.size() == size && std::equal(existing.begin(),existing.end(),bytes)) return true;
    std::wstring temporary = path + L".tmp"; DeleteFileW(temporary.c_str());
    HANDLE file = CreateFileW(temporary.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;
    DWORD written = 0; bool ok = WriteFile(file, bytes, size, &written, nullptr) && written == size; CloseHandle(file);
    if (ok) ok = MoveFileExW(temporary.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH) != FALSE;
    if (!ok) DeleteFileW(temporary.c_str()); return ok;
}
std::wstring Escape(const std::wstring& value) {
    std::wstring out; for (wchar_t c : value) switch(c) { case L'&': out += L"&amp;"; break; case L'<': out += L"&lt;"; break; case L'>': out += L"&gt;"; break; case L'\"': out += L"&quot;"; break; case L'\'': out += L"&apos;"; break; default: if (c >= 32 || c == L'\n' || c == L'\r' || c == L'\t') out += c; } return out;
}
std::vector<std::wstring> WebLinks(const std::wstring& text) {
    std::vector<std::wstring> links; std::wstring lower=text; std::transform(lower.begin(),lower.end(),lower.begin(),towlower); size_t offset=0;
    while(offset<text.size() && links.size()<8) {
        auto a=lower.find(L"http://",offset),b=lower.find(L"https://",offset); size_t start=a==std::wstring::npos?b:b==std::wstring::npos?a:min(a,b); if(start==std::wstring::npos) break;
        size_t end=start; while(end<text.size() && !iswspace(text[end]) && wcschr(L"<>\"'，。！？；、",text[end])==nullptr) ++end;
        size_t next=end; while(end>start && wcschr(L".,;!?)]}）：",text[end-1])) --end; std::wstring url=text.substr(start,end-start);
        URL_COMPONENTSW parts={}; parts.dwStructSize=sizeof(parts); parts.dwHostNameLength=static_cast<DWORD>(-1);
        if(InternetCrackUrlW(url.c_str(),static_cast<DWORD>(url.size()),0,&parts) && (parts.nScheme==INTERNET_SCHEME_HTTP || parts.nScheme==INTERNET_SCHEME_HTTPS) && parts.dwHostNameLength) links.push_back(url);
        offset=next>start?next:start+1;
    }
    return links;
}
std::string Utf8(const std::wstring& value) {
    if (value.empty()) return {}; int n = WideCharToMultiByte(CP_UTF8, 0, value.data(), static_cast<int>(value.size()), nullptr, 0, nullptr, nullptr);
    std::string result(n, '\0'); WideCharToMultiByte(CP_UTF8, 0, value.data(), static_cast<int>(value.size()), &result[0], n, nullptr, nullptr); return result;
}
std::wstring Attr(const wchar_t* name, const std::wstring& value) { return L" " + std::wstring(name) + L"=\"" + Escape(value) + L"\""; }
bool SaveHistory() {
    if (!historyWritable || !EnsureDirectory(dataRoot)) return false;
    std::wstring xml = L"<?xml version=\"1.0\" encoding=\"UTF-8\"?><state api=\"4\"><hosts/><messages>";
    for (const auto& pair : history) { const auto& m = pair.second;
        xml += L"<message" + Attr(L"id",m.id) + Attr(L"peer",m.peer) + Attr(L"name",m.name) + Attr(L"direction",m.direction) + Attr(L"kind",m.kind) + Attr(L"transfer",m.transfer) + Attr(L"delivery",m.delivery) + Attr(L"directory",m.directory) + Attr(L"time",std::to_wstring(m.time)) + Attr(L"imageSize",std::to_wstring(m.imageSize)) + Attr(L"imagePath",m.imagePath) + Attr(L"imageState",m.imageState) + L"><body>" + Escape(m.body) + L"</body><files>" + Escape(m.files) + L"</files></message>";
    }
    xml += L"</messages></state>"; std::string bytes = Utf8(xml);
    std::wstring path = dataRoot + L"\\history.xml", temp = path + L".tmp";
    HANDLE f = CreateFileW(temp.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr); if (f == INVALID_HANDLE_VALUE) return false;
    DWORD wrote = 0; bool ok = WriteFile(f,bytes.data(),static_cast<DWORD>(bytes.size()),&wrote,nullptr) && wrote == bytes.size(); CloseHandle(f);
    if (ok) ok = MoveFileExW(temp.c_str(),path.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH) != FALSE;
    if (!ok) DeleteFileW(temp.c_str()); return ok;
}
void LoadHistory() {
    std::vector<BYTE> bytes; if (!ReadFileBytes(dataRoot + L"\\history.xml",bytes)) return;
    EngineSnapshot saved; std::wstring error; if (!ParseSnapshot(std::string(bytes.begin(),bytes.end()),saved,error)) { historyWritable = false; Error(L"Win7 版的历史记录无法读取，原文件已保留，本次不会覆盖它。"); return; }
    for (auto& message : saved.messages) { if (message.imageState==L"receiving") message.imageState=L"error"; history[message.id] = message; }
}
void Tray(bool add) {
    NOTIFYICONDATAW item = {}; item.cbSize = sizeof(item); item.hWnd = mainWindow; item.uID = 1;
    if (!add) { Shell_NotifyIconW(NIM_DELETE,&item); return; }
    item.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP; item.uCallbackMessage = WM_TRAY; item.hIcon = appIcon;
    wcscpy_s(item.szTip,L"LanTrans 局域网消息"); Shell_NotifyIconW(NIM_ADD,&item);
}
void Notify(const MessageInfo& message, bool transfer=false) {
    if (transfer ? !transferNotifications : !notifications) return;
    NOTIFYICONDATAW item = {}; item.cbSize = sizeof(item); item.hWnd = mainWindow; item.uID = 1; item.uFlags = NIF_INFO;
    wcsncpy_s(item.szInfoTitle,message.name.c_str(),_TRUNCATE);
    std::wstring summary=transfer ? (message.transfer==L"complete" ? L"文件传输完成" : L"文件传输失败") : message.kind==L"image" ? L"收到图片" : L"收到新消息";
    if(!transfer && previewNotifications && !message.body.empty()) summary=message.body.substr(0,80);
    wcsncpy_s(item.szInfo,summary.c_str(),_TRUNCATE);
    item.dwInfoFlags = NIIF_INFO; item.uTimeout = 5000; notifiedPeer = message.peer; Shell_NotifyIconW(NIM_MODIFY,&item);
    if(playSound) MessageBeep(MB_ICONASTERISK);
    if(!transfer && notificationMode!=0) { selectedPeer=message.peer; ShowWindow(mainWindow,SW_RESTORE); SetForegroundWindow(mainWindow); }
}
std::wstring MessageLabel(const MessageInfo& message) {
    std::wstring text=message.body;
    if(!message.files.empty() && message.kind!=L"image") text+=(text.empty()?L"":L"\n\n")+message.files;
    if(message.kind==L"image" && message.imageState!=L"ready") text+=(text.empty()?L"":L"\n")+std::wstring(message.imageState==L"error"?L"图片缓存失败，请重新发送":L"正在接收图片…");
    return text;
}
std::wstring MessageAction(const MessageInfo& message) {
    if(message.imageState==L"ready") return L"查看图片";
    if(message.kind==L"image") return L"";
    if(message.transfer==L"complete" && !message.directory.empty()) return L"打开保存目录";
    if(message.direction==L"in" && message.transfer==L"offered") return L"保存附件";
    return L"";
}
std::wstring MessageTime(const MessageInfo& message) {
    if(message.time<=0 || message.time>253402300799LL) return L"";
    ULARGE_INTEGER ticks; ticks.QuadPart=static_cast<ULONGLONG>(message.time)*10000000ULL+116444736000000000ULL;
    FILETIME utc={ticks.LowPart,ticks.HighPart},local; SYSTEMTIME value,now; GetLocalTime(&now);
    if(!FileTimeToLocalFileTime(&utc,&local) || !FileTimeToSystemTime(&local,&value)) return L"";
    wchar_t text[40];
    if(value.wYear==now.wYear && value.wMonth==now.wMonth && value.wDay==now.wDay) swprintf_s(text,L"%02u:%02u:%02u",value.wHour,value.wMinute,value.wSecond);
    else swprintf_s(text,L"%04u-%02u-%02u %02u:%02u",value.wYear,value.wMonth,value.wDay,value.wHour,value.wMinute);
    return text;
}
std::wstring MessageStatus(const MessageInfo& message) {
    if(message.transfer==L"transferring") return L"传输中";
    if(message.transfer==L"complete") return L"已接收";
    if(message.transfer==L"error") return L"传输失败";
    if(message.transfer==L"unavailable") return L"传输已结束";
    if(message.direction!=L"out") return L"";
    return message.delivery==L"received"?L"已接收":message.delivery==L"delivered"?L"已送达":L"发送中";
}
struct MessageLayout { int width,height,textHeight; };
int MessageAvailableWidth() {
    // Use the same width before and after the list creates its vertical scrollbar.
    RECT bounds; GetWindowRect(messagesBox,&bounds); return bounds.right-bounds.left-GetSystemMetrics(SM_CXVSCROLL)-18;
}
MessageLayout MeasureMessage(HDC dc,const MessageInfo& msg,int available) {
    int limit=max(100,available*4/5-32); auto text=MessageLabel(msg); RECT measured={0,0,limit,0};
    auto old=SelectObject(dc,font); DrawTextW(dc,text.c_str(),-1,&measured,DT_CALCRECT|DT_WORDBREAK|DT_NOPREFIX);
    int width=max(96,measured.right+28), th=text.empty()?0:measured.bottom;
    if(msg.imageState==L"ready") {
        Gdiplus::Bitmap image(msg.imagePath.c_str(),FALSE);
        if(image.GetLastStatus()==Gdiplus::Ok && image.GetWidth() && image.GetHeight()) {
            double fit=min(180.0/image.GetWidth(),95.0/image.GetHeight()); width=max(width,static_cast<int>(image.GetWidth()*fit)+28);
        }
    }
    if(!WebLinks(msg.body).empty()) width=max(width,min(limit+28,260));
    if(!MessageAction(msg).empty()) width=max(width,148);
    SelectObject(dc,old);
    int height=th+28+static_cast<int>(WebLinks(msg.body).size())*24+(msg.imageState==L"ready"?110:0)+(!MessageAction(msg).empty()?32:0);
    return {min(width,limit+28),max(height,44),th};
}
RECT MessageBubble(const RECT& row,const MessageInfo& msg,const MessageLayout& layout) {
    int x=msg.direction==L"out"?row.right-layout.width-12:row.left+12;
    return {x,row.top+27,x+layout.width,row.top+27+layout.height};
}
void RenderMessages() {
    std::vector<const MessageInfo*> ordered; for(const auto& pair:history) if(pair.second.peer==selectedPeer) ordered.push_back(&pair.second);
    std::sort(ordered.begin(),ordered.end(),[](const MessageInfo* a,const MessageInfo* b){ return a->time<b->time; });
    std::wstring signature=selectedPeer;
    for(const auto* m:ordered) signature+=m->id+m->body+m->files+m->delivery+m->transfer+m->imageState+m->imagePath+m->directory;
    if(signature==renderedMessages) return; renderedMessages=std::move(signature);
    int oldIndex=static_cast<int>(SendMessageW(messagesBox,LB_GETCURSEL,0,0));
    std::wstring selected=oldIndex>=0 && static_cast<size_t>(oldIndex)<messageIds.size()?messageIds[oldIndex]:L"";
    int top=static_cast<int>(SendMessageW(messagesBox,LB_GETTOPINDEX,0,0)); size_t oldCount=messageIds.size();
    SendMessageW(messagesBox,WM_SETREDRAW,FALSE,0); SendMessageW(messagesBox,LB_RESETCONTENT,0,0); messageIds.clear();
    RECT client; GetClientRect(messagesBox,&client); HDC dc=GetDC(messagesBox);
    for(const auto* msg:ordered) {
        auto text=MessageLabel(*msg); SendMessageW(messagesBox,LB_ADDSTRING,0,reinterpret_cast<LPARAM>(text.c_str())); messageIds.push_back(msg->id);
        auto metrics=MeasureMessage(dc,*msg,MessageAvailableWidth()); SendMessageW(messagesBox,LB_SETITEMHEIGHT,messageIds.size()-1,min(metrics.height+43+(MessageStatus(*msg).empty()?0:22),30000));
        if(msg->id==selected) SendMessageW(messagesBox,LB_SETCURSEL,messageIds.size()-1,0);
    }
    ReleaseDC(messagesBox,dc);
    if(!messageIds.empty()) SendMessageW(messagesBox,LB_SETTOPINDEX,messageIds.size()>oldCount?messageIds.size()-1:max(0,top),0);
    SendMessageW(messagesBox,WM_SETREDRAW,TRUE,0); InvalidateRect(messagesBox,nullptr,TRUE);
}
void RenderPeers() {
    SendMessageW(peersBox,WM_SETREDRAW,FALSE,0); SendMessageW(peersBox,LB_RESETCONTENT,0,0); peerIds.clear(); int selected = -1; int online=0;
    for (const auto& peer : snapshot.peers) {
        if (!IsDeviceId(peer.id) || peer.id == snapshot.deviceId) continue;
        if(peer.online) ++online; std::wstring title = (peer.online ? L"● " : L"○ ") + peer.name + L"  " + peer.address;
        if (peer.id == selectedPeer) selected = static_cast<int>(peerIds.size());
        SendMessageW(peersBox,LB_ADDSTRING,0,reinterpret_cast<LPARAM>(title.c_str())); peerIds.push_back(peer.id);
    }
    SetWindowTextW(peerSubtitle,(std::to_wstring(online)+L" 台在线 · "+std::to_wstring(peerIds.size())+L" 位联系人").c_str());
    if(selected>=0) {
        SendMessageW(peersBox,LB_SETCURSEL,selected,0);
        for(const auto& peer:snapshot.peers) if(peer.id==selectedPeer) { SetWindowTextW(heading,peer.name.c_str()); SetWindowTextW(headerStatus,((peer.online?L"● 在线  ":L"○ 离线  ")+peer.address).c_str()); }
    } else { SetWindowTextW(heading,selectedPeer.empty()?L"让沟通留在局域网里":L"当前联系人不在线"); SetWindowTextW(headerStatus,L""); }
    SendMessageW(peersBox,WM_SETREDRAW,TRUE,0); InvalidateRect(peersBox,nullptr,TRUE);
    bool active=!selectedPeer.empty(); EnableWindow(inputBox,active); EnableWindow(GetDlgItem(mainWindow,ID_SEND),active);

}
void Layout();
void UpdateAttachments() {
    SendMessageW(attachmentBox,LB_RESETCONTENT,0,0); for (const auto& path : attachments) { auto name=std::wstring((GetFileAttributesW(path.c_str())&FILE_ATTRIBUTE_DIRECTORY)?L"[文件夹] ":ImageExtension(path)?L"[图片] ":L"[文件] ")+FileName(path); SendMessageW(attachmentBox,LB_ADDSTRING,0,reinterpret_cast<LPARAM>(name.c_str())); }
    EnableWindow(GetDlgItem(mainWindow,ID_REMOVE),FALSE);
    SetWindowTextW(attachmentTitle,(L"待发送附件（"+std::to_wstring(attachments.size())+L"）").c_str()); Layout(); renderedMessages.clear(); RenderMessages();
}
void ProcessImages(const std::set<std::wstring>& active) {
    bool receiving=false;
    for (auto& pair : history) {
        MessageInfo& image=pair.second; if (image.kind!=L"image" || image.direction!=L"in" || image.imageState!=L"receiving") continue;
        if (image.transfer==L"complete") {
            if (FileSize(image.imagePath)==image.imageSize && ValidImage(image.imagePath)) image.imageState=L"ready";
            else image.imageState=L"error";
        } else if (image.transfer==L"error" || image.transfer==L"unavailable") image.imageState=L"error";
        else receiving=true;
    }
    if (receiving) return;
    for (auto& pair : history) {
        MessageInfo& image=pair.second;
        if (!active.count(image.id) || image.kind!=L"image" || image.direction!=L"in" || !image.imageState.empty() || image.transfer!=L"offered") continue;
        std::wstring name=image.files;
        if (name.empty() || name!=FileName(name) || name==L"." || name==L".." || name.find_first_of(L"\\/:\r\n")!=std::wstring::npos || !ImageExtension(name)) { image.imageState=L"error"; break; }
        std::wstring folder=NewImageDirectory(image.imageSize); if (folder.empty()) { image.imageState=L"error"; break; }
        image.imagePath=folder+L"\\"+name;
        std::wstring error; if (ParseResult(engine.Receive(image.id,folder),error)) image.imageState=L"receiving"; else image.imageState=L"error";
        break;
    }
}
bool Poll() {
    try {
        EngineSnapshot next; std::wstring error; if (!ParseSnapshot(engine.Snapshot(),next,error)) { SetWindowTextW(statusText,error.c_str()); return false; }
        std::set<std::wstring> active;
        for (auto& message : next.messages) {
            if (!IsDeviceId(message.peer)) continue;
            active.insert(message.id);
            auto previous = history.find(message.id); bool isNew = previous == history.end();
            std::wstring oldTransfer = isNew ? L"" : previous->second.transfer;
            if (!isNew) { message.imagePath = previous->second.imagePath; message.imageState = previous->second.imageState; }
            auto pending=pendingImages.find(message.id); if (pending!=pendingImages.end()) { message.imagePath=pending->second; message.imageState=L"ready"; pendingImages.erase(pending); }
            history[message.id] = message;
            if (isNew && !firstSnapshot && message.direction == L"in") Notify(message);
            if (!isNew && !firstSnapshot && message.transfer!=oldTransfer && (message.transfer==L"complete" || message.transfer==L"error")) Notify(message,true);
        }
        snapshot = std::move(next); firstSnapshot = false; ProcessImages(active); RenderPeers(); RenderMessages();
        SetWindowTextW(statusText,snapshot.nickname.c_str()); SetWindowTextW(portText,(L"端口 "+std::to_wstring(listenPort)+L" 已就绪").c_str()); SaveHistory(); return true;
    } catch (...) { SetWindowTextW(statusText,L"通信核心暂时不可用"); SetWindowTextW(portText,L"端口状态暂不可用"); return false; }
}
std::wstring ChooseFolder(const wchar_t* title) {
    BROWSEINFOW info = {}; info.hwndOwner = mainWindow; info.lpszTitle = title; info.ulFlags = BIF_RETURNONLYFSDIRS | BIF_NEWDIALOGSTYLE;
    PIDLIST_ABSOLUTE item = SHBrowseForFolderW(&info); if (!item) return L"";
    wchar_t path[MAX_PATH] = {}; SHGetPathFromIDListW(item,path); CoTaskMemFree(item); return path;
}
void ChooseFiles() {
    std::vector<wchar_t> buffer(65536); OPENFILENAMEW dialog = {}; dialog.lStructSize = sizeof(dialog); dialog.hwndOwner = mainWindow;
    dialog.lpstrFilter = L"所有文件\0*.*\0\0"; dialog.lpstrFile = buffer.data(); dialog.nMaxFile = static_cast<DWORD>(buffer.size());
    dialog.Flags = OFN_EXPLORER | OFN_ALLOWMULTISELECT | OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST; dialog.lpstrTitle = L"选择发送文件";
    if (!GetOpenFileNameW(&dialog)) return;
    const wchar_t* item = buffer.data(); std::wstring first(item); item += first.size() + 1;
    if (!*item) attachments.push_back(first); else while (*item) { std::wstring name(item); attachments.push_back(first + L"\\" + name); item += name.size()+1; }
    UpdateAttachments();
}
void SendCurrent() {
    if (applyingUpdate) return;
    if (selectedPeer.empty()) { Error(L"请先选择联系人。"); return; }
    std::wstring text = WindowText(inputBox); if (!attachments.empty()) while (!text.empty() && iswspace(text.back())) text.pop_back();
    if (text.empty() && attachments.empty()) return;
    try {
        std::vector<std::wstring> ordinary, images;
        for (const auto& path:attachments) { DWORD attr=GetFileAttributesW(path.c_str()); if (attr!=INVALID_FILE_ATTRIBUTES && !(attr&FILE_ATTRIBUTE_DIRECTORY) && ImageExtension(path)) images.push_back(path); else ordinary.push_back(path); }
        std::vector<std::pair<std::wstring,std::wstring>> cached;
        for (const auto& path:images) { auto copy=ImportImage(path); if (copy.empty()) { Error(L"图片无效、超过 50 MB / 4000 万像素或缓存空间不足。"); return; } cached.push_back({path,copy}); }
        if (!text.empty() || !ordinary.empty()) {
            if (!Good(engine.SendMessage(selectedPeer,text,ordinary))) return;
            SetWindowTextW(inputBox,L""); for (const auto& path:ordinary) attachments.erase(std::remove(attachments.begin(),attachments.end(),path),attachments.end());
        }
        for (const auto& pair:cached) {
            std::wstring packet; if (!Good(engine.SendImage(selectedPeer,pair.second),&packet) || packet.empty()) { UpdateAttachments(); return; }
            pendingImages[L"s-"+packet+L"-"+selectedPeer]=pair.second;
            attachments.erase(std::remove(attachments.begin(),attachments.end(),pair.first),attachments.end());
        }
        if (ordinary.empty() && !cached.empty()) SetWindowTextW(inputBox,L""); UpdateAttachments(); Poll();
    }
    catch (...) { Error(L"消息发送失败。"); }
}
bool UpdateSafe(const EngineSnapshot& state) {
    if(!attachments.empty() || !WindowText(inputBox).empty()) return false;
    for(const auto& message:state.messages) if(message.transfer==L"offered" || message.transfer==L"transferring" || message.delivery==L"queued" || message.delivery==L"negotiating" || message.delivery==L"sending") return false;
    for(const auto& pair:history) if(pair.second.imageState==L"receiving") return false;
    return true;
}
bool IsInstalled() {
    wchar_t path[MAX_PATH]={}; return GetModuleFileNameW(nullptr,path,MAX_PATH) && _wcsicmp(path,(Win7InstallRoot()+L"\\LanTrans.exe").c_str())==0;
}
void UpdateTick() {
    if(!IsInstalled() || exiting || applyingUpdate) return;
    if(pendingUpdate) {
        if(!UpdateSafe(snapshot) || !SaveHistory()) return;
        applyingUpdate=true; EnableWindow(mainWindow,FALSE); std::wstring error;
        if(StartWin7Update(*pendingUpdate,error)) {
            bool safe=false;
            try { safe=Poll() && UpdateSafe(snapshot) && SaveHistory(); } catch (...) {}
            if(safe) { exiting=true; DestroyWindow(mainWindow); return; }
        }
        HANDLE cancel=CreateFileW((pendingUpdate->directory+L"\\cancelled").c_str(),GENERIC_WRITE,0,nullptr,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr); if(cancel!=INVALID_HANDLE_VALUE) CloseHandle(cancel);
        pendingUpdate.reset(); applyingUpdate=false; EnableWindow(mainWindow,TRUE); nextUpdateCheck=GetTickCount64()+5*60*1000;
        return;
    }
    if(checkingUpdate || GetTickCount64()<nextUpdateCheck) return;
    checkingUpdate=true; nextUpdateCheck=GetTickCount64()+30*60*1000;
    HWND destination=mainWindow; std::wstring title=LT_WINDOW_TITLE_W, version=title.substr(title.find(L"Ver. ")+5);
    std::thread([destination,version]() {
        HRESULT init=CoInitializeEx(nullptr,COINIT_MULTITHREADED); auto* result=new Win7UpdateResult();
        try { *result=CheckWin7Update(version); } catch (...) { result->error=L"更新检查失败。"; }
        if(SUCCEEDED(init)) CoUninitialize(); if(!PostMessageW(destination,WM_UPDATE_READY,0,reinterpret_cast<LPARAM>(result))) delete result;
    }).detach();
}
void ReceiveSelected() {
    int index = static_cast<int>(SendMessageW(messagesBox, LB_GETCURSEL, 0, 0));
    if (index < 0 || static_cast<size_t>(index) >= messageIds.size()) { Error(L"请先选择要保存的消息。"); return; }
    auto& message = history[messageIds[index]];
    if (message.transfer == L"complete" && !message.directory.empty()) { ShellExecuteW(mainWindow,L"open",message.directory.c_str(),nullptr,nullptr,SW_SHOWNORMAL); return; }
    if (message.direction != L"in" || message.transfer != L"offered") { Error(L"该消息没有可接收的附件。"); return; }
    std::wstring directory = askDirectory ? ChooseFolder(L"选择附件保存目录") : receiveDirectory; if (directory.empty() || !EnsureDirectory(directory)) return;
    try { if (Good(engine.Receive(message.id,directory))) Poll(); } catch (...) { Error(L"接收失败。"); }
}
struct Viewer { std::wstring path; double zoom=1, x=0, y=0; bool dragging=false; POINT point={}; };
LRESULT CALLBACK ViewerProc(HWND window,UINT message,WPARAM w,LPARAM l) {
    Viewer* view=reinterpret_cast<Viewer*>(GetWindowLongPtrW(window,GWLP_USERDATA));
    if (message==WM_NCCREATE) { auto* create=reinterpret_cast<CREATESTRUCTW*>(l); view=static_cast<Viewer*>(create->lpCreateParams); SetWindowLongPtrW(window,GWLP_USERDATA,reinterpret_cast<LONG_PTR>(view)); }
    if (!view) return DefWindowProcW(window,message,w,l);
    switch(message) {
    case WM_CREATE: {
        HWND save=CreateWindowW(L"BUTTON",L"保存图片",WS_CHILD|WS_VISIBLE|WS_TABSTOP|BS_PUSHBUTTON,14,10,110,30,window,reinterpret_cast<HMENU>(1),GetModuleHandleW(nullptr),nullptr);
        SendMessageW(save,WM_SETFONT,reinterpret_cast<WPARAM>(font),TRUE); Theme::Button(save,true); return 0;
    }
    case WM_KEYDOWN: if(w==VK_ESCAPE) { DestroyWindow(window); return 0; } break;
    case WM_GETMINMAXINFO: { auto* sizes=reinterpret_cast<MINMAXINFO*>(l); sizes->ptMinTrackSize.x=360; sizes->ptMinTrackSize.y=240; return 0; }
    case WM_COMMAND:
        if (LOWORD(w)==1) {
            wchar_t name[MAX_PATH]; wcsncpy_s(name,FileName(view->path).c_str(),_TRUNCATE); OPENFILENAMEW dialog={}; dialog.lStructSize=sizeof(dialog); dialog.hwndOwner=window;
            dialog.lpstrFilter=L"原格式图片\0*.*\0\0"; dialog.lpstrFile=name; dialog.nMaxFile=MAX_PATH; dialog.Flags=OFN_OVERWRITEPROMPT|OFN_PATHMUSTEXIST; dialog.lpstrTitle=L"保存图片";
            if (GetSaveFileNameW(&dialog) && !CopyFileW(view->path.c_str(),name,FALSE)) MessageBoxW(window,L"保存图片失败。",L"LanTrans",MB_ICONWARNING);
        } return 0;
    case WM_MOUSEWHEEL:
        view->zoom *= GET_WHEEL_DELTA_WPARAM(w)>0 ? 1.2 : 1.0/1.2; if(view->zoom<1) view->zoom=1; if(view->zoom>8) view->zoom=8;
        if(view->zoom==1) view->x=view->y=0; InvalidateRect(window,nullptr,TRUE); return 0;
    case WM_LBUTTONDOWN:
        if(view->zoom>1) { view->dragging=true; view->point.x=GET_X_LPARAM(l); view->point.y=GET_Y_LPARAM(l); SetCapture(window); } return 0;
    case WM_MOUSEMOVE:
        if(view->dragging && (w&MK_LBUTTON)) { POINT p={GET_X_LPARAM(l),GET_Y_LPARAM(l)}; view->x+=p.x-view->point.x; view->y+=p.y-view->point.y; view->point=p; InvalidateRect(window,nullptr,TRUE); } return 0;
    case WM_LBUTTONUP: view->dragging=false; ReleaseCapture(); return 0;
    case WM_CAPTURECHANGED: view->dragging=false; return 0;
    case WM_PAINT: {
        PAINTSTRUCT ps; HDC dc=BeginPaint(window,&ps); RECT r; GetClientRect(window,&r); FillRect(dc,&r,Theme::Brush(Theme::Canvas)); RECT toolbar={0,0,r.right,50}; FillRect(dc,&toolbar,Theme::Brush(RGB(255,255,255)));
        RECT hint={140,10,r.right-12,40}; SelectObject(dc,smallFont); SetBkMode(dc,TRANSPARENT); SetTextColor(dc,Theme::Muted); DrawTextW(dc,L"滚轮缩放 · 放大后拖动 · Esc 关闭",-1,&hint,DT_RIGHT|DT_VCENTER|DT_SINGLELINE);
        Gdiplus::Bitmap bitmap(view->path.c_str(),FALSE); UINT iw=bitmap.GetWidth(),ih=bitmap.GetHeight();
        if(bitmap.GetLastStatus()==Gdiplus::Ok && iw && ih) {
            double width=r.right, height=r.bottom-50, fit=min(width/iw,height/ih), drawW=iw*fit*view->zoom, drawH=ih*fit*view->zoom;
            double limitX=max(0.0,(drawW-width)/2),limitY=max(0.0,(drawH-height)/2);
            view->x=max(-limitX,min(limitX,view->x)); view->y=max(-limitY,min(limitY,view->y));
            Gdiplus::Graphics graphics(dc); graphics.SetInterpolationMode(Gdiplus::InterpolationModeHighQualityBicubic);
            graphics.SetClip(Gdiplus::Rect(0,50,r.right,r.bottom-50));
            graphics.DrawImage(&bitmap,Gdiplus::RectF(static_cast<float>((width-drawW)/2+view->x),static_cast<float>(50+(height-drawH)/2+view->y),static_cast<float>(drawW),static_cast<float>(drawH)));
        }
        EndPaint(window,&ps); return 0;
    }
    case WM_DESTROY: delete view; return 0;
    }
    return DefWindowProcW(window,message,w,l);
}
void ViewSelected() {
    int index=static_cast<int>(SendMessageW(messagesBox,LB_GETCURSEL,0,0));
    if(index<0 || static_cast<size_t>(index)>=messageIds.size()) { Error(L"请先选择图片消息。"); return; }
    const auto& item=history[messageIds[index]];
    if(item.imageState!=L"ready" || !ValidImage(item.imagePath)) { Error(L"图片尚未接收完成或缓存不可用。"); return; }
    auto* view=new Viewer(); view->path=item.imagePath;
    HWND window=CreateWindowExW(0,L"LanTransWin7Viewer",L"图片预览 · LanTrans",WS_OVERLAPPEDWINDOW|WS_VISIBLE,CW_USEDEFAULT,CW_USEDEFAULT,820,620,mainWindow,nullptr,GetModuleHandleW(nullptr),view);
    if(!window) delete view; else CenterOwned(window);
}
enum { PREF_NAME=301, PREF_TRAY, PREF_NOTIFY, PREF_TRANSFER, PREF_PREVIEW, PREF_SOUND, PREF_ASK, PREF_DIR, PREF_BROWSE, PREF_MODE, PREF_SAVE };
HWND PrefControl(HWND parent,const wchar_t* type,const wchar_t* text,DWORD style,int id,int x,int y,int width,int height) {
    bool edit=wcscmp(type,L"EDIT")==0;
    if(edit) { style&=~WS_BORDER; x+=10; y+=8; width-=20; height-=16; }
    HWND h=CreateWindowW(type,text,WS_CHILD|WS_VISIBLE|style|(wcscmp(type,L"STATIC")?WS_TABSTOP:0),x,y,width,height,parent,reinterpret_cast<HMENU>(static_cast<INT_PTR>(id)),GetModuleHandleW(nullptr),nullptr);
    SendMessageW(h,WM_SETFONT,reinterpret_cast<WPARAM>(font),TRUE); if(edit) Theme::Field(h);
    if(wcscmp(type,L"BUTTON")==0 && !(style&BS_AUTOCHECKBOX)) Theme::Button(h,id==PREF_SAVE); return h;
}
void Check(HWND window,int id,bool value) { SendDlgItemMessageW(window,id,BM_SETCHECK,value?BST_CHECKED:BST_UNCHECKED,0); }
bool Checked(HWND window,int id) { return SendDlgItemMessageW(window,id,BM_GETCHECK,0,0)==BST_CHECKED; }
LRESULT CALLBACK SettingsProc(HWND window,UINT message,WPARAM w,LPARAM l) {
    switch(message) {
    case WM_CREATE: {
        auto section=[&](const wchar_t* title,int y) { HWND h=PrefControl(window,L"STATIC",title,0,0,24,y,420,24); SendMessageW(h,WM_SETFONT,reinterpret_cast<WPARAM>(titleFont),TRUE); };
        section(L"个人与窗口",18);
        PrefControl(window,L"STATIC",L"显示名称",0,0,24,57,85,25); PrefControl(window,L"EDIT",displayName.c_str(),ES_AUTOHSCROLL,PREF_NAME,112,49,340,36);
        PrefControl(window,L"BUTTON",L"关闭窗口时保留在托盘",BS_AUTOCHECKBOX,PREF_TRAY,24,91,410,26); Check(window,PREF_TRAY,closeToTray);
        section(L"消息提醒",133);
        PrefControl(window,L"BUTTON",L"新消息通知",BS_AUTOCHECKBOX,PREF_NOTIFY,24,170,195,25); Check(window,PREF_NOTIFY,notifications);
        PrefControl(window,L"BUTTON",L"传输结果通知",BS_AUTOCHECKBOX,PREF_TRANSFER,244,170,208,25); Check(window,PREF_TRANSFER,transferNotifications);
        PrefControl(window,L"BUTTON",L"通知显示内容摘要",BS_AUTOCHECKBOX,PREF_PREVIEW,24,202,205,25); Check(window,PREF_PREVIEW,previewNotifications);
        PrefControl(window,L"BUTTON",L"提示音",BS_AUTOCHECKBOX,PREF_SOUND,244,202,208,25); Check(window,PREF_SOUND,playSound);
        PrefControl(window,L"STATIC",L"提醒方式",0,0,24,241,85,24);
        HWND mode=PrefControl(window,L"COMBOBOX",L"",CBS_DROPDOWNLIST|CBS_OWNERDRAWFIXED|CBS_HASSTRINGS|WS_VSCROLL,PREF_MODE,112,233,340,160);
        for(const wchar_t* name:{L"托盘气泡",L"弹出会话",L"气泡与弹出会话"}) SendMessageW(mode,CB_ADDSTRING,0,reinterpret_cast<LPARAM>(name)); SendMessageW(mode,CB_SETCURSEL,notificationMode,0);
        Theme::Combo(mode);
        section(L"文件接收",280);
        PrefControl(window,L"BUTTON",L"每次接收附件时选择保存目录",BS_AUTOCHECKBOX,PREF_ASK,24,317,420,25); Check(window,PREF_ASK,askDirectory);
        PrefControl(window,L"EDIT",receiveDirectory.c_str(),ES_AUTOHSCROLL,PREF_DIR,24,350,334,36);
        PrefControl(window,L"BUTTON",L"浏览…",BS_PUSHBUTTON,PREF_BROWSE,370,350,82,36);
        PrefControl(window,L"BUTTON",L"保存设置",BS_PUSHBUTTON,PREF_SAVE,340,397,112,32);
        Theme::Tip(window,GetDlgItem(window,PREF_DIR),L"不逐次询问时，附件保存在此目录");
        EnableWindow(mainWindow,FALSE); return 0;
    }
    case WM_COMMAND:
        if(LOWORD(w)==IDCANCEL) { DestroyWindow(window); return 0; }
        if(LOWORD(w)==PREF_BROWSE) { std::wstring path=ChooseFolder(L"选择默认接收目录"); if(!path.empty()) SetDlgItemTextW(window,PREF_DIR,path.c_str()); return 0; }
        if(LOWORD(w)==PREF_SAVE) {
            std::wstring name=WindowText(GetDlgItem(window,PREF_NAME)), directory=WindowText(GetDlgItem(window,PREF_DIR));
            if(name.empty() || directory.empty()) { MessageBoxW(window,L"请输入显示名称和接收目录。",L"LanTrans",MB_ICONWARNING); return 0; }
            try { std::wstring error; if(!ParseResult(engine.SetProfile(name),error)) { MessageBoxW(window,error.c_str(),L"LanTrans",MB_ICONWARNING); return 0; } } catch (...) { MessageBoxW(window,L"设置名称失败。",L"LanTrans",MB_ICONWARNING); return 0; }
            displayName=name; receiveDirectory=directory; closeToTray=Checked(window,PREF_TRAY); notifications=Checked(window,PREF_NOTIFY); transferNotifications=Checked(window,PREF_TRANSFER);
            previewNotifications=Checked(window,PREF_PREVIEW); playSound=Checked(window,PREF_SOUND); askDirectory=Checked(window,PREF_ASK); notificationMode=static_cast<int>(SendDlgItemMessageW(window,PREF_MODE,CB_GETCURSEL,0,0));
            if(!SavePreferences()) MessageBoxW(window,L"设置保存失败，请检查磁盘权限。",L"LanTrans",MB_ICONWARNING); else DestroyWindow(window); return 0;
        } break;
    case WM_PAINT: {
        PAINTSTRUCT ps; HDC dc=BeginPaint(window,&ps); RECT r; GetClientRect(window,&r); FillRect(dc,&r,Theme::Brush(RGB(255,255,255)));
        for(int id:{PREF_NAME,PREF_DIR}) { HWND h=GetDlgItem(window,id); if(h) Theme::FieldFrame(window,h,dc); }
        EndPaint(window,&ps); return 0;
    }
    case WM_MEASUREITEM: if(w==PREF_MODE) { reinterpret_cast<MEASUREITEMSTRUCT*>(l)->itemHeight=30; return TRUE; } break;
    case WM_DRAWITEM: if(w==PREF_MODE) {
        auto* item=reinterpret_cast<DRAWITEMSTRUCT*>(l); if(item->itemID==static_cast<UINT>(-1)) return TRUE;
        bool selected=(item->itemState&ODS_SELECTED)!=0;
        FillRect(item->hDC,&item->rcItem,Theme::Brush(selected?RGB(227,241,237):RGB(255,255,255))); SetBkMode(item->hDC,TRANSPARENT); SetTextColor(item->hDC,selected?Theme::Accent:Theme::Ink);
        auto old=SelectObject(item->hDC,font); int length=static_cast<int>(SendMessageW(item->hwndItem,CB_GETLBTEXTLEN,item->itemID,0)); std::vector<wchar_t> text(max(0,length)+1);
        if(length>=0) SendMessageW(item->hwndItem,CB_GETLBTEXT,item->itemID,reinterpret_cast<LPARAM>(text.data())); RECT label=item->rcItem; label.left+=12;
        DrawTextW(item->hDC,text.data(),-1,&label,DT_SINGLELINE|DT_VCENTER|DT_NOPREFIX); SelectObject(item->hDC,old); return TRUE;
    } break;
    case WM_CTLCOLOREDIT: case WM_CTLCOLORLISTBOX: SetBkColor(reinterpret_cast<HDC>(w),RGB(255,255,255)); SetTextColor(reinterpret_cast<HDC>(w),Theme::Ink); return reinterpret_cast<LRESULT>(Theme::Brush(RGB(255,255,255)));
    case WM_CTLCOLORSTATIC: case WM_CTLCOLORBTN: SetBkMode(reinterpret_cast<HDC>(w),TRANSPARENT); SetTextColor(reinterpret_cast<HDC>(w),Theme::Ink); return reinterpret_cast<LRESULT>(Theme::Brush(RGB(255,255,255)));
    case WM_DESTROY: settingsWindow=nullptr; EnableWindow(mainWindow,TRUE); SetForegroundWindow(mainWindow); return 0;
    case WM_CLOSE: DestroyWindow(window); return 0;
    }
    return DefWindowProcW(window,message,w,l);
}
LRESULT CALLBACK InputProc(HWND window, UINT message, WPARAM w, LPARAM l) {
    if(message==WM_SETFOCUS || message==WM_KILLFOCUS) InvalidateRect(mainWindow,nullptr,FALSE);
    if(message==WM_PASTE && IsClipboardFormatAvailable(CF_BITMAP)) { if(PasteImage()) UpdateAttachments(); else Error(L"无法读取剪贴板图片，或图片超过大小限制。"); return 0; }
    // TranslateMessage queues WM_CHAR even when WM_KEYDOWN has already sent the message.
    // Consume that character and repeated Enter presses; only Shift+Enter inserts a newline.
    if(message==WM_CHAR && (w==L'\r' || w==L'\n') && !(GetKeyState(VK_SHIFT)&0x8000)) return 0;
    if (message == WM_KEYDOWN && w == VK_RETURN && !(GetKeyState(VK_SHIFT)&0x8000) && !(GetKeyState(VK_CONTROL)&0x8000)) {
        HIMC context=ImmGetContext(window); LONG composing=context ? ImmGetCompositionStringW(context,GCS_COMPSTR,nullptr,0) : 0; if(context) ImmReleaseContext(window,context);
        if(composing<=0) { if(!(l & (1LL<<30))) PostMessageW(mainWindow,WM_COMMAND,ID_SEND,0); return 0; }
    }
    return CallWindowProcW(originalInput,window,message,w,l);
}
void ViewSelected();
LRESULT CALLBACK MessagesProc(HWND window,UINT message,WPARAM w,LPARAM l) {
    if(message==WM_SETCURSOR && LOWORD(l)==HTCLIENT) {
        POINT point; GetCursorPos(&point); ScreenToClient(window,&point);
        DWORD hit=static_cast<DWORD>(SendMessageW(window,LB_ITEMFROMPOINT,0,MAKELPARAM(point.x,point.y))); size_t index=LOWORD(hit); RECT row;
        if(!HIWORD(hit) && index<messageIds.size() && SendMessageW(window,LB_GETITEMRECT,index,reinterpret_cast<LPARAM>(&row))!=LB_ERR) {
            const auto& msg=history[messageIds[index]]; HDC dc=GetDC(window); auto metrics=MeasureMessage(dc,msg,MessageAvailableWidth()); ReleaseDC(window,dc);
            RECT bubble=MessageBubble(row,msg,metrics); int interactive=bubble.bottom-14-(MessageAction(msg).empty()?0:32)-(msg.imageState==L"ready"?110:0)-static_cast<int>(WebLinks(msg.body).size())*24;
            if(PtInRect(&bubble,point) && point.y>=interactive && point.y<bubble.bottom-8) { SetCursor(LoadCursorW(nullptr,IDC_HAND)); return TRUE; }
        }
    }
    if(message==WM_PAINT && messageIds.empty()) {
        LRESULT result=CallWindowProcW(originalMessages,window,message,w,l); HDC dc=GetDC(window); RECT r; GetClientRect(window,&r);
        SetBkMode(dc,TRANSPARENT); SetTextColor(dc,Theme::Muted); SelectObject(dc,font);
        DrawTextW(dc,selectedPeer.empty()?L"选择左侧联系人，开始聊天与传输":L"暂无消息，发送文字、图片或文件吧",-1,&r,DT_CENTER|DT_VCENTER|DT_SINGLELINE); ReleaseDC(window,dc); return result;
    }
    if(message==WM_KEYDOWN && w==VK_RETURN) { int i=static_cast<int>(SendMessageW(window,LB_GETCURSEL,0,0)); if(i>=0 && static_cast<size_t>(i)<messageIds.size()) { const auto& m=history[messageIds[i]]; if(m.imageState==L"ready") ViewSelected(); else if(!MessageAction(m).empty()) ReceiveSelected(); } return 0; }
    if(message==WM_LBUTTONUP) {
        POINT point={GET_X_LPARAM(l),GET_Y_LPARAM(l)}; DWORD result=static_cast<DWORD>(SendMessageW(window,LB_ITEMFROMPOINT,0,MAKELPARAM(point.x,point.y)));
        int index=LOWORD(result); RECT item={};
        if(!HIWORD(result) && SendMessageW(window,LB_GETITEMRECT,index,reinterpret_cast<LPARAM>(&item))!=LB_ERR) {
            if(static_cast<size_t>(index)<messageIds.size()) {
                const auto& entry=history[messageIds[index]]; auto links=WebLinks(entry.body);
                HDC dc=GetDC(window); auto metrics=MeasureMessage(dc,entry,MessageAvailableWidth()); ReleaseDC(window,dc);
                RECT bubble=MessageBubble(item,entry,metrics); int action=MessageAction(entry).empty()?0:32;
                if(PtInRect(&bubble,point)) {
                    SendMessageW(window,LB_SETCURSEL,index,0);
                    if(action && point.y>=bubble.bottom-38) { if(entry.imageState==L"ready") ViewSelected(); else ReceiveSelected(); return 0; }
                    int start=bubble.bottom-14-action-(entry.imageState==L"ready"?110:0)-static_cast<int>(links.size())*24;
                    if(point.y>=start && point.y<start+static_cast<int>(links.size())*24) { size_t link=(point.y-start)/24; ShellExecuteW(mainWindow,L"open",links[link].c_str(),nullptr,nullptr,SW_SHOWNORMAL); return 0; }
                    if(entry.imageState==L"ready" && point.y>=bubble.bottom-14-action-110) { ViewSelected(); return 0; }
                }
            }
        }
    }
    return CallWindowProcW(originalMessages,window,message,w,l);
}
HWND Child(const wchar_t* type, const wchar_t* text, DWORD style, int id) {
    HWND h = CreateWindowExW(0,type,text,WS_CHILD|WS_VISIBLE|style|(wcscmp(type,L"STATIC")?WS_TABSTOP:0),0,0,10,10,mainWindow,reinterpret_cast<HMENU>(static_cast<INT_PTR>(id)),GetModuleHandleW(nullptr),nullptr);
    SendMessageW(h,WM_SETFONT,reinterpret_cast<WPARAM>(font),TRUE); if(wcscmp(type,L"BUTTON")==0) Theme::Button(h,id==ID_SEND); return h;
}
void Layout() {
    RECT r; GetClientRect(mainWindow,&r); int width=r.right,height=r.bottom,left=244,x=left+16,right=width-x-16;
    bool hasAttachments=!attachments.empty(); int composer=hasAttachments?252:160, top=height-composer;
    MoveWindow(peerTitle,16,18,154,28,TRUE); MoveWindow(GetDlgItem(mainWindow,ID_SETTINGS),180,16,52,30,TRUE);
    MoveWindow(peerSubtitle,16,55,145,24,TRUE); MoveWindow(GetDlgItem(mainWindow,ID_REFRESH),174,52,58,28,TRUE);
    MoveWindow(peersBox,8,94,228,max(30,height-172),TRUE); MoveWindow(statusText,16,height-64,212,24,TRUE); MoveWindow(portText,16,height-36,212,22,TRUE);
    MoveWindow(heading,x,12,max(100,right-210),30,TRUE); MoveWindow(headerStatus,width-226,17,210,24,TRUE);
    MoveWindow(messagesBox,left,58,width-left,max(20,top-58),TRUE);
    MoveWindow(GetDlgItem(mainWindow,ID_FILE),x,top+10,94,30,TRUE); MoveWindow(GetDlgItem(mainWindow,ID_FOLDER),x+102,top+10,104,30,TRUE);
    for(HWND h:{attachmentBox,attachmentTitle,GetDlgItem(mainWindow,ID_REMOVE)}) ShowWindow(h,hasAttachments?SW_SHOW:SW_HIDE);
    MoveWindow(attachmentTitle,x,top+49,right-112,24,TRUE); MoveWindow(GetDlgItem(mainWindow,ID_REMOVE),width-120,top+45,104,28,TRUE);
    MoveWindow(attachmentBox,x,top+78,right,56,TRUE);
    int inputY=top+(hasAttachments?144:50);
    MoveWindow(inputBox,x+2,inputY+3,right-4,48,TRUE);
    MoveWindow(composerHint,x,height-43,max(100,right-110),28,TRUE); MoveWindow(GetDlgItem(mainWindow,ID_SEND),width-112,height-45,96,32,TRUE);
    InvalidateRect(mainWindow,nullptr,TRUE);
}
LRESULT CALLBACK WindowProc(HWND window, UINT message, WPARAM w, LPARAM l) {
    switch (message) {
    case WM_CREATE:
        mainWindow = window; font = CreateFontW(-16,0,0,0,FW_NORMAL,FALSE,FALSE,FALSE,DEFAULT_CHARSET,0,0,CLEARTYPE_QUALITY,0,L"Microsoft YaHei UI");
        smallFont=CreateFontW(-12,0,0,0,FW_NORMAL,FALSE,FALSE,FALSE,DEFAULT_CHARSET,0,0,CLEARTYPE_QUALITY,0,L"Microsoft YaHei UI");
        titleFont=CreateFontW(-19,0,0,0,FW_SEMIBOLD,FALSE,FALSE,FALSE,DEFAULT_CHARSET,0,0,CLEARTYPE_QUALITY,0,L"Microsoft YaHei UI");
        linkFont = CreateFontW(-16,0,0,0,FW_NORMAL,FALSE,TRUE,FALSE,DEFAULT_CHARSET,0,0,CLEARTYPE_QUALITY,0,L"Microsoft YaHei");
        peerTitle=Child(L"STATIC",L"局域网消息",SS_NOPREFIX,0); heading = Child(L"STATIC",L"让沟通留在局域网里",SS_ENDELLIPSIS|SS_NOPREFIX,0);
        peerSubtitle=Child(L"STATIC",L"正在发现附近设备…",0,0); headerStatus=Child(L"STATIC",L"",SS_RIGHT|SS_ENDELLIPSIS,0);
        composerHint=Child(L"STATIC",L"Enter 发送 · Shift+Enter 换行",0,0); attachmentTitle=Child(L"STATIC",L"待发送附件",0,0);
        for(HWND h:{peerTitle,heading}) SendMessageW(h,WM_SETFONT,reinterpret_cast<WPARAM>(titleFont),TRUE);
        for(HWND h:{peerSubtitle,headerStatus,composerHint,attachmentTitle}) SendMessageW(h,WM_SETFONT,reinterpret_cast<WPARAM>(smallFont),TRUE); statusText = Child(L"STATIC",L"正在启动…",SS_ENDELLIPSIS|SS_NOPREFIX,0);
        portText=Child(L"STATIC",L"正在准备端口…",SS_ENDELLIPSIS,0); SendMessageW(portText,WM_SETFONT,reinterpret_cast<WPARAM>(smallFont),TRUE);
        peersBox=Child(L"LISTBOX",L"",LBS_NOTIFY|LBS_OWNERDRAWFIXED|LBS_HASSTRINGS|WS_VSCROLL,ID_PEERS); messagesBox=Child(L"LISTBOX",L"",LBS_NOTIFY|LBS_OWNERDRAWVARIABLE|LBS_HASSTRINGS|WS_VSCROLL,ID_MESSAGES);
        originalMessages=reinterpret_cast<WNDPROC>(SetWindowLongPtrW(messagesBox,GWLP_WNDPROC,reinterpret_cast<LONG_PTR>(MessagesProc)));
        attachmentBox=Child(L"LISTBOX",L"",LBS_NOTIFY|WS_VSCROLL,ID_ATTACH); inputBox=Child(L"EDIT",L"",ES_MULTILINE|ES_AUTOVSCROLL|ES_WANTRETURN,ID_INPUT);
        originalInput=reinterpret_cast<WNDPROC>(SetWindowLongPtrW(inputBox,GWLP_WNDPROC,reinterpret_cast<LONG_PTR>(InputProc)));
        Child(L"BUTTON",L"发送",BS_PUSHBUTTON,ID_SEND); Child(L"BUTTON",L"添加文件",BS_PUSHBUTTON,ID_FILE); Child(L"BUTTON",L"添加文件夹",BS_PUSHBUTTON,ID_FOLDER);
        Child(L"BUTTON",L"移除附件",BS_PUSHBUTTON,ID_REMOVE);
        Child(L"BUTTON",L"刷新",BS_PUSHBUTTON,ID_REFRESH); Child(L"BUTTON",L"设置",BS_PUSHBUTTON,ID_SETTINGS);
        SendMessageW(peersBox,LB_SETITEMHEIGHT,0,68); SendMessageW(attachmentBox,LB_SETITEMHEIGHT,0,24);
        SendMessageW(inputBox,EM_SETMARGINS,EC_LEFTMARGIN|EC_RIGHTMARGIN,MAKELPARAM(10,10));
        Theme::Tip(window,GetDlgItem(window,ID_FILE),L"选择一个或多个文件；图片将以可预览的图片消息发送");
        Theme::Tip(window,GetDlgItem(window,ID_FOLDER),L"发送整个文件夹及其内容");
        Theme::Tip(window,GetDlgItem(window,ID_REMOVE),L"从待发送列表移除选中的附件，不会删除本地文件");
        EnableWindow(inputBox,FALSE); EnableWindow(GetDlgItem(window,ID_SEND),FALSE);
        Tray(true); DragAcceptFiles(window,TRUE); SetTimer(window,1,1200,nullptr); Layout(); return 0;
    case WM_SIZE: if (peersBox) { Layout(); renderedMessages.clear(); RenderMessages(); } return 0;
    case WM_GETMINMAXINFO: { auto* sizes=reinterpret_cast<MINMAXINFO*>(l); sizes->ptMinTrackSize.x=820; sizes->ptMinTrackSize.y=560; return 0; }
    case WM_ERASEBKGND: return 1;
    case WM_PAINT: {
        PAINTSTRUCT ps; HDC dc=BeginPaint(window,&ps); RECT r; GetClientRect(window,&r); FillRect(dc,&r,Theme::Brush(RGB(255,255,255)));
        RECT side={0,0,244,r.bottom}; FillRect(dc,&side,Theme::Brush(Theme::Sidebar));
        RECT divider={243,0,244,r.bottom}; FillRect(dc,&divider,Theme::Brush(Theme::Line));
        RECT separator={244,57,r.right,58}; FillRect(dc,&separator,Theme::Brush(Theme::Line));
        int top=r.bottom-(attachments.empty()?160:252); RECT line={244,top,r.right,top+1}; FillRect(dc,&line,Theme::Brush(Theme::Line));
        int inputY=top+(attachments.empty()?50:144); RECT editor={260,inputY,r.right-16,inputY+54};
        Theme::Round(dc,editor,RGB(255,255,255),GetFocus()==inputBox?RGB(88,162,142):Theme::Line,7);
        if(messageIds.empty()) { RECT empty={260,100,r.right-16,top-20}; SetBkMode(dc,TRANSPARENT); SetTextColor(dc,Theme::Muted); SelectObject(dc,font); DrawTextW(dc,selectedPeer.empty()?L"选择左侧联系人，开始聊天与传输":L"暂无消息，发送文字、图片或文件吧",-1,&empty,DT_CENTER|DT_VCENTER|DT_SINGLELINE); }
        EndPaint(window,&ps); return 0;
    }
    case WM_CTLCOLORSTATIC: {
        HDC dc=reinterpret_cast<HDC>(w); HWND h=reinterpret_cast<HWND>(l); SetBkMode(dc,TRANSPARENT); SetTextColor(dc,h==portText?Theme::Accent:h==heading||h==peerTitle||h==statusText?Theme::Ink:Theme::Muted);
        return reinterpret_cast<LRESULT>(Theme::Brush(h==peerTitle||h==peerSubtitle||h==statusText||h==portText?Theme::Sidebar:RGB(255,255,255)));
    }
    case WM_CTLCOLOREDIT: SetTextColor(reinterpret_cast<HDC>(w),Theme::Ink); SetBkColor(reinterpret_cast<HDC>(w),RGB(255,255,255)); return reinterpret_cast<LRESULT>(Theme::Brush(RGB(255,255,255)));
    case WM_CTLCOLORLISTBOX: {
        COLORREF color=reinterpret_cast<HWND>(l)==peersBox?Theme::Sidebar:reinterpret_cast<HWND>(l)==messagesBox?Theme::Canvas:RGB(255,255,255);
        SetBkColor(reinterpret_cast<HDC>(w),color); SetTextColor(reinterpret_cast<HDC>(w),Theme::Ink); return reinterpret_cast<LRESULT>(Theme::Brush(color));
    }
    case WM_MEASUREITEM: { auto* m=reinterpret_cast<MEASUREITEMSTRUCT*>(l); m->itemHeight=w==ID_PEERS?68:60; return TRUE; }
    case WM_DRAWITEM: {
        auto* item=reinterpret_cast<DRAWITEMSTRUCT*>(l); if(item->itemID==static_cast<UINT>(-1)) return TRUE;
        HDC dc=item->hDC; bool selected=(item->itemState&ODS_SELECTED)!=0; SetBkMode(dc,TRANSPARENT);
        if(w==ID_PEERS && item->itemID<peerIds.size()) {
            FillRect(dc,&item->rcItem,Theme::Brush(Theme::Sidebar)); const PeerInfo* peer=nullptr;
            for(const auto& p:snapshot.peers) if(p.id==peerIds[item->itemID]) { peer=&p; break; } if(!peer) return TRUE;
            RECT card=item->rcItem; InflateRect(&card,-4,-3); if(selected) Theme::Round(dc,card,RGB(227,241,237),RGB(227,241,237));
            RECT avatar={card.left+9,card.top+12,card.left+45,card.top+48}; Theme::Round(dc,avatar,RGB(220,237,232),RGB(220,237,232));
            SelectObject(dc,font); SetTextColor(dc,Theme::Accent); std::wstring initial=peer->name.empty()?L"?":peer->name.substr(0,1); DrawTextW(dc,initial.c_str(),-1,&avatar,DT_CENTER|DT_VCENTER|DT_SINGLELINE|DT_NOPREFIX);
            RECT name={card.left+55,card.top+10,card.right-18,card.top+33}; SetTextColor(dc,Theme::Ink); DrawTextW(dc,peer->name.c_str(),-1,&name,DT_SINGLELINE|DT_END_ELLIPSIS|DT_NOPREFIX);
            RECT address={name.left,card.top+35,card.right-10,card.bottom-4}; SelectObject(dc,smallFont); SetTextColor(dc,Theme::Muted); DrawTextW(dc,peer->address.c_str(),-1,&address,DT_SINGLELINE|DT_END_ELLIPSIS|DT_NOPREFIX);
            RECT dot={card.right-14,card.top+18,card.right-6,card.top+26}; Theme::Round(dc,dot,peer->online?RGB(46,160,105):RGB(170,183,191),peer->online?RGB(46,160,105):RGB(170,183,191),3);
            if((item->itemState&ODS_FOCUS) && !(SendMessageW(peersBox,WM_QUERYUISTATE,0,0)&UISF_HIDEFOCUS)) DrawFocusRect(dc,&card); return TRUE;
        }
        if(w!=ID_MESSAGES || item->itemID>=messageIds.size()) break;
        FillRect(dc,&item->rcItem,Theme::Brush(Theme::Canvas)); auto& msg=history[messageIds[item->itemID]];
        auto metrics=MeasureMessage(dc,msg,MessageAvailableWidth()); RECT bubble=MessageBubble(item->rcItem,msg,metrics);
        Theme::Round(dc,bubble,msg.direction==L"out"?RGB(227,241,237):RGB(255,255,255),selected?RGB(88,162,142):Theme::Line);
        RECT meta={item->rcItem.left+12,item->rcItem.top+5,item->rcItem.right-12,item->rcItem.top+24}; SelectObject(dc,smallFont); SetTextColor(dc,Theme::Muted);
        std::wstring caption=(msg.direction==L"out"?L"我":msg.name)+L"    "+MessageTime(msg);
        DrawTextW(dc,caption.c_str(),-1,&meta,DT_SINGLELINE|DT_END_ELLIPSIS|DT_NOPREFIX|(msg.direction==L"out"?DT_RIGHT:DT_LEFT));
        auto status=MessageStatus(msg); if(!status.empty()) {
            RECT footer={item->rcItem.left+12,bubble.bottom+5,item->rcItem.right-12,bubble.bottom+25};
            DrawTextW(dc,status.c_str(),-1,&footer,DT_SINGLELINE|DT_END_ELLIPSIS|DT_NOPREFIX|(msg.direction==L"out"?DT_RIGHT:DT_LEFT));
        }
        SelectObject(dc,font); SetTextColor(dc,Theme::Ink); RECT label={bubble.left+14,bubble.top+14,bubble.right-14,bubble.top+14+metrics.textHeight}; auto text=MessageLabel(msg);
        DrawTextW(dc,text.c_str(),-1,&label,DT_WORDBREAK|DT_NOPREFIX);
        auto links=WebLinks(msg.body); auto action=MessageAction(msg); int y=bubble.bottom-14-(action.empty()?0:32)-(msg.imageState==L"ready"?110:0)-static_cast<int>(links.size())*24;
        SelectObject(dc,linkFont); SetTextColor(dc,Theme::Accent);
        for(const auto& url:links) { RECT link={bubble.left+14,y,bubble.right-14,y+24}; DrawTextW(dc,url.c_str(),-1,&link,DT_SINGLELINE|DT_END_ELLIPSIS|DT_NOPREFIX); y+=24; }
        if(msg.imageState==L"ready" && ValidImage(msg.imagePath)) { Gdiplus::Bitmap image(msg.imagePath.c_str(),FALSE); double fit=min(180.0/image.GetWidth(),95.0/image.GetHeight()); Gdiplus::Graphics g(dc); g.SetInterpolationMode(Gdiplus::InterpolationModeHighQualityBicubic); g.DrawImage(&image,Gdiplus::Rect(bubble.left+14,y,static_cast<int>(image.GetWidth()*fit),static_cast<int>(image.GetHeight()*fit))); }
        if(!action.empty()) { RECT button={bubble.left+12,bubble.bottom-40,bubble.right-12,bubble.bottom-8}; Theme::Round(dc,button,RGB(248,252,250),RGB(206,226,218),6); SelectObject(dc,smallFont); SetTextColor(dc,Theme::Accent); DrawTextW(dc,action.c_str(),-1,&button,DT_CENTER|DT_VCENTER|DT_SINGLELINE); }
        return TRUE;
    }
    case WM_TIMER: if (w==1) { Poll(); UpdateTick(); } return 0;
    case WM_DROPFILES: { HDROP drop=reinterpret_cast<HDROP>(w); UINT count=DragQueryFileW(drop,0xffffffff,nullptr,0); for(UINT i=0;i<count;i++) { UINT size=DragQueryFileW(drop,i,nullptr,0); std::vector<wchar_t> path(size+1); if(DragQueryFileW(drop,i,path.data(),size+1)) attachments.push_back(path.data()); } DragFinish(drop); UpdateAttachments(); return 0; }
    case WM_UPDATE_READY: {
        std::unique_ptr<Win7UpdateResult> result(reinterpret_cast<Win7UpdateResult*>(l)); checkingUpdate=false;
        if(!result->error.empty()) nextUpdateCheck=GetTickCount64()+5*60*1000;
        else if(!result->directory.empty()) { pendingUpdate=std::move(result); SetWindowTextW(statusText,L"新版已下载，将在收发和输入结束后更新。"); }
        return 0;
    }
    case WM_COMMAND:
        switch (LOWORD(w)) {
        case ID_ATTACH: if(HIWORD(w)==LBN_SELCHANGE) EnableWindow(GetDlgItem(window,ID_REMOVE),SendMessageW(attachmentBox,LB_GETCURSEL,0,0)!=LB_ERR); break;
        case ID_PEERS: if (HIWORD(w)==LBN_SELCHANGE) { int i=static_cast<int>(SendMessageW(peersBox,LB_GETCURSEL,0,0)); if (i>=0 && static_cast<size_t>(i)<peerIds.size()) { selectedPeer=peerIds[i]; RenderPeers(); RenderMessages(); } } break;
        case ID_SEND: SendCurrent(); break;
        case ID_FILE: ChooseFiles(); break;
        case ID_FOLDER: { auto folder=ChooseFolder(L"选择要发送的文件夹"); if (!folder.empty()) { attachments.push_back(folder); UpdateAttachments(); } break; }
        case ID_REMOVE: { int i=static_cast<int>(SendMessageW(attachmentBox,LB_GETCURSEL,0,0)); if (i>=0 && static_cast<size_t>(i)<attachments.size()) { attachments.erase(attachments.begin()+i); UpdateAttachments(); } break; }
        case ID_RECEIVE: ReceiveSelected(); break;
        case ID_VIEW: ViewSelected(); break;
        case ID_REFRESH: try { Good(engine.Refresh()); Poll(); } catch (...) { Error(L"刷新失败。"); } break;
        case ID_SETTINGS: if(IsWindow(settingsWindow)) { SetForegroundWindow(settingsWindow); break; } settingsWindow=CreateWindowExW(WS_EX_DLGMODALFRAME,L"LanTransWin7Settings",L"LanTrans 设置",WS_OVERLAPPED|WS_CAPTION|WS_SYSMENU|WS_VISIBLE|WS_CLIPCHILDREN,CW_USEDEFAULT,CW_USEDEFAULT,495,485,window,nullptr,GetModuleHandleW(nullptr),nullptr); if(settingsWindow) CenterOwned(settingsWindow); break;
        case ID_EXIT: exiting=true; DestroyWindow(window); break;
        }
        return 0;
    case WM_TRAY:
        if (l==WM_LBUTTONDBLCLK || l==NIN_BALLOONUSERCLICK) { if (l==NIN_BALLOONUSERCLICK && !notifiedPeer.empty()) selectedPeer=notifiedPeer; ShowWindow(window,SW_RESTORE); SetForegroundWindow(window); RenderPeers(); RenderMessages(); }
        else if (l==WM_RBUTTONUP) { HMENU menu=CreatePopupMenu(); AppendMenuW(menu,MF_STRING,ID_EXIT,L"退出 LanTrans"); POINT p; GetCursorPos(&p); SetForegroundWindow(window); TrackPopupMenu(menu,TPM_RIGHTBUTTON,p.x,p.y,0,window,nullptr); DestroyMenu(menu); }
        return 0;
    case WM_CLOSE: if (closeToTray && !exiting) { ShowWindow(window,SW_HIDE); return 0; } DestroyWindow(window); return 0;
    case WM_DESTROY: KillTimer(window,1); SaveHistory(); Tray(false); DeleteObject(font); DeleteObject(linkFont); DeleteObject(smallFont); DeleteObject(titleFont); PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(window,message,w,l);
}
}

int WINAPI wWinMain(HINSTANCE instance,HINSTANCE,PWSTR,int show) {
    int port=2425, argc=0; LPWSTR* argv=CommandLineToArgvW(GetCommandLineW(),&argc);
    bool startHidden=false;
    if(argv) for(int i=1;i<argc;i++) if(wcscmp(argv[i],L"--start-hidden")==0) startHidden=true;
    if(argv && argc==4 && (wcscmp(argv[1],L"--apply-update")==0 || wcscmp(argv[1],L"--recover-update")==0)) {
        bool recover=wcscmp(argv[1],L"--recover-update")==0; if(FAILED(CoInitializeEx(nullptr,COINIT_MULTITHREADED))) { LocalFree(argv); return 1; }
        int result=ApplyWin7Update(argv[2],wcstoul(argv[3],nullptr,10),recover); CoUninitialize(); LocalFree(argv); return result;
    }
    if(argv && ((argc==2 && wcscmp(argv[1],L"--uninstall")==0) || (argc==3 && wcscmp(argv[1],L"--finish-uninstall")==0))) {
        wchar_t self[MAX_PATH]; GetModuleFileNameW(nullptr,self,MAX_PATH); if(FAILED(CoInitializeEx(nullptr,COINIT_APARTMENTTHREADED))) { LocalFree(argv); return 1; }
        int result=argc==2 ? UninstallWin7(self) : FinishUninstallWin7(self,wcstoul(argv[2],nullptr,10)); CoUninitialize(); LocalFree(argv); return result;
    }
    std::wstring healthJob;
    if(argv && argc==3 && wcscmp(argv[1],L"--update-health")==0) healthJob=argv[2];
    if(argv && (argc==3 || (argc==4 && startHidden)) && wcscmp(argv[1],L"--test-port")==0) { port=_wtoi(argv[2]); if(port<1024 || port>65535) { LocalFree(argv); return 1; } closeToTray=false; }
    if(argv) LocalFree(argv);
    if(healthJob.empty() && IsInstalled()) { if(FAILED(CoInitializeEx(nullptr,COINIT_APARTMENTTHREADED))) return 1; int recovery=RecoverInterruptedWin7Update(); CoUninitialize(); if(recovery!=0) { if(recovery<0) MessageBoxW(nullptr,L"上次更新尚未完成，无法自动恢复，请重新运行 Win7 安装包。",L"LanTrans",MB_ICONWARNING); return recovery<0?1:0; } }
    HANDLE mutex=CreateMutexW(nullptr,TRUE,L"Global\\LanTrans.SingleMachine");
    if (!mutex || GetLastError()==ERROR_ALREADY_EXISTS) { MessageBoxW(nullptr,L"这台电脑已有 LanTrans 正在运行。",L"LanTrans",MB_ICONWARNING); if(mutex)CloseHandle(mutex); return 1; }
    if (FAILED(CoInitializeEx(nullptr,COINIT_APARTMENTTHREADED))) { CloseHandle(mutex); return 1; }
    Gdiplus::GdiplusStartupInput startup; Gdiplus::GdiplusStartup(&gdiplusToken,&startup,nullptr);
    INITCOMMONCONTROLSEX common={sizeof(common),ICC_WIN95_CLASSES}; InitCommonControlsEx(&common);
    dataRoot=LocalRoot(); if(port!=2425) dataRoot+=L"-test-"+std::to_wstring(port); std::wstring path,error;
    if (dataRoot.empty() || !ExtractEngine(path) || !engine.Load(path,error)) { MessageBoxW(nullptr,error.empty()?L"无法准备内置通信引擎。":error.c_str(),L"LanTrans",MB_ICONERROR); Gdiplus::GdiplusShutdown(gdiplusToken); CoUninitialize(); CloseHandle(mutex); return 1; }
    try { if (!ParseResult(engine.Start(port),error)) { MessageBoxW(nullptr,error.c_str(),L"LanTrans",MB_ICONERROR); CoUninitialize(); CloseHandle(mutex); return 1; } }
    catch (...) { MessageBoxW(nullptr,L"无法启动通信引擎。",L"LanTrans",MB_ICONERROR); CoUninitialize(); CloseHandle(mutex); return 1; }
    listenPort=port; LoadPreferences(); try { if(!displayName.empty()) engine.SetProfile(displayName); } catch (...) {} LoadHistory(); appIcon=LoadIconW(instance,MAKEINTRESOURCEW(1));
    WNDCLASSEXW cls={sizeof(cls)}; cls.lpfnWndProc=WindowProc; cls.hInstance=instance; cls.lpszClassName=L"LanTransWin7Native"; cls.hIcon=appIcon; cls.hIconSm=appIcon; cls.hCursor=LoadCursorW(nullptr,IDC_ARROW); cls.hbrBackground=reinterpret_cast<HBRUSH>(COLOR_WINDOW+1); RegisterClassExW(&cls);
    WNDCLASSEXW viewerClass=cls; viewerClass.lpfnWndProc=ViewerProc; viewerClass.lpszClassName=L"LanTransWin7Viewer"; RegisterClassExW(&viewerClass);
    WNDCLASSEXW settingsClass=cls; settingsClass.lpfnWndProc=SettingsProc; settingsClass.lpszClassName=L"LanTransWin7Settings"; RegisterClassExW(&settingsClass);
    HWND window=CreateWindowExW(0,cls.lpszClassName,LT_WINDOW_TITLE_W,WS_OVERLAPPEDWINDOW|WS_CLIPCHILDREN,CW_USEDEFAULT,CW_USEDEFAULT,900,650,nullptr,nullptr,instance,nullptr);
    if(window && !healthJob.empty() && !MarkWin7UpdateHealthy(healthJob)) { exiting=true; DestroyWindow(window); window=nullptr; }
    nextUpdateCheck=GetTickCount64()+20000;
    if (window) { ShowWindow(window,startHidden ? SW_HIDE : show); UpdateWindow(window); MSG msg; while(GetMessageW(&msg,nullptr,0,0)>0) { if(settingsWindow && IsDialogMessageW(settingsWindow,&msg)) continue; TranslateMessage(&msg); DispatchMessageW(&msg); } }
    try { engine.Stop(); } catch (...) {} Gdiplus::GdiplusShutdown(gdiplusToken); CoUninitialize(); ReleaseMutex(mutex); CloseHandle(mutex); return window ? 0 : 1;
}
