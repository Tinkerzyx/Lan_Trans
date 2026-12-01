// TEST ONLY: invokes the unmodified production MsgMng methods with public test keys.
#include "../../upstream/ipmsg-master/src/ipmsg.h"
#include "../../upstream/ipmsg-master/src/aes.h"
#include <fstream>
#include <map>
#include <string>
#include <vector>
#include <stdexcept>
#include <iostream>
#include <algorithm>

bool CheckVerifyIPDict(HCRYPTPROV, const IPDict *, PubKey *);
using Bytes = std::vector<BYTE>;
using Fields = std::map<std::string, Bytes>;
class ReferenceApp : public TApp {
public:
    ReferenceApp():TApp(GetModuleHandleW(nullptr),const_cast<char *>(""),SW_HIDE){}
    void InitWindow() override { throw std::runtime_error("Reference tool must never create a window"); }
};
static void require(bool ok, const char *why) { if (!ok) throw std::runtime_error(why); }
static Fields load(const char *path) {
    std::ifstream file(path); require(bool(file), "Cannot open reference input");
    Fields fields; std::string name, hex, line;
    while (std::getline(file, line)) {
        if (line.empty() || line[0]=='#') continue;
        size_t space=line.find(' '); require(space!=std::string::npos, "Invalid fixture line");
        name=line.substr(0,space); hex=line.substr(space+1); if (!hex.empty() && hex.back()=='\r') hex.pop_back();
        require(hex.size()%2==0, "Invalid fixture hex"); Bytes bytes;
        auto digit=[](char c)->int { if(c>='0'&&c<='9')return c-'0'; if(c>='a'&&c<='f')return c-'a'+10; throw std::runtime_error("Invalid hex digit"); };
        for(size_t i=0;i<hex.size();i+=2) bytes.push_back(BYTE(digit(hex[i])*16+digit(hex[i+1])));
        require(fields.emplace(name,bytes).second,"Duplicate fixture field");
    }
    return fields;
}
static void emit(std::ostream &file,const std::string &name,const Bytes &bytes) {
    file<<name<<' '; for(BYTE b:bytes)file<<"0123456789abcdef"[b>>4]<<"0123456789abcdef"[b&15]; file<<'\n';
}
static Bytes pack(const IPDict &dict) {
    Bytes bytes(dict.pack_size()); const size_t n=dict.pack(bytes.data(),bytes.size());
    require(n>0,"Reference pack failed");bytes.resize(n);return bytes;
}
static IPDict parse(const Bytes &bytes) {
    IPDict d;require(d.unpack(bytes.data(),bytes.size())==bytes.size(),"Reference parse failed");return d;
}
static Bytes value(const IPDict &dict,const char *name) {
    DynBuf b;require(dict.get_bytes(name,&b),"Missing binary field");return Bytes(b.Buf(),b.Buf()+b.UsedSize());
}
struct Context {
    Cfg cfg;
    Context(const Bytes &blob):cfg(Addr("127.0.0.1"),0) {
        cfg.IPv6Mode=0;cfg.NoTcp=TRUE;
        auto &p=cfg.priv[KEY_2048];
        require(CryptAcquireContextW(&p.hCsp,nullptr,nullptr,PROV_RSA_AES,CRYPT_VERIFYCONTEXT)!=0,"Acquire test crypto context");
        p.hPubCsp=p.hCsp;
        require(CryptImportKey(p.hCsp,blob.data(),DWORD(blob.size()),0,0,&p.hKey)!=0,"Import PUBLIC TEST private key");
        DWORD n=0;require(CryptExportKey(p.hKey,0,PUBLICKEYBLOB,0,nullptr,&n)!=0,"Export public key length");
        Bytes pub(n);require(CryptExportKey(p.hKey,0,PUBLICKEYBLOB,0,pub.data(),&n)!=0,"Export public key");
        cfg.pub[KEY_2048].SetByBlob(pub.data(),IPMSG_RSA_2048|IPMSG_AES_256|IPMSG_IPDICT_CTR|IPMSG_SIGN_SHA256);
    }
    ~Context(){auto &p=cfg.priv[KEY_2048];if(p.hKey)CryptDestroyKey(p.hKey);if(p.hCsp)CryptReleaseContext(p.hCsp,0);p.hKey=0;p.hCsp=0;p.hPubCsp=0;}
};
static IPDict message(bool rich) {
    IPDict d;d.put_int("VER",3);d.put_int("PKT",rich?0x12345678:1);
    d.put_str("UID",("LT3-"+std::string(64,'a')).c_str());d.put_str("HID","CRYPTO-REFERENCE");
    d.put_int("CMD",IPMSG_SENDMSG);d.put_int("FLG",IPMSG_SENDCHECKOPT|IPMSG_UTF8OPT);
    d.put_str("BODY",rich?u8"中文加密消息 👋:第一行\n第二行":"");
    if(rich) { const BYTE data[]={0,0xff,':',0,'Z',0x80};d.put_bytes("TESTBIN",data,sizeof(data)); }
    return d;
}
static Bytes unwrap(Context &recipient,const IPDict &envelope) {
    Bytes key=value(envelope,"EK");std::reverse(key.begin(),key.end());DWORD n=DWORD(key.size());
    require(CryptDecrypt(recipient.cfg.priv[KEY_2048].hKey,0,TRUE,0,key.data(),&n)!=0,"Reference RSA unwrap");
    key.resize(n);require(n==32,"Reference session key length");return key;
}
#include "FileOfferReference.h"
#include "ReceiveRequestCapacity.h"
#include "CapabilityReference.h"
#include "DirectoryHeaderReference.h"
int main(int argc,char **argv) {
    try {
        require(argc==4,"Usage: ExportCrypto generate|verify keys.txt vectors.txt");
        if(std::string(argv[1])=="directory-generate"||std::string(argv[1])=="directory-verify") {
            ReferenceApp app;directoryHeaderReference(std::string(argv[1])=="directory-generate",argv[3]);return 0;
        }
        if(std::string(argv[1])=="file-capabilities") {
            ReferenceApp app; capabilityReference(load(argv[2]),argv[3]); return 0;
        }
        if(std::string(argv[1])=="receive-capacity") {
            ReferenceApp app;
            receiveRequestCapacity(load(argv[2]));
            return 0;
        }
        if(std::string(argv[1])=="files-generate"||std::string(argv[1])=="files-verify"){
            ReferenceApp app;fileOfferReference(std::string(argv[1])=="files-generate",argv[3]);return 0;
        }
        const bool fullCapabilities=std::string(argv[1])=="capabilities";
        const bool generate=std::string(argv[1])=="generate" || fullCapabilities;
        require(generate||std::string(argv[1])=="verify","Invalid mode");
        // Framework initialization only; never Run(), load settings, or create a main window.
        ReferenceApp app;
        Fields keys=load(argv[2]);Context sender(keys.at("sender.private_blob")),recipient(keys.at("recipient.private_blob"));
        Fields reference=generate?Fields{}:load(argv[3]);
        if(fullCapabilities) {
            // The successful modern SetupRSAKey branches, including KEY_1024's
            // contribution to GetCapa(). Only the existing public TEST keys are used.
            for(auto *context:{&sender,&recipient}) {
                context->cfg.pub[KEY_1024].SetCapa(IPMSG_RSA_1024|IPMSG_BLOWFISH_128|IPMSG_PACKETNO_IV|IPMSG_ENCODE_BASE64);
                context->cfg.pub[KEY_2048].SetCapa(IPMSG_RSA_2048|IPMSG_AES_256|IPMSG_SIGN_SHA1|IPMSG_SIGN_SHA256|IPMSG_PACKETNO_IV|IPMSG_NOENC_FILEBODY|IPMSG_ENCODE_BASE64);
            }
        } else if(!generate) {
            for(bool reverse:{false,true}) {
                auto model=parse(reference.at(std::string(reverse?"recipient-":"sender-")+"empty.covered"));
                int64 capabilities=0;require(model.get_int("EC",&capabilities)&&capabilities>=0&&capabilities<=0x7fffffff,"Invalid reference EC");
                (reverse?recipient:sender).cfg.pub[KEY_2048].SetCapa(static_cast<int>(capabilities));
            }
        }
        struct SocketCleanup { ~SocketCleanup(){MsgMng::WSockCleanup();} } cleanup;
        MsgMng a(Addr("127.0.0.1"),0,&sender.cfg),b(Addr("127.0.0.1"),0,&recipient.cfg);
        require(a.GetStatus()&&b.GetStatus(),"Initialize loopback-only reference contexts");
        std::ofstream file;if(generate){file.open(argv[3],std::ios::binary);require(bool(file),"Open output");file<<"# Synthetic public TEST keys; actual Windows MsgMng signing/encryption reference, NOT a capture\n";}
        auto record=[&](const std::string &name,const Bytes &bytes){if(generate)emit(file,name,bytes);else require(reference.at(name)==bytes,"Fixed reference bytes changed");};
        for(bool reverse:{false,true}) for(bool rich:{false,true}) {
            auto &signing=reverse?b:a;auto &receiving=reverse?a:b;
            auto &source=reverse?recipient:sender;auto &destination=reverse?sender:recipient;
            const std::string prefix=std::string(reverse?"recipient-":"sender-")+(rich?"utf8-binary.":"empty.");
            auto plain=message(rich);record(prefix+"unsigned",pack(plain));
            require(signing.SignIPDict(&plain),"Actual SignIPDict failed");record(prefix+"signed",pack(plain));
            auto covered=parse(pack(plain));covered.del_key("SIGN");record(prefix+"covered",pack(covered));
            require(CheckVerifyIPDict(source.cfg.priv[KEY_2048].hPubCsp,&plain,&source.cfg.pub[KEY_2048]),"Actual signature verification failed");
            IPDict envelope;
            if(generate) {require(signing.EncIPDict(&plain,&destination.cfg.pub[KEY_2048],&envelope),"Actual EncIPDict failed");record(prefix+"envelope",pack(envelope));}
            else envelope=parse(reference.at(prefix+"envelope"));
            auto key=unwrap(destination,envelope);record(prefix+"session_key",key);record(prefix+"iv",value(envelope,"EI"));
            IPDict decoded;require(receiving.DecIPDict(&envelope,&decoded),"Actual DecIPDict rejected stored reference");
            require(pack(decoded)==pack(plain),"Decrypted signed frame differs");
            if(!generate) {
                IPDict fresh,roundtrip;
                require(signing.EncIPDict(&plain,&destination.cfg.pub[KEY_2048],&fresh),"Actual fresh EncIPDict failed");
                require(receiving.DecIPDict(&fresh,&roundtrip)&&pack(roundtrip)==pack(plain),"Fresh actual engine encryption round trip failed");
            }
            auto tampered=parse(pack(decoded));tampered.put_str("BODY","tampered");
            require(!CheckVerifyIPDict(source.cfg.priv[KEY_2048].hPubCsp,&tampered,&source.cfg.pub[KEY_2048]),"Tampered signature accepted");
        }
        // Deterministic primitive vectors include partial blocks and counter carry.
        Bytes key(32),iv(16,0xff);for(size_t i=0;i<key.size();++i)key[i]=BYTE(i);iv[0]=0x12;
        record("ctr.key",key);record("ctr.iv",iv);
        for(size_t n:{size_t(1),size_t(15),size_t(16),size_t(17),size_t(31),size_t(32),size_t(257)}) {
            Bytes input(n),out(n),chunks(n);for(size_t i=0;i<n;++i)input[i]=BYTE(i);
            AES aes(key.data(),32,iv.data());require(aes.EncryptCTR(input.data(),out.data(),n)==n,"CTR encrypt length");
            AES fragmented(key.data(),32,iv.data());for(size_t i=0;i<n;++i)fragmented.EncryptCTR(input.data()+i,chunks.data()+i,1);
            require(chunks==out,"CTR fragmented reference mismatch");record("ctr."+std::to_string(n),out);
        }
        if(generate){file.flush();require(bool(file),"Write output failed");}
        std::cout<<"PASS actual Windows SignIPDict/CheckVerifyIPDict/EncIPDict/DecIPDict, tamper rejection and 7 CTR vectors\n";
        return 0;
    }catch(const std::exception &e){std::cerr<<"FAIL crypto reference: "<<e.what()<<'\n';return 1;}
}
