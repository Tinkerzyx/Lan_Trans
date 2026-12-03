"""Independent directory receive peer: actual Windows header fixture composition.
Uses the actual captured Windows SendDirFile tree. Only isolated loopback data.
"""
import socket,time,os,threading
from contextlib import contextmanager
from pathlib import Path
from OriginalCoreFileOracle import FileOracle
from ChatPeerTests import LOCAL,open_envelope,parse,Cipher,algorithms,modes
from OriginalCoreLegacyFileOracle import LegacyFileOracle
class DirectoryOracle(FileOracle):
 directory=True
 names=['目录 资料 👋']*5
 triggers=['directory-start','directory-saved','directory-truncated','directory-cancelled','directory-recovered']
 def __init__(self,peer,root,server):
  self.peer,self.root,self.server=peer,root,server
  self.stage=-1;self.wire=None;self.last_send=0;self.connection=None;self.requests=0;self.offline=False;self.revoked=False;self.restored=False;self.downloaded=set()
  # Real Windows SendDirFile capture, not a composition of directory headers.
  fields={}
  for line in (Path(__file__).parents[1]/'protocol/windows-directory-stream-reference.txt').read_text().splitlines():
   if line and not line.startswith('#'):
    k,v=line.split(' ',1);fields[k]=bytes.fromhex(v)
  self.tree=fields['tree.stream']
  # Keep actual Windows captured headers and append a wide set inside its root.
  def header(body):
   value=('0000:'+body).encode();return f'{len(value):04x}'.encode()+value[4:]
  root_end=int(self.tree[:4],16)
  self.tree=self.tree[:root_end]+b''.join(header(f'large-{i}:0:1:') for i in range(5000))+self.tree[root_end:]
  self.expected_total=65575
  at=0;self.partial=0
  while at<len(self.tree):
   n=int(self.tree[at:at+4],16);parts=self.tree[at+5:at+n].decode('utf8').split(':');size=int(parts[1],16);kind=int(parts[2],16)&255;at+=n
   if kind==1 and size:self.partial=at+min(3,size);break
  assert self.partial

 def pump(self):
  if (self.root/"image-phase").exists():self.wire=None;return
  if (self.root/'directory-revoke').exists() and not self.revoked:
   self.peer.v1(3|0x03c00000,b'Independent Windows-like peer');self.offline=True;self.revoked=True
  if (self.root/'directory-restore').exists() and not self.restored:
   self.peer.v1(3|0x03e40000,b'Independent Windows-like peer');n=self.peer.key.public_key().public_numbers();self.peer.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode());self.offline=False;self.restored=True
  if self.connection is not None:
   try:closed=self.connection.recv(1,socket.MSG_PEEK)==b''
   except BlockingIOError:closed=False
   if closed:self.connection.close();self.connection=None;(self.root/f'directory-closed-{self.stage}').touch()
   return
  if self.stage+1<len(self.triggers) and (self.root/self.triggers[self.stage+1]).exists():
   assert self.connection is None
   self.stage+=1;self.expected_total=65575 if self.stage==0 else 0;self.wire=self.offer(0x884400+self.stage);self.last_send=0
  now=time.monotonic()
  if self.wire is not None and now-self.last_send>=.3:
   self.peer.sock.sendto(self.wire,self.peer.target);self.last_send=now
  if self.stage<0 or (self.root/"image-phase").exists():return
  try:connection,source=self.server.accept()
  except BlockingIOError:return
  assert source[0]=='127.0.0.1' and self.stage in (0,1,2,3)
  assert (self.root/f'directory-authorized-{self.stage}').exists(),'directory TCP before Save'
  connection.settimeout(3);frame=bytearray()
  while True:
   b=connection.recv(1);assert b and len(frame)<60000;frame.extend(b);colon=frame.find(b':',4)
   if frame.startswith(b'IP2:') and colon>0 and len(frame)==colon+1+int(frame[4:colon],16)+2:break
  plain,_=open_envelope(bytes(frame),self.peer.key,self.peer.public);d=dict(parse(plain));parts=d[b'BODY'].split(b':')
  assert d[b'UID']==LOCAL.encode() and int(d[b'CMD'],16)==0x62 and len(parts)==5
  assert int(parts[0],16)==0x884400+self.stage and int(parts[1],16)==0x42 and int(parts[2],16)==0x900000
  packet=int(d[b'PKT'],16);assert int(parts[4],16)==packet;key=bytes.fromhex(parts[3].decode());assert len(key)==32
  data=self.tree if self.stage==0 else self.tree[:-2] if self.stage==1 else self.tree[:self.partial]
  enc=Cipher(algorithms.AES(key),modes.CTR(str(packet).encode().ljust(16,b'\0'))).encryptor();cipher=enc.update(data)+enc.finalize()
  for value in cipher:connection.sendall(bytes([value]))
  self.requests+=1;self.wire=None
  if self.stage==1:connection.close()
  else:connection.setblocking(False);self.connection=connection
 def close(self):
  if self.connection is not None:self.connection.close()

 @contextmanager
 def sending_presence(self):
  # download() blocks the outer UDP pump while reading thousands of entries.
  # Keep the independent sender test peer online during that bounded operation;
  # deliberate receive-phase capability withdrawals never enter this helper.
  stop=threading.Event();errors=[]
  def announce():
   while not stop.wait(2):
    try:self.peer.v1(3|0x03e40000,b'Independent Windows-like peer')
    except OSError as error:errors.append(error);return
  worker=threading.Thread(target=announce);worker.start()
  try:yield
  finally:stop.set();worker.join()
  assert not errors,errors

 def download(self,offer):
  raw=offer[b'FILE'];colon=raw.index(b':');item=dict(parse(b'IP2:'+raw[:colon]+b':'+raw[colon+1:]+b':Z'))
  name=item[b'FN'].decode()
  if not name.startswith('outgoing-') or name in self.downloaded:return
  assert int(item[b'FA'],16)==2
  assert int(item[b'FS'],16)==(128*1024*1024 if ('stall' in name or 'slow' in name) else 32*1024*1024 if 'cancel' in name else 85554)
  encoding='hex' if 'hex' in name else 'base64';packet=930000+len(self.downloaded);key=os.urandom(32)
  body=f"{int(offer[b'PKT'],16):x}:{int(item[b'FI'],16):x}:900000:{key.hex()}:{packet:x}".encode()
  legacy=LegacyFileOracle(self.peer);request=legacy.request(body,packet,0x62,encoding)
  decoder=Cipher(algorithms.AES(key),modes.CTR(str(packet).encode().ljust(16,b'\0'))).decryptor()
  files={}
  with self.sending_presence(), socket.create_connection(self.peer.target,timeout=3) as connection:
   connection.settimeout(5);connection.sendall(request)
   def read(n):
    try:return decoder.update(legacy.read(connection,n))
    except (AssertionError,OSError) as error:
     raise AssertionError(f'{name}: stream stopped reading {n} bytes; completed_files={len(files)}') from error
   if 'slow' in name:
    # Keep reading while send() admission stalls; restore full consumption later.
    prefix=read(4);length=int(prefix,16);read(length-4)
    connection.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,1024)
    slow=bytearray();end=time.monotonic()+16
    while time.monotonic()<end:
     slow.extend(connection.recv(64));time.sleep(.1)
    connection.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,1024*1024)
    while True:
     b=connection.recv(65536)
     if not b:break
     slow.extend(b)
    plain=decoder.update(bytes(slow))+decoder.finalize()
    # Root header already consumed: remainder is file header/body + root return.
    n=int(plain[:4],16);head=plain[:n].decode().split(':');size=int(head[2],16)
    assert size==128*1024*1024 and plain[n:n+size]==b'b'*size
    tail=plain[n+size:];assert int(tail[:4],16)==len(tail) and tail.decode().split(':')[1]=='.'
    (self.root/'directory-slow-complete').touch()
   elif 'stall' in name:
    # Deliberate isolated receiver backpressure, no user data or production port.
    prefix=read(4);length=int(prefix,16);read(length-4)
    connection.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,8192)
    deadline=time.monotonic()+30
    while not (self.root/'directory-stall-timeout').exists():
     assert time.monotonic()<deadline,'sender did not reach its idle deadline under deliberate backpressure'
     time.sleep(.02)
    connection.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,1024*1024)
    received=0
    while True:
     block=connection.recv(65536)
     if not block:break
     received+=len(block)
    assert received<128*1024*1024
    (self.root/'directory-stall-closed').touch()
   elif 'cancel' in name:
    prefix=read(4);length=int(prefix,16);read(length-4)
    (self.root/'directory-send-started').touch();end=time.monotonic()+5
    while not (self.root/'directory-send-cancel').exists():
     assert time.monotonic()<end;time.sleep(.01)
    while connection.recv(32768):pass
   else:
    stack=[];files={};empty=False
    header_delay=float(os.environ.get('LANTRANS_TEST_DIRECTORY_HEADER_DELAY','0'))
    assert 0<=header_delay<=.01
    while True:
     if header_delay:time.sleep(header_delay)
     prefix=read(4);length=int(prefix,16);assert 8<=length<=8192
     header=(prefix+read(length-4)).decode('utf8').split(':');n,size,kind=header[1],int(header[2],16),int(header[3],16)&255
     if kind==2:
      if not stack:assert n==name
      stack.append(n)
      if n=='empty':empty=True
     elif kind==3:
      assert n=='.' and size==0 and stack;stack.pop()
      if not stack:break
     else:
      assert kind==1 and stack;files[tuple(stack[1:]+[n])]=read(size)
    assert connection.recv(1)==b''
    expected={('嵌套','中文17.bin'):b'directory fixture',('zero.bin',):b'',('multi.bin',):bytes(i%256 for i in range(65537))}
    expected.update({(f'large-{i}',):b'data' for i in range(5000)})
    assert files==expected and empty
  legacy.rejected(request)
  self.downloaded.add(name)
  print(f'PASS actual original directory producer -> authenticated {encoding} continuous CTR, tree/body parsing and replay refusal: {name}',flush=True)
