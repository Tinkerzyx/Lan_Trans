"""Actual ImageIO fixtures through independent authenticated loopback peer."""
import socket,time,os
from OriginalCoreFileOracle import FileOracle
from OriginalCoreLegacyFileOracle import LegacyFileOracle
from ChatPeerTests import LOCAL,parse,open_envelope,Cipher,algorithms,modes
class ImageOracle(FileOracle):
 attribute=b'1000001'
 names=['incoming.'+ext for ext in ('png','jpg','gif','bmp')]+['corrupt.png','truncated.png','cancelled.png','revoked.png']
 triggers=['image-start','image-saved-0','image-saved-1','image-saved-2','image-saved-3','image-corrupt-saved','image-truncated','image-cancelled']
 def __init__(self,peer,root,server):
  self.peer,self.root,self.server=peer,root,server
  self.stage=-1;self.wire=None;self.last_send=0;self.saved=0;self.downloaded=set();self.connection=None;self.revoked=False;self.restored=False
 @property
 def payload(self):
  if self.stage==4:return b'not a PNG image'
  return (self.root/'images'/('source.'+self.names[self.stage].split('.')[-1])).read_bytes()
 def pump(self):
  if (self.root/'image-revoke').exists() and not self.revoked:
   self.peer.v1(3|0x03c00000,b'Independent Windows-like peer');self.revoked=True
  if (self.root/'image-restore').exists() and not self.restored:
   self.peer.v1(3|0x03e40000,b'Independent Windows-like peer');n=self.peer.key.public_key().public_numbers();self.peer.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode());self.restored=True
  if self.connection is not None:
   try:closed=self.connection.recv(1,socket.MSG_PEEK)==b''
   except BlockingIOError:closed=False
   if closed:self.connection.close();self.connection=None;(self.root/f'image-closed-{self.stage}').touch()
   return
  if self.stage+1<len(self.triggers) and (self.root/self.triggers[self.stage+1]).exists():
   self.stage+=1;self.wire=self.offer(0x995500+self.stage);self.last_send=0
  if self.stage<0:return
  if self.wire is not None and time.monotonic()-self.last_send>.3:
   self.peer.sock.sendto(self.wire,self.peer.target);self.last_send=time.monotonic()
  try:c,source=self.server.accept()
  except BlockingIOError:return
  try:
   assert source[0]=='127.0.0.1' and (self.root/f'image-authorized-{self.stage}').exists()
   c.settimeout(3);frame=bytearray()
   while True:
    b=c.recv(1);assert b and len(frame)<60000;frame.extend(b);colon=frame.find(b':',4)
    if frame.startswith(b'IP2:') and colon>0 and len(frame)==colon+1+int(frame[4:colon],16)+2:break
   plain,_=open_envelope(bytes(frame),self.peer.key,self.peer.public);d=dict(parse(plain));parts=d[b'BODY'].split(b':')
   assert d[b'UID']==LOCAL.encode() and int(d[b'CMD'],16)==0x60 and len(parts)==6
   assert int(parts[0],16)==0x995500+self.stage and int(parts[1],16)==0x42 and int(parts[2],16)==0
   packet=int(d[b'PKT'],16);key=bytes.fromhex(parts[4].decode());assert len(key)==32
   enc=Cipher(algorithms.AES(key),modes.CTR(str(packet).encode().ljust(16,b'\0'))).encryptor()
   payload=self.payload if self.stage<5 else self.payload[:3]
   data=enc.update(payload)+enc.finalize()
   for at in range(0,len(data),7):c.sendall(data[at:at+7])
   self.saved+=1;self.wire=None
   if self.stage>=6:c.setblocking(False);self.connection=c;c=None
  finally:
   if c is not None:c.close()
 def download(self,offer):
  raw=offer[b'FILE'];colon=raw.index(b':');item=dict(parse(b'IP2:'+raw[:colon]+b':'+raw[colon+1:]+b':Z'));name=item[b'FN'].decode()
  if not name.startswith('image-out-') or name in self.downloaded:return
  encoding='hex' if 'hex' in name else 'base64';expected=(self.root/'images'/('source.'+name.split('.')[-1])).read_bytes()
  assert int(item[b'FA'],16)==0x1000001 and int(item[b'FS'],16)==len(expected)
  packet=950000+len(self.downloaded);key=os.urandom(32)
  body=f"{int(offer[b'PKT'],16):x}:{int(item[b'FI'],16):x}:0:900000:{key.hex()}:{packet:x}".encode()
  legacy=LegacyFileOracle(self.peer);request=legacy.request(body,packet,0x60,encoding)
  decoder=Cipher(algorithms.AES(key),modes.CTR(str(packet).encode().ljust(16,b'\0'))).decryptor()
  with socket.create_connection(self.peer.target,timeout=3) as c:
   c.settimeout(5);c.sendall(request);assert decoder.update(legacy.read(c,len(expected)))==expected;assert c.recv(1)==b''
  legacy.rejected(request);self.downloaded.add(name)
