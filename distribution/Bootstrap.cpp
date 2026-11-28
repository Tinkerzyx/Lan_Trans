#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <urlmon.h>
#include <wincrypt.h>
#include <string>
#include <vector>
#include <cwchar>

#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "urlmon.lib")
#pragma comment(lib, "advapi32.lib")

static const wchar_t* runtimeUrl = L"https://download.microsoft.com/download/f/3/a/f3a6af84-da23-40a5-8d1c-49cc10c8e76f/NDP48-x86-x64-AllOS-ENU.exe";
static const wchar_t* runtimeHash = L"0a3a390c47e639d0f7fc65b21195fee6b7f65b066f80f70c60fab191d14b7e40";
static void Message(const wchar_t* text, UINT kind = MB_ICONINFORMATION) { MessageBoxW(NULL, text, L"LanTrans 安装程序", MB_OK | kind); }
static bool FrameworkReady() {
    HKEY key = NULL; DWORD release = 0, size = sizeof(release), type = 0;
    if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, L"SOFTWARE\\Microsoft\\NET Framework Setup\\NDP\\v4\\Full", 0, KEY_READ | KEY_WOW64_64KEY, &key) != ERROR_SUCCESS) return false;
    LONG result = RegQueryValueExW(key, L"Release", NULL, &type, reinterpret_cast<BYTE*>(&release), &size); RegCloseKey(key);
    return result == ERROR_SUCCESS && type == REG_DWORD && release >= 528040;
}
static bool Supported() {
    OSVERSIONINFOEXW os = {}; os.dwOSVersionInfoSize = sizeof(os);
#pragma warning(push)
#pragma warning(disable:4996)
    bool valid = GetVersionExW(reinterpret_cast<OSVERSIONINFOW*>(&os)) != FALSE;
#pragma warning(pop)
    return valid && (os.dwMajorVersion > 6 || (os.dwMajorVersion == 6 && (os.dwMinorVersion > 1 || (os.dwMinorVersion == 1 && os.wServicePackMajor >= 1))));
}
static bool SaveResource(int id, const std::wstring& path) {
    HRSRC resource = FindResourceW(NULL, MAKEINTRESOURCEW(id), RT_RCDATA);
    HGLOBAL loaded = resource ? LoadResource(NULL, resource) : NULL;
    DWORD size = resource ? SizeofResource(NULL, resource) : 0;
    const BYTE* bytes = loaded ? static_cast<const BYTE*>(LockResource(loaded)) : NULL;
    if (!bytes || !size) return false;
    HANDLE file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, NULL, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, NULL);
    if (file == INVALID_HANDLE_VALUE) return false;
    DWORD written = 0; bool ok = WriteFile(file, bytes, size, &written, NULL) && written == size;
    CloseHandle(file); if (!ok) DeleteFileW(path.c_str()); return ok;
}
static bool VerifyRuntime(const std::wstring& path) {
    HCRYPTPROV provider = 0; HCRYPTHASH hash = 0;
    HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
    if (file == INVALID_HANDLE_VALUE) return false;
    bool ok = CryptAcquireContextW(&provider, NULL, NULL, PROV_RSA_AES, CRYPT_VERIFYCONTEXT) && CryptCreateHash(provider, CALG_SHA_256, 0, 0, &hash);
    BYTE buffer[65536]; DWORD count = 0;
    while (ok) { if (!ReadFile(file, buffer, sizeof(buffer), &count, NULL)) { ok = false; break; } if (!count) break; ok = CryptHashData(hash, buffer, count, 0) != FALSE; }
    BYTE digest[32]; DWORD length = sizeof(digest); if (ok) ok = CryptGetHashParam(hash, HP_HASHVAL, digest, &length, 0) && length == 32;
    wchar_t hex[65] = {}; if (ok) for (int i = 0; i < 32; ++i) swprintf_s(hex + i * 2, 3, L"%02x", digest[i]);
    if (hash) CryptDestroyHash(hash); if (provider) CryptReleaseContext(provider, 0); CloseHandle(file);
    return ok && wcscmp(hex, runtimeHash) == 0;
}
static bool Run(const std::wstring& path, const wchar_t* arguments, bool elevate, DWORD& code) {
    SHELLEXECUTEINFOW info = {}; info.cbSize = sizeof(info); info.fMask = SEE_MASK_NOCLOSEPROCESS | SEE_MASK_FLAG_NO_UI; info.lpVerb = elevate ? L"runas" : L"open"; info.lpFile = path.c_str(); info.lpParameters = arguments; info.nShow = SW_SHOWNORMAL;
    if (!ShellExecuteExW(&info) || !info.hProcess) return false;
    WaitForSingleObject(info.hProcess, INFINITE); bool ok = GetExitCodeProcess(info.hProcess, &code) != FALSE; CloseHandle(info.hProcess); return ok;
}
int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    int argc = 0; LPWSTR* argv = CommandLineToArgvW(GetCommandLineW(), &argc);
    bool verifyBundle = argv && argc == 2 && wcscmp(argv[1], L"--verify-bundle") == 0;
    if (argv) LocalFree(argv);
    wchar_t base[MAX_PATH], unique[MAX_PATH];
    if (!GetTempPathW(MAX_PATH, base) || !GetTempFileNameW(base, L"LTx", 0, unique)) { Message(L"无法创建临时目录。", MB_ICONERROR); return 1; }
    DeleteFileW(unique);
    if (!CreateDirectoryW(unique, NULL)) { Message(L"无法创建临时目录。", MB_ICONERROR); return 1; }
    std::wstring directory(unique), runtime = directory + L"\\dotnet48.exe", setup = directory + L"\\LanTransSetup.exe";
    int result = 1;
    do {
        if (!Supported()) { Message(L"需要 Windows 7 SP1 64 位或更新版本。", MB_ICONERROR); break; }
        if (verifyBundle) {
            if (!SaveResource(101, setup)) break;
            if (FindResourceW(NULL, MAKEINTRESOURCEW(102), RT_RCDATA) && (!SaveResource(102, runtime) || !VerifyRuntime(runtime))) break;
            result = 0; break;
        }
        if (!FrameworkReady()) {
            if (MessageBoxW(NULL, L"这台电脑缺少 .NET Framework 4.8。安装 LanTrans 前需要先安装微软运行库，可能需要管理员授权。继续？", L"LanTrans 安装程序", MB_OKCANCEL | MB_ICONINFORMATION) != IDOK) break;
            if (FindResourceW(NULL, MAKEINTRESOURCEW(102), RT_RCDATA)) {
                if (!SaveResource(102, runtime)) { Message(L"无法释放内置的微软运行库。", MB_ICONERROR); break; }
            } else {
                Message(L"接下来将从微软官网下载 .NET Framework 4.8（约 115 MB），请保持网络连接。离线电脑请使用离线安装包。");
                if (URLDownloadToFileW(NULL, runtimeUrl, runtime.c_str(), 0, NULL) != S_OK) { Message(L"下载微软运行库失败。请检查网络，或使用 LanTrans 离线安装包。", MB_ICONERROR); break; }
            }
            if (!VerifyRuntime(runtime)) { Message(L"运行库文件校验失败，请重新获取安装包。", MB_ICONERROR); break; }
            DWORD code = 0;
            if (!Run(runtime, L"/passive /norestart", true, code)) { Message(L"无法启动微软运行库安装程序；请允许管理员授权后重试。", MB_ICONERROR); break; }
            if (code == 3010 || code == 1641) { Message(L"运行库已安装，但需要先重启电脑。请重启后重新运行此 LanTrans 安装包。"); result = 0; break; }
            if (code != 0 || !FrameworkReady()) { wchar_t error[512]; swprintf_s(error, L".NET Framework 安装未完成（错误代码 %lu）。Win7 需要 SP1，部分系统还需要微软 SHA-2 更新 KB4490628 和 KB4474419。请记录错误代码后重试。", code); Message(error, MB_ICONERROR); break; }
        }
        if (!SaveResource(101, setup)) { Message(L"无法释放 LanTrans 安装文件。", MB_ICONERROR); break; }
        DWORD code = 0; if (!Run(setup, L"", false, code)) { Message(L"无法启动 LanTrans 安装界面。", MB_ICONERROR); break; }
        result = static_cast<int>(code);
    } while (false);
    DeleteFileW(runtime.c_str()); DeleteFileW(setup.c_str()); RemoveDirectoryW(directory.c_str());
    return result;
}
