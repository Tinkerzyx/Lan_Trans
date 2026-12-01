"""Independent directory receive peer: actual Windows header fixture composition.
Not a claim that Windows SendDirFile ran this tree. Only isolated loopback data.
"""
import socket,time
from pathlib import Path
from OriginalCoreFileOracle import FileOracle
from ChatPeerTests import LOCAL,open_envelope,parse,Cipher,algorithms,modes
class DirectoryOracle(FileOracle):
 directory=True
 names=['目录 资料 👋']*5
 triggers=['directory-start','directory-saved','directory-truncated','directory-cancelled','directory-recovered']
 def __init__(self,peer,root,server):
  self.peer,self.root,self.server=peer,root,server
  self.stage=-1;self.wire=None;self.last_send=0;self.connection=None;self.requests=0;self.offline=False;self.revoked=False;self.restored=False
  fields={}
  for line in (Path(__file__).parents[1]/'protocol/directory-header-reference.txt').read_text().splitlines():
   if line and not line.startswith('#'):
    k,v=line.split(' ',1);fields[k]=bytes.fromhex(v)
  self.tree=b''.join(fields[k] for k in ['root.header','nested.header','regular17.header','regular17.body-example','regular0.header','retparent.header','empty-directory.header','retparent.header','retparent.header'])
  self.partial=len(fields['root.header'])+len(fields['nested.header'])+len(fields['regular17.header'])+3
 def pump(self):
  if (self.root/'directory-revoke').exists() and not self.revoked:
   self.peer.v1(3|0x03c00000,b'Withdraw directory context');self.offline=True;self.revoked=True
  if (self.root/'directory-restore').exists() and not self.restored:
   self.peer.v1(3|0x03e40000,b'Restored file context');n=self.peer.key.public_key().public_numbers();self.peer.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode());self.offline=False;self.restored=True
  if self.stage+1<len(self.triggers) and (self.root/self.triggers[self.stage+1]).exists():
   assert self.connection is None
   self.stage+=1;self.wire=self.offer(0x884400+self.stage);self.last_send=0
  now=time.monotonic()
  if self.wire is not None and now-self.last_send>=.3:
   self.peer.sock.sendto(self.wire,self.peer.target);self.last_send=now
  if self.connection is not None:
   try:closed=self.connection.recv(1,socket.MSG_PEEK)==b''
   except BlockingIOError:closed=False
   if closed:self.connection.close();self.connection=None;(self.root/f'directory-closed-{self.stage}').touch()
   return
  if self.stage<0:return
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
  if self.stage in (0,1):connection.close()
  else:connection.setblocking(False);self.connection=connection
 def close(self):
  if self.connection is not None:self.connection.close()
