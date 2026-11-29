"""Independent peer/process tests. All keys, identities and storage are synthetic."""
import hashlib
import os
from pathlib import Path
import queue
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'protocol'))
from verify_crypto_reference import pack, parse, open_envelope, Cipher, algorithms, modes
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import hashes

LOCAL='LT3-'+'a'*64
REMOTE='LT3-'+'b'*64
CAPS=0x60700004  # Required suite plus extra Windows-style capability bits.

def port():
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:
        s.bind(('127.0.0.1',0))
        return s.getsockname()[1]

class Harness:
    def __init__(self,binary,root,key=None,duration=15000,report=None,bind_port=None):
        self.key=key or rsa.generate_private_key(public_exponent=65537,key_size=2048)
        self.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
        self.sock.setsockopt(socket.SOL_SOCKET,socket.SO_SNDBUF,131072);self.sock.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,131072)
        self.sock.bind(('127.0.0.1',0));self.sock.settimeout(.1)
        self.target=('127.0.0.1',bind_port or port())
        self.root=root;self.report=Path(report) if report else root.parent/(root.name+'-report.txt')
        self.p=subprocess.Popen([binary,'127.0.0.1',str(duration),str(self.report),str(root),LOCAL,str(self.target[1]),str(self.sock.getsockname()[1])],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
        self.lines=[];self.queue=queue.Queue();self.public=None
        def reader():
            for line in iter(self.p.stdout.readline,b''):
                line=line.decode('utf8');self.lines.append(line);self.queue.put(line)
        self.thread=threading.Thread(target=reader,daemon=True);self.thread.start()
    def line(self,text):
        self.p.stdin.write((text+'\n').encode());self.p.stdin.flush()
    def wait(self,text,timeout=8):
        end=time.monotonic()+timeout
        while time.monotonic()<end:
            if any(text in line for line in self.lines):return
            if self.p.poll() is not None:raise AssertionError('CHAT process ended before expected state: '+text)
            self.pump(.1)
        raise AssertionError('CHAT state timeout: '+text)
    def v1(self,mode,body,identity=REMOTE,sock=None):
        frame=f'1:77:{identity}:Python-Peer:{mode}:'.encode()+body+b'\0'
        (sock or self.sock).sendto(frame,self.target)
    def answer(self):
        p=self.key.public_key().public_numbers();self.v1(0x73,f'{CAPS:X}:{p.e:X}-{p.n:0512X}'.encode())
    def pump(self,timeout=.1):
        end=time.monotonic()+timeout
        while time.monotonic()<end:
            try:frame,source=self.sock.recvfrom(65535)
            except socket.timeout:continue
            assert source==self.target
            if frame.startswith(b'IP2:'):return frame
            fields=frame.split(b':',5)
            if len(fields)!=6:continue
            mode=int(fields[4])&255
            if mode in (1,3):
                assert int(fields[4])&0x02400000==0x02400000
                self.v1(3|0x03c00000,b'Windows-like peer')
            elif mode==0x72:self.answer()
            elif mode==0x73:
                caps,key=fields[5].split(b'\0')[0].split(b':');e,n=key.split(b'-')
                self.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
            elif mode==0x21:return ('receipt',int(fields[5].split(b'\0')[0]))
        return None
    def handshake(self,accept=True):
        self.wait('首次使用信任：')
        if accept:
            self.line('yes');self.wait('READY');self.v1(0x72,b'40500004')
            end=time.monotonic()+5
            while self.public is None and time.monotonic()<end:self.pump()
            assert self.public is not None
        else:self.line('no')
    def seal(self,packet,body,identity=REMOTE,mode=0x20,flags=0x1c00100):
        numbers=self.key.public_key().public_numbers()
        entries=[(b'VER',b'3'),(b'PKT',f'{packet:x}'.encode()),(b'UID',identity.encode()),(b'HID',b'Python-Peer'),(b'CMD',f'{mode:x}'.encode()),(b'FLG',f'{flags:x}'.encode()),(b'BODY',body),(b'DATE',b'65500000'),(b'CVER',b'0.3.4'),(b'GRP',b''),(b'NCK','Windows 对照'.encode()),(b'STAT',b'1c00000'),(b'PUBE',b'10001'),(b'PUBN',numbers.n.to_bytes(256,'big')),(b'EF',b'40000000'),(b'EC',f'{CAPS:x}'.encode())]
        signed=pack(entries+[(b'SIGN',self.key.sign(pack(entries),padding.PKCS1v15(),hashes.SHA256()))])
        session,iv=os.urandom(32),os.urandom(16);enc=Cipher(algorithms.AES(session),modes.CTR(iv)).encryptor()
        return pack([(b'EF',b'500004'),(b'EI',iv),(b'EK',self.public.encrypt(session,padding.PKCS1v15())),(b'EB',enc.update(signed)+enc.finalize())])
    def receive(self,predicate,timeout=6):
        end=time.monotonic()+timeout
        while time.monotonic()<end:
            result=self.pump(.2)
            if result is not None and predicate(result):return result
        raise AssertionError('correlated peer event timed out')
    def stop(self,text='/quit',expected=0):
        if self.p.poll() is None:self.line(text)
        assert self.p.wait(timeout=5)==expected
        self.thread.join(timeout=2);self.sock.close()
        assert self.report.exists()
        return dict(line.split('=',1) for line in self.report.read_text().splitlines())
    def close(self):
        if self.p.poll() is None:self.p.terminate();self.p.wait(timeout=5)
        self.sock.close()


def main(binary):
    with tempfile.TemporaryDirectory(prefix='lantrans-chat-') as tmp:
        base=Path(tmp).resolve()
        unready=Harness(binary,base/'quit-unready')
        try:
            report=unready.stop(expected=3)
            assert report['reason']=='quit_before_ready' and report['trust']=='0'
            assert report['verified_incoming']=='0' and report['correct_receipts']=='0'
            print('PASS quit before READY returns incomplete status without success evidence')
        finally:unready.close()
        h=Harness(binary,base/'dev')
        try:
            h.handshake();private=hashlib.sha256((h.root/'private.der').read_bytes()).digest()
            assert h.root.stat().st_mode&0o777==0o700
            assert (h.root/'private.der').stat().st_mode&0o777==0o600
            text='来自独立对端 中文 👋:第一行\n第二行'.encode()
            frame=h.seal(400,text)
            for _ in range(2):
                h.sock.sendto(frame,h.target);h.receive(lambda r:isinstance(r,tuple) and r==('receipt',400))
            h.wait('收到：来自独立对端')
            # Same signed ID/PKT but different content is a conflict; no receipt.
            h.sock.sendto(h.seal(400,b'conflict'),h.target)
            # Authenticated but unacceptable payloads must not display/ack.
            for frame in [h.seal(401,b'wrong identity',LOCAL),h.seal(402,b'control',mode=0x40),h.seal(403,b'attachment',flags=0x1e00100),h.seal(404,b'bad UTF8\xc0\x80'),h.seal(405,b'x'*16385)]:h.sock.sendto(frame,h.target)
            corrupt=bytearray(h.seal(406,b'bad signature'));corrupt[-5]^=1;h.sock.sendto(corrupt,h.target)
            with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as wrong:
                wrong.bind(('127.0.0.1',0));wrong.sendto(h.seal(407,b'wrong source'),h.target)
            long=h.seal(408,('字'*5461+'a').encode());assert len(long)>4096
            h.sock.sendto(long,h.target);h.receive(lambda r:r==('receipt',408))
            h.sock.sendto(b'x'*61000,h.target);h.sock.sendto(b'x'*65507,h.target)
            h.line('Mac 发给独立对端 👋')
            first=h.receive(lambda r:isinstance(r,bytes))
            signed,_=open_envelope(first,h.key,h.public);decoded=dict(parse(signed));number=int(decoded[b'PKT'],16)
            assert decoded[b'BODY'].decode()=='Mac 发给独立对端 👋'
            h.v1(0x21,str(number-1).encode());h.v1(0x21,str(number).encode(),identity=LOCAL)
            with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as wrong:h.v1(0x21,str(number).encode(),sock=wrong)
            second=h.receive(lambda r:isinstance(r,bytes));assert second==first
            h.v1(0x21,str(number).encode());h.wait('送达 #')
            h.line('x'*16384);large=h.receive(lambda r:isinstance(r,bytes));large_signed,_=open_envelope(large,h.key,h.public);large_dict=dict(parse(large_signed));assert large_dict[b'BODY']==b'x'*16384
            h.v1(0x21,str(int(large_dict[b'PKT'],16)).encode());time.sleep(.15)
            report=h.stop();assert report['verified_incoming']=='2' and report['correct_receipts']=='2' and report['duplicates']=='1' and report['conflicts']=='1' and int(report['rejected'])>=8
            assert sum('收到：来自独立对端' in line for line in h.lines)==1
            print('PASS independent encrypted chat peer: negotiation, explicit trust, UTF8/LF/16KiB, duplicate/conflict, same-envelope retry, source/identity/mode/signature rejection')
        finally:h.close()
        # Restart preserves own key and pinned peer without prompting again.
        h=Harness(binary,base/'dev',h.key)
        try:
            h.wait('READY');assert not any('首次使用信任：' in x for x in h.lines)
            assert hashlib.sha256((h.root/'private.der').read_bytes()).digest()==private
            h.answer_key=rsa.generate_private_key(public_exponent=65537,key_size=2048)
            old=h.key;h.key=h.answer_key;h.answer();assert h.p.wait(timeout=5)==1
            changed=dict(line.split('=',1) for line in h.report.read_text().splitlines())
            assert changed['error_code']=='pinned_key_conflict' and changed['packet.pinned_key_conflict']=='1' and changed['ever_ready']=='1'
            assert hashlib.sha256((h.root/'private.der').read_bytes()).digest()==private
            print('PASS key persistence, pinned trust restart and same-ID changed-key blocking')
        finally:h.close()
        h=Harness(binary,base/'declined')
        try:
            h.handshake(False);report=h.stop(expected=130);assert report['trust']=='0' and not list((h.root/'trust').glob('*.der'))
        finally:h.close()
        # Startup damage/permissions/symlinks/missing key must not regenerate.
        for name,setup in [
            ('missing',lambda p:None),
            ('damaged',lambda p:(p/'private.der').write_bytes(b'broken')),
            ('insecure',lambda p:os.chmod(p,0o755)),
            ('linked',lambda p:(p/'private.der').symlink_to(base/'dev'/'private.der')),
            ('mode',lambda p:((p/'private.der').write_bytes((base/'dev'/'private.der').read_bytes()),os.chmod(p/'private.der',0o644))),
        ]:
            root=base/name;root.mkdir(mode=0o700);setup(root)
            if name=='damaged':os.chmod(root/'private.der',0o600)
            process=Harness(binary,root)
            try:assert process.p.wait(timeout=5)==1
            finally:process.close()
        h=Harness(binary,base/'cancel')
        try:
            h.wait('首次使用信任：');h.p.send_signal(signal.SIGINT);assert h.p.wait(timeout=5)==130
            report=dict(line.split('=',1) for line in h.report.read_text().splitlines());assert report['reason']=='cancelled' and report['trust']=='0'
        finally:h.close()
        pin=next((base/'dev'/'trust').glob('*.der'));backup=pin.read_bytes()
        for damage in ('corrupt','missing'):
            if damage=='corrupt':pin.write_bytes(b'broken')
            else:pin.unlink()
            h=Harness(binary,base/'dev',old)
            try:
                deadline=time.monotonic()+5
                while h.p.poll() is None and time.monotonic()<deadline:h.pump()
                assert h.p.wait(timeout=2)==1
                assert not any('READY' in line or '首次使用信任：' in line for line in h.lines)
            finally:h.close()
            pin.write_bytes(backup);os.chmod(pin,0o600)
        print('PASS declined trust, cancellation cleanup and fail-closed missing/damaged/unsafe/symlink private keys and pinned peer data')

def mac_pair(binary):
    with tempfile.TemporaryDirectory(prefix='lantrans-chat-pair-') as tmp:
        base=Path(tmp).resolve();a,b=port(),port();processes=[];lines=[[],[]]
        try:
            for i,(own,peer,identity) in enumerate(((a,b,LOCAL),(b,a,REMOTE))):
                p=subprocess.Popen([binary,'127.0.0.1','12000',str(base/f'report-{i}.txt'),str(base/f'dev-{i}'),identity,str(own),str(peer)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
                processes.append(p)
                def read(process=p,output=lines[i]):
                    for line in iter(process.stdout.readline,b''):output.append(line.decode())
                threading.Thread(target=read,daemon=True).start()
            def wait(text):
                deadline=time.monotonic()+8
                while time.monotonic()<deadline:
                    if all(any(text in line for line in output) for output in lines):return
                    assert all(p.poll() is None for p in processes), 'Mac pair process stopped'
                    time.sleep(.02)
                raise AssertionError('Mac pair timeout: '+text)
            wait('首次使用信任：')
            for p in processes:p.stdin.write(b'yes\n');p.stdin.flush()
            wait('READY')
            for p in processes:p.stdin.write('双 Mac 系统密钥 👋\n'.encode());p.stdin.flush()
            wait('收到：双 Mac 系统密钥');wait('送达 #')
            for p in processes:p.stdin.write(b'/quit\n');p.stdin.flush()
            for i,p in enumerate(processes):
                assert p.wait(timeout=5)==0
                report=dict(line.split('=',1) for line in (base/f'report-{i}.txt').read_text().splitlines())
                assert report['verified_incoming']=='1' and report['correct_receipts']=='1'
            print('PASS two independent Mac processes with newly generated system keys and bilateral explicit trust/chat/receipts')
        finally:
            for p in processes:
                if p.poll() is None:p.terminate();p.wait(timeout=5)

if __name__=='__main__':
    main(sys.argv[1])
    mac_pair(sys.argv[1])
