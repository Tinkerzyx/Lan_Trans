// TEST ONLY. Real ShareInfo encode/decode, synthetic metadata, no file I/O/network.
struct FileReferenceItem {const char *path;const char *name;int64 size;UINT attr;};
static void fileOfferReference(bool generate,const char *path) {
    const FileReferenceItem items[]={
        {"C:\\fixture\\empty.txt","empty.txt",0,IPMSG_FILE_REGULAR},
        {u8"C:\\fixture\\资料 👋.txt",u8"资料 👋.txt",17,IPMSG_FILE_REGULAR},
        {"C:\\fixture\\large.bin","large.bin",0x100000001LL,IPMSG_FILE_REGULAR},
        {u8"C:\\fixture\\图片.png",u8"图片.png",68,IPMSG_FILE_REGULAR|0x01000000},
        {u8"C:\\fixture\\目录",u8"目录",17,IPMSG_FILE_DIR}
    };
    const char *names[]={"empty","unicode","large64","image","directory","multiple"};
    Fields reference=generate?Fields{}:load(path);std::ofstream output;
    if(generate){output.open(path,std::ios::binary);require(bool(output),"Open file metadata output");output<<"# Actual Windows ShareInfo encoder/parser; synthetic metadata, random file IDs, NOT a capture/transfer\n";}
    for(int scenario=0;scenario<6;++scenario) {
        const std::string prefix=std::string(names[scenario])+".";
        const int count=scenario==5?2:1;
        if(generate) {
            ShareInfo share(0x1234ab);share.fileInfo=static_cast<FileInfo **>(calloc(count,sizeof(FileInfo *)));
            require(share.fileInfo!=nullptr,"Allocate reference items");
            for(int i=0;i<count;++i){const auto &item=items[scenario==5?i:scenario];
                auto f=new FileInfo;share.fileInfo[share.fileCnt++]=f;f->SetFname(item.path);f->SetSize(item.size);f->SetMtime(1700000000);f->SetAttr(item.attr);
            }
            char legacy[32768]={};int length=0;IPDictList list;
            require(share.EncodeMsg(legacy,sizeof(legacy),&list,&length)!=FALSE,"Actual ShareInfo::EncodeMsg failed");
            require(list.size()==static_cast<size_t>(count),"Reference list count");
            IPDict frame;frame.put_int("VER",3);frame.put_int("PKT",0x1234ab);frame.put_str("UID",("LT3-"+std::string(64,'a')).c_str());frame.put_str("HID","FILE-REFERENCE");frame.put_int("CMD",IPMSG_SENDMSG);frame.put_int("FLG",0x1e00100);frame.put_str("BODY","file-reference");frame.put_dict_list(IPMSG_FILE_KEY,list);
            emit(output,prefix+"legacy",Bytes(reinterpret_cast<BYTE *>(legacy),reinterpret_cast<BYTE *>(legacy)+strlen(legacy)));
            emit(output,prefix+"ipdict",pack(frame));
        } else {
            const auto d=parse(reference.at(prefix+"ipdict"));ShareInfo modern(d);
            auto legacy=reference.at(prefix+"legacy");legacy.push_back(0);ShareInfo old(reinterpret_cast<char *>(legacy.data()));
            require(modern.fileCnt==count && old.fileCnt==count,"Actual file decoders count differs");
            for(int i=0;i<count;++i){const auto &item=items[scenario==5?i:scenario];const auto f=modern.fileInfo[i],g=old.fileInfo[i];
                require(!strcmp(f->Fname(),item.name)&&!strcmp(g->Fname(),item.name),"Actual file decoders filename differs");
                require(f->Size()==item.size&&g->Size()==item.size&&f->Attr()==item.attr&&g->Attr()==item.attr,"Actual file decoders metadata differs");
                require(f->Mtime()==1700000000&&g->Mtime()==1700000000&&f->Id()==g->Id()&&f->Id()>=0,"Actual file decoders id/time differs");
                if(i)require(f->Id()==modern.fileInfo[i-1]->Id()+1,"Consecutive random file IDs");
            }
        }
    }
    if(generate){output.flush();require(bool(output),"Write file reference failed");}
    std::cout<<"PASS 6 actual Windows file-offer metadata references: v1/IPDict, UTF8, empty, 64-bit size, image intent, directory, multiple\n";
}
