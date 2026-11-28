"""Real provider, local-only DEV network checks. Never print raw tokens, even on failure."""
import json
import os
from pathlib import Path
import signal
import socket
import subprocess
import threading
import time
ROOT=Path(__file__).resolve().parents[2]

class Peer:
    def __init__(self,respond=True,unrelated=False):
        self.socket=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);self.socket.bind(('127.0.0.1',0));self.socket.settimeout(.05)
        self.port=self.socket.getsockname()[1];self.other=None
        if unrelated:
            self.other=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);self.other.bind(('127.0.0.1',0))
        self.respond=respond;self.tokens=[];self.names=[];self.stop=threading.Event()
        self.thread=threading.Thread(target=self.run,daemon=True);self.thread.start()
    def run(self):
        while not self.stop.is_set():
            try:data,address=self.socket.recvfrom(65535)
            except socket.timeout:continue
            fields=data.split(b':',5)
            if len(fields)!=6:continue
            self.tokens.append(fields[2]);self.names.append(fields[5].split(b'\0')[0])
            if self.respond and int(fields[4])&255!=2:
                packet=('1:5:LT3-'+'f'*64+':LOCAL-FIXTURE:'+str(3|0x1800000)+':fixture').encode()+b'\0'
                (self.other or self.socket).sendto(packet,address)
    def close(self):
        self.stop.set();self.thread.join(1);self.socket.close()
        if self.other:self.other.close()

def run(label,peer,expected,reason,cancel=False):
    before=set((ROOT/'build').glob('identity-lan-test-*'))
    private=ROOT/'build/macos-identity'/('launcher-'+label+'.log')
    with private.open('wb') as log:
        process=subprocess.Popen([str(ROOT/'tools/Start-Mac-Identity-Lan-Test.command'),'127.0.0.1',str(peer.port),'90000' if cancel else '300'],stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT)
        try:
            if cancel:
                deadline=time.monotonic()+20
                while time.monotonic()<deadline:
                    current=set((ROOT/'build').glob('identity-lan-test-*'))-before
                    if any((p/'probe.log').exists() and 'TEST target_response source=' in (p/'probe.log').read_text(errors='replace') for p in current):break
                    if process.poll() is not None:break
                    time.sleep(.05)
                process.send_signal(signal.SIGINT)
            code=process.wait(timeout=25)
        except BaseException:
            if process.poll() is None:
                process.terminate()
                try:process.wait(timeout=2)
                except subprocess.TimeoutExpired:process.kill();process.wait()
            raise AssertionError('real launcher deadline/error; see private build logs') from None
    assert code==expected,'real launcher exit mismatch; values withheld'
    folders=set((ROOT/'build').glob('identity-lan-test-*'))-before
    assert len(folders)==1,'one private report required'
    directory=folders.pop();report=dict(line.split('=',1) for line in (directory/'report.txt').read_text().splitlines())
    assert report['identity_mode']=='machine_uuid' and report['reason']==reason,'mode/reason mismatch'
    assert report['exit']==str(expected) and report['probe_exit']==str(expected),'exit fields mismatch'
    assert report['windows_contact']=='not_confirmed','cannot automate Windows observation'
    assert report['target_response']==('1' if expected in (0,130) else '0'),'target evidence mismatch'
    assert peer.tokens and all(len(t)==68 and t.startswith(b'LT3-') for t in peer.tokens),'token format invalid (withheld)'
    assert all(name==b'LanTrans Mac REAL DEV' for name in peer.names),'real DEV name differs from fixed TEST'
    assert not any((directory/'preflight.log').read_text().find(t.decode())>=0 for t in peer.tokens),'offline check must not log tokens'
    return peer.tokens[0],str(directory)

def main():
    results=[];tokens=[]
    for label,respond,unrelated,code,reason,cancel in [('first',True,False,0,'target_responded',False),('second',True,False,0,'target_responded',False),('silent',False,False,3,'no_response',False),('unrelated',True,True,3,'no_response',False),('cancel',True,False,130,'cancelled',True)]:
        peer=Peer(respond,unrelated)
        try:
            token,directory=run(label,peer,code,reason,cancel);tokens.append(token);results.append({'case':label,'exit':code,'report_directory':directory})
        finally:peer.close()
    assert len(set(tokens))==1,'independent launches must have the same machine identity (values withheld)'
    # No override API: unexpected flags fail usage, without echoing supplied values.
    log=ROOT/'build/macos-identity/invalid-option.log'
    with log.open('wb') as f:
        result=subprocess.run([str(ROOT/'build/macos-identity/real-identity-probe'),'--identity','ignored'],stdout=f,stderr=subprocess.STDOUT,timeout=2)
    assert result.returncode!=0,'no override CLI permitted'
    (ROOT/'build/macos-identity/launcher-evidence.json').write_text(json.dumps(results,indent=2))
    print('PASS real-identity DEV launcher: repeated process identities equal=true; target/silent/unrelated/cancel reports; no values logged')

if __name__=='__main__':main()
