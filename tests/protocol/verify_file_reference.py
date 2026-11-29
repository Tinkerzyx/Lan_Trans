"""Independent parsing of actual Windows file metadata; not a transfer test."""
import sys
from pathlib import Path
from verify_crypto_reference import load, parse


def file_list(raw):
    result=[]
    while raw:
        colon=raw.index(b':');n=int(raw[:colon],16);raw=raw[colon+1:]
        assert 0<n<=len(raw)
        content,raw=raw[:n],raw[n:]
        # Dict-list elements are bare dictionaries, not full IP2 frames.
        result.append(dict(parse(b'IP2:'+format(len(content),'x').encode()+b':'+content+b':Z')))
        if raw:
            assert raw[:1]==b':'
            raw=raw[1:];assert raw
    return result


def main(path):
    fixtures=load(path)
    items=[('empty.txt',0,1),('资料 👋.txt',17,1),('large.bin',0x100000001,1),('图片.png',68,0x1000001),('目录',17,2)]
    names=('empty','unicode','large64','image','directory','multiple')
    for i,name in enumerate(names):
        expected=items[:2] if name=='multiple' else [items[i]]
        d=dict(parse(fixtures[name+'.ipdict']))
        assert int(d[b'VER'],16)==3 and int(d[b'PKT'],16)==0x1234ab and int(d[b'FLG'],16)&0x200000
        files=file_list(d[b'FILE'])
        legacy=fixtures[name+'.legacy'].split(b'\x07')
        assert legacy.pop()==b'' and len(legacy)==len(files)==len(expected)
        for j,(f,old,(filename,size,attr)) in enumerate(zip(files,legacy,expected)):
            fields=old.decode('utf-8').split(':')
            assert list(f)==[b'FI',b'FN',b'FS',b'MT',b'FA']
            assert f[b'FN'].decode()==filename==fields[1]
            assert int(f[b'FI'],16)==int(fields[0],10) and 0<=int(fields[0],10)<=0x3fffffff+j
            assert int(f[b'FS'],16)==int(fields[2],16)==size
            assert int(f[b'MT'],16)==int(fields[3],16)==1700000000
            assert int(f[b'FA'],16)==int(fields[4],16)==attr
            if j:assert int(f[b'FI'],16)==int(files[j-1][b'FI'],16)+1
    print('PASS independent file-offer parsing: 6 real Windows metadata scenarios; decimal v1 IDs/hex IPDict integers and 64-bit sizes')


if __name__=='__main__':main(Path(sys.argv[1]))
