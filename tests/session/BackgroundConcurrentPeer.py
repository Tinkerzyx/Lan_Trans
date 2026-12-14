"""Two independent crypto peers, held concurrent TCP bodies and real endpoint-port migration (IPv4 migration has a separate injected native test)."""
from pathlib import Path
import sys,subprocess,tempfile,socket,time,threading
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'chat'))
from ChatPeerTests import Harness,LOCAL,open_envelope,parse,Cipher,algorithms,modes
import OriginalCoreFileOracle as codec
from cryptography.hazmat.primitives.asymmetric import rsa
class Peer:
 def __init__(self,root,index,target):
  self.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);self.public=None
  self.token='LT3-'+chr(ord('b')+index)*64;self.target=target;self.root=root;self.index=index
  self.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);self.sock.bind(('127.0.0.1',0));self.sock.setblocking(False)
  self.server=self.listener('127.0.0.1',self.sock.getsockname()[1]);self.phase=0;self.wire=None;self.last=0;self.requests=0
  self.payload=(root/'images/source.png').read_bytes();(root/f'peer-{index}.png').write_bytes(self.payload)
  self.errors=[];self.threads=[];self.moved=False
 def listener(self,ip,port):
  s=socket.socket(socket.AF_INET,socket.SOCK_STREAM);s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);s.bind((ip,port));s.listen(4);s.setblocking(False);return s
 def v1(self,mode,body):self.sock.sendto(f'1:77:{self.token}:Independent:{mode}:'.encode()+body+b'\0',self.target)
 def offer(self):
  oracle=codec.FileOracle.__new__(codec.FileOracle);oracle.peer=self;oracle.stage=0
  oracle.names=[f'peer-{self.index}.png' if not self.moved else 'moved.bin'];oracle.attribute=b'1000001' if not self.moved else b'1';oracle.payload=self.payload
  old=codec.REMOTE;codec.REMOTE=self.token
  try:return oracle.offer(0xa100+self.index+self.phase*10)
  finally:codec.REMOTE=old
 def body(self,c):
  try:
   with c:
    c.settimeout(8);frame=bytearray()
    while True:
     b=c.recv(1);assert b;frame.extend(b);at=frame.find(b':',4)
     if at>0 and len(frame)==at+1+int(frame[4:at],16)+2:break
    signed,_=open_envelope(bytes(frame),self.key,self.public);d=dict(parse(signed));parts=d[b'BODY'].split(b':')
    assert d[b'UID']==LOCAL.encode() and int(parts[0],16)==0xa100+self.index+self.phase*10
    key=bytes.fromhex(parts[4].decode());packet=int(d[b'PKT'],16)
    enc=Cipher(algorithms.AES(key),modes.CTR(str(packet).encode().ljust(16,b'\0'))).encryptor();data=enc.update(self.payload)+enc.finalize()
    c.sendall(data[:1])
    if not self.moved:
     until=time.monotonic()+15
     while not (self.root/'both-active').exists() and time.monotonic()<until:time.sleep(.01)
     assert (self.root/'both-active').exists(),'both bodies not concurrently active'
    c.sendall(data[1:])
  except BaseException as error:self.errors.append(error)
 def pump(self):
  if self.index==0 and not self.moved and (self.root/'move-endpoint').exists():
   port=self.sock.getsockname()[1];self.sock.close();self.server.close()
   self.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);self.sock.bind(('127.0.0.1',0));self.sock.setblocking(False)
   self.server=self.listener('127.0.0.1',self.sock.getsockname()[1]);self.moved=True;self.phase=1;self.payload=b'new-endpoint';self.wire=None;self.last=0
  try:
   frame,_=self.sock.recvfrom(60000)
   if not frame.startswith(b'IP2:'):
    fields=frame.split(b':',5);mode=int(fields[4])&255
    if mode==0x72:
     n=self.key.public_key().public_numbers();self.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode())
    elif mode==0x73:
     cap,key=fields[5].split(b'\0')[0].split(b':');e,n=key.split(b'-');self.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
  except BlockingIOError:pass
  now=time.monotonic()
  if now-self.last>.3:
   self.v1(3|0x03e40000,b'Independent sender');self.v1(0x72,b'40500004')
   if self.public is not None and self.requests<(2 if self.moved else 1):self.sock.sendto(self.offer(),self.target)
   self.last=now
  try:c,_=self.server.accept()
  except BlockingIOError:return
  self.requests+=1;t=threading.Thread(target=self.body,args=(c,));t.start();self.threads.append(t)
 def close(self):
  self.sock.close();self.server.close()
  for t in self.threads:t.join(9)
  assert not self.errors,self.errors

def main(binary):
 with tempfile.TemporaryDirectory(prefix='inbox-concurrent-') as tmp:
  root=Path(tmp).resolve();subprocess.run(['build/ipmsg-core/make-images',str(root/'images')],check=True)
  with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:s.bind(('127.0.0.1',0));port=s.getsockname()[1]
  peers=[Peer(root,i,('127.0.0.1',port)) for i in range(2)]
  p=subprocess.Popen([binary,'--root',str(root),'--test-store',str(root/'keys'),'--test-bind',str(port),'--test-target',str(peers[0].sock.getsockname()[1])],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
  try:
   end=time.monotonic()+100
   while p.poll() is None and time.monotonic()<end:
    for peer in peers:peer.pump()
    time.sleep(.005)
   if p.poll() is None:p.kill()
   output=p.communicate(timeout=4)[0].decode();print(output);assert p.returncode==0,output
   assert [peer.requests for peer in peers]==[2,1]
  finally:
   if p.poll() is None:p.kill();p.wait()
   for peer in peers:peer.close()
if __name__=='__main__':main(sys.argv[1])
