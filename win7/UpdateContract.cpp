#include "UpdateContract.h"
#include <wincrypt.h>
#include <xmllite.h>
#include <shlwapi.h>
#include <wrl/client.h>
#include <algorithm>
#include <map>
#include <cstdio>
using Microsoft::WRL::ComPtr;
static const wchar_t* origin=L"https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/releases/lan_LanTrans-Win7-";
static std::wstring Get(const std::map<std::wstring,std::wstring>& fields,const wchar_t* name) { auto it=fields.find(name); return it==fields.end()?L"":it->second; }
static std::string Utf8(const std::wstring& text) {
    int size=WideCharToMultiByte(CP_UTF8,0,text.data(),static_cast<int>(text.size()),nullptr,0,nullptr,nullptr); std::string output(size,'\0');
    if(size) WideCharToMultiByte(CP_UTF8,0,text.data(),static_cast<int>(text.size()),&output[0],size,nullptr,nullptr); return output;
}
int Win7VersionNumber(const std::wstring& version) {
    unsigned major=0,minor=0,patch=0; int consumed=0;
    if(swscanf_s(version.c_str(),L"%u.%u.%u%n",&major,&minor,&patch,&consumed)!=3 || consumed!=version.size() || major>65534 || minor>9 || patch>9 || version!=std::to_wstring(major)+L"."+std::to_wstring(minor)+L"."+std::to_wstring(patch)) return -1;
    return static_cast<int>(major*100+minor*10+patch);
}
bool ParseWin7Release(const std::string& xml,const std::vector<BYTE>& publicKey,Win7Release& release,std::wstring& error) {
    if(xml.empty() || xml.size()>32768 || publicKey.empty()) { error=L"更新配置大小无效。"; return false; }
    ComPtr<IStream> stream; stream.Attach(SHCreateMemStream(reinterpret_cast<const BYTE*>(xml.data()),static_cast<UINT>(xml.size())));
    ComPtr<IXmlReader> reader; if(!stream || FAILED(CreateXmlReader(__uuidof(IXmlReader),reinterpret_cast<void**>(reader.GetAddressOf()),nullptr)) || FAILED(reader->SetProperty(XmlReaderProperty_DtdProcessing,DtdProcessing_Prohibit)) || FAILED(reader->SetInput(stream.Get()))) { error=L"无法读取更新配置。"; return false; }
    XmlNodeType type; HRESULT status; std::map<std::wstring,std::wstring> attributes; bool root=false;
    while((status=reader->Read(&type))==S_OK) if(type==XmlNodeType_Element) {
        const wchar_t* name=nullptr; UINT n=0; if(FAILED(reader->GetLocalName(&name,&n)) || root || std::wstring(name,n)!=L"lan_release") { error=L"更新配置格式无效。"; return false; }
        root=true; if(reader->MoveToFirstAttribute()==S_OK) do { const wchar_t *key=nullptr,*value=nullptr; UINT kl=0,vl=0; if(FAILED(reader->GetLocalName(&key,&kl)) || FAILED(reader->GetValue(&value,&vl))) return false; attributes[std::wstring(key,kl)]=std::wstring(value,vl); } while(reader->MoveToNextAttribute()==S_OK); reader->MoveToElement();
    }
    if(status!=S_FALSE || !root || Get(attributes,L"product")!=L"LanTransWin7") { error=L"更新配置格式无效。"; return false; }
    Win7Release parsed; parsed.version=Get(attributes,L"version"); parsed.url=Get(attributes,L"url"); parsed.sha256=Get(attributes,L"sha256"); parsed.signature=Get(attributes,L"signature");
    auto length=Get(attributes,L"length"); wchar_t* end=nullptr; parsed.length=_wcstoui64(length.c_str(),&end,10);
    if(Win7VersionNumber(parsed.version)<0 || parsed.url!=std::wstring(origin)+parsed.version+L".exe" || length.empty() || !end || *end || parsed.length==0 || parsed.length>50ULL*1024*1024 || parsed.sha256.size()!=64 || !std::all_of(parsed.sha256.begin(),parsed.sha256.end(),[](wchar_t c){return (c>=L'0'&&c<=L'9')||(c>=L'a'&&c<=L'f');})) { error=L"更新来源、版本或摘要无效。"; return false; }
    DWORD size=0; if(!CryptStringToBinaryW(parsed.signature.c_str(),static_cast<DWORD>(parsed.signature.size()),CRYPT_STRING_BASE64,nullptr,&size,nullptr,nullptr) || size==0 || size>1024) { error=L"更新签名无效。"; return false; }
    std::vector<BYTE> signature(size); if(!CryptStringToBinaryW(parsed.signature.c_str(),static_cast<DWORD>(parsed.signature.size()),CRYPT_STRING_BASE64,signature.data(),&size,nullptr,nullptr)) return false; signature.resize(size); std::reverse(signature.begin(),signature.end());
    auto canonical=Utf8(L"LanTrans/win7/update/v1\n"+parsed.version+L"\n"+parsed.url+L"\n"+std::to_wstring(parsed.length)+L"\n"+parsed.sha256);
    HCRYPTPROV provider=0; HCRYPTKEY key=0; HCRYPTHASH hash=0;
    bool ok=CryptAcquireContextW(&provider,nullptr,nullptr,PROV_RSA_AES,CRYPT_VERIFYCONTEXT) && CryptImportKey(provider,publicKey.data(),static_cast<DWORD>(publicKey.size()),0,0,&key) && CryptCreateHash(provider,CALG_SHA_256,0,0,&hash) && CryptHashData(hash,reinterpret_cast<const BYTE*>(canonical.data()),static_cast<DWORD>(canonical.size()),0) && CryptVerifySignatureW(hash,signature.data(),static_cast<DWORD>(signature.size()),key,nullptr,0);
    if(hash) CryptDestroyHash(hash); if(key) CryptDestroyKey(key); if(provider) CryptReleaseContext(provider,0);
    if(!ok) { error=L"更新签名校验失败。"; return false; } release=parsed; return true;
}
bool VerifyWin7Payload(const std::wstring& path,const Win7Release& release,std::wstring& error) {
    HANDLE file=CreateFileW(path.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,0,nullptr); if(file==INVALID_HANDLE_VALUE) { error=L"更新文件无法读取。"; return false; }
    LARGE_INTEGER length={}; HCRYPTPROV provider=0; HCRYPTHASH hash=0; bool ok=GetFileSizeEx(file,&length) && length.QuadPart==static_cast<LONGLONG>(release.length) && CryptAcquireContextW(&provider,nullptr,nullptr,PROV_RSA_AES,CRYPT_VERIFYCONTEXT) && CryptCreateHash(provider,CALG_SHA_256,0,0,&hash);
    BYTE buffer[65536],digest[32]; DWORD read=0,size=sizeof(digest);
    while(ok) { if(!ReadFile(file,buffer,sizeof(buffer),&read,nullptr)) { ok=false; break; } if(!read) break; ok=CryptHashData(hash,buffer,read,0)!=FALSE; }
    if(ok) ok=CryptGetHashParam(hash,HP_HASHVAL,digest,&size,0) && size==32;
    wchar_t hex[65]={}; if(ok) for(int i=0;i<32;i++) swprintf_s(hex+i*2,3,L"%02x",digest[i]);
    if(hash) CryptDestroyHash(hash); if(provider) CryptReleaseContext(provider,0); CloseHandle(file);
    if(!ok || release.sha256!=hex) { error=L"更新文件大小或摘要不匹配。"; return false; }
    DWORD ignored=0,versionSize=GetFileVersionInfoSizeW(path.c_str(),&ignored); if(!versionSize || versionSize>1024*1024) { error=L"更新文件缺少版本信息。"; return false; }
    std::vector<BYTE> data(versionSize); VS_FIXEDFILEINFO* info=nullptr; UINT infoSize=0;
    if(!GetFileVersionInfoW(path.c_str(),0,versionSize,data.data()) || !VerQueryValueW(data.data(),L"\\",reinterpret_cast<void**>(&info),&infoSize) || !info || infoSize<sizeof(*info)) { error=L"更新版本信息无效。"; return false; }
    std::wstring version=std::to_wstring(HIWORD(info->dwProductVersionMS))+L"."+std::to_wstring(LOWORD(info->dwProductVersionMS))+L"."+std::to_wstring(HIWORD(info->dwProductVersionLS));
    if(version!=release.version || LOWORD(info->dwProductVersionLS)!=0) { error=L"更新文件版本不一致。"; return false; } return true;
}
