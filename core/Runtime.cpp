#include "../upstream/ipmsg-master/src/ipmsg.h"
#include "EngineApi.h"
#include "EngineService.h"
#include <mutex>
#include <atomic>
#include <process.h>
#include <stdexcept>

namespace {
std::mutex apiMutex;
HANDLE worker = NULL;
HANDLE initialized = NULL;
std::atomic<HWND> engineWindow { NULL };
std::string startupError;
int listenPort = 0;
const UINT OperationMessage = WM_APP + 900;

HINSTANCE EngineModule() {
    HMODULE module = NULL;
    GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
        reinterpret_cast<LPCWSTR>(&LT_Start), &module);
    return module;
}

class EngineApplication : public TApp {
    std::string windowClass;
public:
    EngineApplication() : TApp(EngineModule(), const_cast<char *>(""), SW_HIDE) {
        windowClass = "LanTrans.Engine." + std::to_string(GetCurrentProcessId());
    }
    ~EngineApplication() {
        delete mainWnd;
        mainWnd = NULL;
        UnregisterClassA(windowClass.c_str(), hInstance);
        UnregisterClassW(defaultClassW, hInstance);
        delete hash;
        hash = NULL;
        delete [] defaultClass;
        free(const_cast<WCHAR *>(defaultClassW));
        tapp = NULL;
    }
    void InitWindow() override {
        MsgMng::WSockStartup();
        TLoadLibraryExW(L"riched20.dll", TLT_SYSDIR);
        TLoadLibraryExW(L"msftedit.dll", TLT_SYSDIR);
        if (!TRegisterClassU8(windowClass.c_str(), CS_DBLCLKS, NULL, LoadCursor(NULL, IDC_ARROW),
            (HBRUSH)GetStockObject(WHITE_BRUSH))) throw std::runtime_error("Cannot register engine window.");
        TMainWin::Param parameters;
        parameters.portNo = listenPort;
        mainWnd = new TMainWin(&parameters);
        if (!static_cast<TMainWin *>(mainWnd)->CreateU8(windowClass.c_str())) throw std::runtime_error("Cannot initialize engine window.");
        engineWindow = mainWnd->hWnd;
        SetEvent(initialized);
    }
    BOOL PreProcMsg(MSG *message) override {
        if (mainWnd && static_cast<TMainWin *>(mainWnd)->PreProcMsgFilter(message)) return TRUE;
        return TApp::PreProcMsg(message);
    }
};

unsigned __stdcall RunEngine(void *) {
    CoInitializeEx(NULL, COINIT_APARTMENTTHREADED);
    try {
        EngineApplication application;
        application.Run();
    } catch (const std::exception &failure) {
        startupError = failure.what();
    } catch (...) {
        startupError = "Native engine initialization failed.";
    }
    engineWindow = NULL;
    EngineService::Reset();
    MsgMng::WSockCleanup();
    CoUninitialize();
    SetEvent(initialized);
    return 0;
}

char *Result(const std::string &value) {
    char *buffer = static_cast<char *>(CoTaskMemAlloc(value.size() + 1));
    if (buffer) memcpy(buffer, value.c_str(), value.size() + 1);
    return buffer;
}

char *Failure(const char *message) {
    std::string escaped;
    for (const char *cursor = message; *cursor; cursor++) {
        switch (*cursor) {
        case '&': escaped += "&amp;"; break;
        case '<': escaped += "&lt;"; break;
        case '"': escaped += "&quot;"; break;
        default: escaped += *cursor;
        }
    }
    return Result("<result ok=\"0\" error=\"" + escaped + "\"/>");
}

std::string Utf8(const wchar_t *value) {
    if (!value) return "";
    size_t length = wcsnlen(value, 1024 * 1024);
    if (length >= 1024 * 1024) throw std::invalid_argument("Argument is too long.");
    int bytes = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, value, (int)length, NULL, 0, NULL, NULL);
    if (!bytes && length) throw std::invalid_argument("Invalid UTF-16 argument.");
    std::string output(bytes, '\0');
    if (bytes) WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, value, (int)length, &output[0], bytes, NULL, NULL);
    return output;
}

template<typename Operation> char *Boundary(Operation operation) noexcept {
    try {
        std::lock_guard<std::mutex> guard(apiMutex);
        return operation();
    } catch (const std::exception &failure) { return Failure(failure.what()); }
    catch (...) { return Failure("Native API failed."); }
}

char *Invoke(EngineOperation operation, std::vector<std::string> arguments = {}) {
    if (!worker || WaitForSingleObject(worker, 0) == WAIT_OBJECT_0 || !engineWindow) return Failure("Engine is not running.");
    EngineRequest request = { operation, std::move(arguments), "" };
    SendMessage(engineWindow, OperationMessage, 0, reinterpret_cast<LPARAM>(&request));
    if (request.output.empty()) return Failure("Engine did not complete the operation.");
    return Result(request.output);
}

void ReleaseWorker() {
    CloseHandle(worker);
    worker = NULL;
    CloseHandle(initialized);
    initialized = NULL;
}
}

char * __cdecl LT_Start(int port) {
    return Boundary([&]() -> char * {
        if (port < 1 || port > 65535) return Failure("Port must be between 1 and 65535.");
        if (worker) return Failure("Engine already started; stop it before restarting.");
        listenPort = port;
        startupError.clear();
        initialized = CreateEvent(NULL, TRUE, FALSE, NULL);
        if (!initialized) return Failure("Cannot create engine startup event.");
        worker = reinterpret_cast<HANDLE>(_beginthreadex(NULL, 0, RunEngine, NULL, 0, NULL));
        if (!worker) { CloseHandle(initialized); initialized = NULL; return Failure("Cannot create engine thread."); }
        WaitForSingleObject(initialized, INFINITE);
        if (!startupError.empty() || !engineWindow) {
            WaitForSingleObject(worker, INFINITE);
            ReleaseWorker();
            return Failure(startupError.empty() ? "Engine stopped during startup." : startupError.c_str());
        }
        return Result("<result ok=\"1\" api=\"4\" pid=\"" + std::to_string(GetCurrentProcessId()) + "\" port=\"" + std::to_string(port) + "\"/>");
    });
}
char * __cdecl LT_Stop() {
    return Boundary([]() -> char * {
        if (!worker) return Result("<result ok=\"1\"/>");
        if (engineWindow) PostMessage(engineWindow, WM_CLOSE, 0, 0);
        WaitForSingleObject(worker, INFINITE);
        ReleaseWorker();
        return Result("<result ok=\"1\"/>");
    });
}
char * __cdecl LT_GetSnapshot() { return Boundary([] { return Invoke(EngineOperation::Snapshot); }); }
char * __cdecl LT_Refresh() { return Boundary([] { return Invoke(EngineOperation::Refresh); }); }
char * __cdecl LT_SetVisible(uint32_t visible) {
    return Boundary([&] { return visible <= 1 ? Invoke(EngineOperation::Visibility, { std::to_string(visible) }) : Failure("Invalid visibility value."); });
}
char * __cdecl LT_Discover(const wchar_t *address, int port) { return Boundary([&] { return Invoke(EngineOperation::Discover, { Utf8(address), std::to_string(port) }); }); }
char * __cdecl LT_SetProfile(const wchar_t *name) { return Boundary([&] { return Invoke(EngineOperation::Profile, { Utf8(name) }); }); }
char * __cdecl LT_SetPrintPolicy(const wchar_t *policy) { return Boundary([&] { return Invoke(EngineOperation::PrintPolicy, { Utf8(policy) }); }); }
char * __cdecl LT_ReleaseControls(const wchar_t *ids) { return Boundary([&] { return Invoke(EngineOperation::ReleaseControls, { Utf8(ids) }); }); }
char * __cdecl LT_SendControl(const wchar_t *peerId, const wchar_t *payload, const wchar_t *imagePath) {
    return Boundary([&] { return Invoke(EngineOperation::Control, { Utf8(peerId), Utf8(payload), "0", Utf8(imagePath) }); });
}
char * __cdecl LT_ReceiveFiles(const wchar_t *messageId, const wchar_t *directory) { return Boundary([&] { return Invoke(EngineOperation::Receive, { Utf8(messageId), Utf8(directory) }); }); }
char * __cdecl LT_CancelTransfer(const wchar_t *messageId) { return Boundary([&] { return Invoke(EngineOperation::Cancel, { Utf8(messageId) }); }); }
char * __cdecl LT_SendImage(const wchar_t *peerId, const wchar_t *path) {
    return Boundary([&] { return Invoke(EngineOperation::SendImage, { Utf8(peerId), "", "0", Utf8(path) }); });
}
static int64 AttachmentBytes(const std::string &path) {
    WIN32_FIND_DATA_U8 data = {};
    if (!GetFileInfomationU8(path.c_str(), &data)) throw std::runtime_error("无法统计附件，请检查路径和访问权限。");
    if (data.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) throw std::runtime_error("附件含链接目录或重解析点，请选择实际文件目录。");
    if (!(data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)) return ((int64)data.nFileSizeHigh << 32) | data.nFileSizeLow;
    HANDLE search=FindFirstFileU8((path+"\\*").c_str(), &data);
    if(search==INVALID_HANDLE_VALUE) { if(GetLastError()==ERROR_FILE_NOT_FOUND)return 0;throw std::runtime_error("无法读取附件目录。"); }
    int64 total=0; DWORD error=0;
    try { do { if(strcmp(data.cFileName,".") && strcmp(data.cFileName,"..")) total+=AttachmentBytes(path+"\\"+data.cFileName); } while(FindNextFileU8(search,&data)); error=GetLastError(); } catch(...) {FindClose(search);throw;}
    FindClose(search); if(error!=ERROR_NO_MORE_FILES)throw std::runtime_error("目录统计未完成。"); return total;
}
char * __cdecl LT_SendMessage(const wchar_t *peerId, const wchar_t *body, const wchar_t *const *paths, int pathCount) {
    return Boundary([&]() -> char * {
        if (pathCount < 0 || pathCount > 100 || (pathCount && !paths)) return Failure("Invalid attachment list.");
        std::vector<std::string> arguments = { Utf8(peerId), Utf8(body), "0" };
        arguments[2].clear(); for (int index = 0; index < pathCount; index++) { auto path=Utf8(paths[index]); arguments[2]+=std::to_string(AttachmentBytes(path))+" "; arguments.push_back(path); }
        return Invoke(EngineOperation::Send, std::move(arguments));
    });
}
void __cdecl LT_Free(void *value) { CoTaskMemFree(value); }
