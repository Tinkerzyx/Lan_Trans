// TEST ONLY: call the linked, unchanged upstream producer and decoder.
int MakeDirHeader(SendFileObj *obj, BOOL find);

class DirectoryDecoderProbe final : public TRecvDlg {
public:
    DirectoryDecoderProbe() : TRecvDlg(nullptr,nullptr,nullptr,nullptr) {
        // No Init/Create, settings, transport or receive-file objects.
        autoSavedSize=0;
        msg.command=IPMSG_UTF8OPT;
    }
    using TRecvDlg::DecodeDirEntry;
};

static void directoryHeaderReference(bool generate,const char *path) {
    struct Item {const char *key;const char *name;uint64 size;DWORD flags;bool find;bool times;UINT type;};
    const Item items[]={
        {"root",u8"目录 资料 👋",0,FILE_ATTRIBUTE_DIRECTORY,true,true,IPMSG_FILE_DIR},
        {"nested",u8"嵌套",0,FILE_ATTRIBUTE_DIRECTORY,true,true,IPMSG_FILE_DIR},
        {"empty-directory",u8"空目录",0,FILE_ATTRIBUTE_DIRECTORY,true,true,IPMSG_FILE_DIR},
        {"regular0","zero.bin",0,FILE_ATTRIBUTE_NORMAL,true,true,IPMSG_FILE_REGULAR},
        {"regular17",u8"中文 文件.bin",17,FILE_ATTRIBUTE_NORMAL,true,true,IPMSG_FILE_REGULAR},
        {"retparent",".",0,0,false,false,IPMSG_FILE_RETPARENT},
        {"retparent-times",".",0,0,false,true,IPMSG_FILE_RETPARENT},
        {"large64","large.bin",UINT64_C(0x100000001),FILE_ATTRIBUTE_NORMAL,true,true,IPMSG_FILE_REGULAR}
    };
    Fields stored=generate?Fields{}:load(path);std::ofstream output;
    if(generate){output.open(path,std::ios::binary);require(bool(output),"Open directory output");
        output<<"# Actual Windows MakeDirHeader + TRecvDlg::DecodeDirEntry; synthetic metadata; HEADER-ONLY, NOT SendDirFile/capture/tree transfer\n";}
    DirectoryDecoderProbe decoder;
    for(const auto &item:items){
        SendFileObj obj;
        obj.command=IPMSG_UTF8OPT;
        obj.fdata={};
        obj.fdata.dwFileAttributes=item.flags;
        obj.fdata.nFileSizeHigh=DWORD(item.size>>32);
        obj.fdata.nFileSizeLow=DWORD(item.size);
        strncpyz(obj.fdata.cFileName,item.name,sizeof(obj.fdata.cFileName));
        if(item.times){UnixTime2FileTime(1700000000,&obj.fdata.ftLastWriteTime);
            UnixTime2FileTime(1699999999,&obj.fdata.ftCreationTime);}
        const int length=MakeDirHeader(&obj,item.find?TRUE:FALSE);
        require(length>=11&&length<int(sizeof(obj.header)),"Directory header length range");
        require(size_t(length)==strlen(obj.header)&&obj.header[4]==':',"Directory header boundary");
        const std::string prefix(obj.header,4);
        require(strtoul(prefix.c_str(),nullptr,16)==unsigned(length),"Self-inclusive four-hex byte length");
        Bytes bytes(reinterpret_cast<BYTE *>(obj.header),reinterpret_cast<BYTE *>(obj.header)+length);
        const std::string key=std::string(item.key)+".header";
        if(generate)emit(output,key,bytes);
        else require(stored.at(key)==bytes,"Fixed original directory header differs");
        auto decoded=bytes;decoded.push_back(0);FileInfo info;char name[MAX_PATH_U8]={};
        require(decoder.DecodeDirEntry(reinterpret_cast<char *>(decoded.data()),&info,name),"Original DecodeDirEntry failed");
        require(!strcmp(name,item.name)&&!strcmp(info.Fname(),item.name),"Original directory name differs");
        require(uint64(info.Size())==item.size&&info.Attr()==item.type,"Original directory size/type differs");
        if(item.times)require(info.Mtime()==1700000000&&info.Crtime()==1699999999,"Original directory times differ");
        require(!decoder.hWnd,"Directory reference must not create a dialog");
    }
    // Separate illustrative body bytes: not a constructed tree or a transfer.
    const std::string body="directory fixture";Bytes payload(body.begin(),body.end());
    if(generate)emit(output,"regular17.body-example",payload);
    else {require(stored.size()==9,"Unexpected directory fixture fields");
        require(stored.at("regular17.body-example")==payload,"Directory body example differs");}
    if(generate){output.flush();require(bool(output),"Write directory output failed");}
    std::cout<<"PASS 8 actual Windows directory headers and original decoder: UTF8, types 1/2/3, 0/17, 4GiB+1 metadata, self-inclusive lengths; HEADER-ONLY, no tree stream/network/windows\n";
}
