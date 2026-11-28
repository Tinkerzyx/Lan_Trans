#include "../win7/UpdateContract.h"
#include <windows.h>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>

static std::vector<BYTE> Read(const wchar_t* path) { std::ifstream f(path,std::ios::binary); if(!f) throw std::runtime_error("fixture not readable"); return std::vector<BYTE>((std::istreambuf_iterator<char>(f)),{}); }
int wmain(int argc,wchar_t** argv) {
    if(argc!=4) return 1;
    try {
        auto key=Read(argv[1]); auto raw=Read(argv[2]); std::string xml(raw.begin(),raw.end()); Win7Release release; std::wstring error;
        if(!ParseWin7Release(xml,key,release,error) || !VerifyWin7Payload(argv[3],release,error)) throw std::runtime_error("valid update refused");
        auto bad=xml; auto at=bad.find("lan_LanTrans-Win7-"); if(at==std::string::npos) throw std::runtime_error("fixture url missing"); bad.replace(at,strlen("lan_LanTrans-Win7-"),"lan_other-");
        if(ParseWin7Release(bad,key,release,error)) throw std::runtime_error("untrusted URL accepted");
        bad=xml; at=bad.find("sha256=\""); if(at==std::string::npos) throw std::runtime_error("fixture hash missing"); at+=8; bad[at]=bad[at]=='a'?'b':'a';
        if(ParseWin7Release(bad,key,release,error)) throw std::runtime_error("tampered signature accepted");
        if(ParseWin7Release("<!DOCTYPE lan_release [<!ENTITY x SYSTEM 'file:///C:/Windows/win.ini'>]><lan_release>&x;</lan_release>",key,release,error)) throw std::runtime_error("DTD accepted");
        if(ParseWin7Release(std::string(32769,'a'),key,release,error)) throw std::runtime_error("oversized manifest accepted");
        if(!ParseWin7Release(xml,key,release,error)) throw std::runtime_error("valid manifest rejected"); release.sha256[0]=release.sha256[0]==L'a'?L'b':L'a';
        if(VerifyWin7Payload(argv[3],release,error)) throw std::runtime_error("corrupt payload accepted");
        if(Win7VersionNumber(L"0.1.9")>=Win7VersionNumber(L"0.2.0") || Win7VersionNumber(L"0.1.10")!=-1 || Win7VersionNumber(L"0.01.9")!=-1) throw std::runtime_error("version comparison failed");
        std::cout << "PASS native update RSA-SHA256 signature, URL pinning, version carry, payload digest and XML limits\n"; return 0;
    } catch(const std::exception& e) { std::cerr << "FAIL " << e.what() << "\n"; return 1; }
}
