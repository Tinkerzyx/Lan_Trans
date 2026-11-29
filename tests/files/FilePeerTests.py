"""Independent loopback crypto/TCP oracle for the actual Swift -> C session.
All keys, paths and payloads temporary/synthetic. No user data or production overrides.
"""
from pathlib import Path
import base64,hashlib,os,socket,subprocess,sys,tempfile,time,threading,json
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'chat'))
from ChatPeerTests import Harness,REMOTE,LOCAL,pack,parse,open_envelope,Cipher,algorithms,modes,rsa,padding,hashes
from cryptography.hazmat.primitives import padding as blocks, serialization
CAPS=0x41d00004

def seal(peer,entries):
 numbers=peer.key.public_key().public_numbers();entries=entries+[(b'PUBE',b'10001'),(b'PUBN',numbers.n.to_bytes(256,'big')),(b'EF',b'40000000'),(b'EC',f'{CAPS:x}'.encode())]
 signed=pack(entries+[(b'SIGN',peer.key.sign(pack(entries),padding.PKCS1v15(),hashes.SHA256()))])
 key,iv=os.urandom(32),os.urandom(16);c=Cipher(algorithms.AES(key),modes.CTR(iv)).encryptor()
 return pack([(b'EF',b'500004'),(b'EI',iv),(b'EK',peer.public.encrypt(key,padding.PKCS1v15())),(b'EB',c.update(signed)+c.finalize())])
def inner(packet,mode,body,flags=0xc00800):
 return [(b'VER',b'3'),(b'PKT',f'{packet:x}'.encode()),(b'UID',REMOTE.encode()),(b'HID',b'File oracle'),(b'CMD',f'{mode:x}'.encode()),(b'FLG',f'{flags:x}'.encode()),(b'BODY',body)]
def cryptor(key,packet):return Cipher(algorithms.AES(key),modes.CTR(str(packet).encode().ljust(16,b'\0'))).encryptor()
def read(c,n):
 b=bytearray()
 while len(b)<n:
  chunk=c.recv(min(65536,n-len(b)));assert chunk,'early EOF';b.extend(chunk)
 return bytes(b)
def readframe(c):
 b=bytearray()
 while True:
  b.extend(read(c,1));assert len(b)<60000
  if b.startswith(b'IP2:'):
   colon=b.find(b':',4)
   if colon>0 and len(b)==colon+1+int(b[4:colon],16)+2:return bytes(b)
  elif b.endswith(b'\0'):return bytes(b)
def cbc(peer,packet,body,identity=REMOTE,wrong_signature=False):
 plain=body+b'\0';key=os.urandom(32);pad=blocks.PKCS7(128).padder();padded=pad.update(plain)+pad.finalize();c=Cipher(algorithms.AES(key),modes.CBC(str(packet).encode().ljust(16,b'\0'))).encryptor()
 sig=peer.key.sign(plain,padding.PKCS1v15(),hashes.SHA256())
 if wrong_signature:sig=bytes([sig[0]^1])+sig[1:]
 fields=[b'41900004',base64.b64encode(peer.public.encrypt(key,padding.PKCS1v15())),base64.b64encode(c.update(padded)+c.finalize()),base64.b64encode(sig)]
 return f'1:{packet}:{identity}:Oracle:{0xc00862}:'.encode()+b':'.join(fields)+b'\0'
def metadata(offer,name,size,attribute=1):
 f=pack([(b'FI',b'42'),(b'FN',name.encode()),(b'FS',f'{size:x}'.encode()),(b'MT',b'123'),(b'FA',f'{attribute:x}'.encode())]);bare=f[f.index(b':',4)+1:-2]
 return inner(offer,0x20,b'',0xe00100)+[(b'FILE',f'{len(bare):x}:'.encode()+bare)]
def header(name,size):
 h=f'0000:{name}:0{size:08x}:1:14=123:'.encode();return f'{len(h):04x}'.encode()+h[4:]

def main(binary):
 with tempfile.TemporaryDirectory(prefix='lantrans-files-') as tmp:
  root=Path(tmp).resolve();hashes_out=[]
  for i,n in enumerate([0,17,65537,64*1024*1024]):
   data=(bytes(range(256))*(n//256+1))[:n];(root/f'Mac 资料 👋 {i}.bin').write_bytes(data);hashes_out.append(hashlib.sha256(data).hexdigest())
  for repeat in range(20):(root/f'repeat-{repeat}.bin').write_bytes(b'' if repeat%3==0 else bytes(range(17)))
  (root/'restart.bin').write_bytes(bytes(range(17)));(root/'after-cancel.bin').write_bytes(bytes(range(17)))
  (root/'ipdict.bin').write_bytes((root/'Mac 资料 👋 1.bin').read_bytes())
  (root/'source-link').symlink_to(root/'Mac 资料 👋 1.bin');(root/'source-directory').mkdir();(root/'changed.bin').write_bytes(b'original data')
  with (root/'oversize.bin').open('wb') as f:f.truncate(64*1024**3+1)
  (root/'existing.bin').write_bytes(b'preserve existing');(root/'dest-link').symlink_to(root/'existing.bin')
  peer=Harness.__new__(Harness);peer.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);peer.public=None
  peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.bind(('127.0.0.1',0));peer.sock.settimeout(.1)
  with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:s.bind(('127.0.0.1',0));port=s.getsockname()[1]
  peer.target=('127.0.0.1',port);server=socket.socket();server.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);server.bind(peer.sock.getsockname());server.listen(4);server.settimeout(20)
  p=subprocess.Popen([binary,'--test-store',str(root/'keys'),'--test-bind',str(port),'--test-target',str(peer.sock.getsockname()[1]),'--files',str(root)],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
  def pump():
   try:b,source=peer.sock.recvfrom(65535)
   except socket.timeout:return None
   assert source==peer.target
   if b.startswith(b'IP2:'):
    d=dict(parse(open_envelope(b,peer.key,peer.public)[0]));pkt=int(d[b'PKT'],16)
    if b'FILE' in d:return d
    peer.v1(0x21,str(pkt).encode());return None
   f=b.split(b':',5);mode=int(f[4])&255
   if mode in (1,3):peer.v1(3|0x03e40000,b'File Oracle')
   elif mode==0x72:
    pub=peer.key.public_key().public_numbers();peer.v1(0x73,f'{CAPS:x}:{pub.e:x}-{pub.n:0512x}'.encode());peer.v1(0x72,b'41d00004')
   elif mode==0x73:
    e,n=f[5].split(b'\0')[0].split(b':')[1].split(b'-');peer.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
   return None
  def wait_offer():
   end=time.monotonic()+20
   while time.monotonic()<end:
    d=pump()
    if d is not None:return d
    if p.poll() is not None:raise AssertionError(p.stdout.read().decode())
   raise AssertionError('offer timeout')
  seq=1000;previous_request=None;used_offers=set();next_incoming_offer=20000
  def outgoing(index,changed=False,ipdict=False,fixed_packet=None):
   nonlocal seq,previous_request
   d=wait_offer();offer=int(d[b'PKT'],16);raw=d[b'FILE'];colon=raw.index(b':');f=dict(parse(b'IP2:'+raw[:colon]+b':'+raw[colon+1:]+b':Z'));name=f[b'FN'].decode();size=int(f[b'FS'],16);fi=int(f[b'FI'],16)
   assert offer not in used_offers,'outgoing offer ID reused';used_offers.add(offer)
   if previous_request is not None:
    with socket.create_connection(peer.target,timeout=5) as old:
     old.sendall(previous_request)
     try:assert old.recv(1)==b'','old offer read a new source'
     except ConnectionResetError:pass
   if fixed_packet is not None:seq=fixed_packet-1
   if changed:(root/'changed.bin').write_bytes(b'changed')
   key=os.urandom(32)
   def body(file_id=fi):return f'{offer:x}:{file_id:x}:900000:{key.hex()}:{seq:x}'.encode()
   if index==1 and not ipdict and fixed_packet is None:
    for bad in ['fi','identity','signature','padding','offset','plain','unknown-key','suite','truncated']:
     seq+=1
     b=body(fi+1 if bad=='fi' else fi)
     request=cbc(peer,seq,b,identity=LOCAL if bad=='identity' else REMOTE,wrong_signature=bad=='signature')
     if bad=='padding':
      f=request.split(b':',5);e=f[5][:-1].split(b':');ct=bytearray(base64.b64decode(e[2]));ct[-1]^=1;e[2]=base64.b64encode(ct);request=b':'.join(f[:5])+b':'+b':'.join(e)+b'\0'
     if bad=='suite':request=request.replace(b'41900004',b'41900005')
     if bad=='truncated':request=request[:20]
     if bad=='offset':request=seal(peer,inner(seq,0x60,f'{offer:x}:{fi:x}:1:900000:{key.hex()}:{seq:x}'.encode()))
     if bad=='plain':request=f'1:{seq}:{REMOTE}:Oracle:98:'.encode()+b+b'\0'
     if bad=='unknown-key':
      old=peer.key;peer.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);request=cbc(peer,seq,b);peer.key=old
     with socket.create_connection(peer.target,timeout=5) as c:
      c.sendall(request)
      if bad=='truncated':c.shutdown(socket.SHUT_WR)
      try:assert c.recv(1)==b'',bad+' leaked bytes'
      except ConnectionResetError:pass
   seq+=1;request=seal(peer,inner(seq,0x60,f'{offer:x}:{fi:x}:0:900000:{key.hex()}:{seq:x}'.encode())) if ipdict else cbc(peer,seq,body());decoder=cryptor(key,seq);previous_request=request
   with socket.create_connection(peer.target,timeout=10) as c:
    c.sendall(request[:17]);time.sleep(.01);c.sendall(request[17:])
    if changed:
     try:assert c.recv(8192)!=b'' # header may arrive before file-stat failure
     except ConnectionResetError:pass
     return
    if not ipdict:
     start=decoder.update(read(c,4));length=int(start,16);h=start+decoder.update(read(c,length-4));assert h.split(b':')[1].decode()==name
    actual=hashlib.sha256();remaining=size
    while remaining:
     b=read(c,min(65536,remaining));actual.update(decoder.update(b));remaining-=len(b)
    assert actual.hexdigest()==hashes_out[index]
   # Replaying a consumed authorization must not read the source again.
   with socket.create_connection(peer.target,timeout=5) as c:
    c.sendall(request)
    try:assert c.recv(1)==b''
    except ConnectionResetError:pass
   peer.v1(0x21,str(offer).encode())
   print('PASS Mac -> independent Windows-style v1 CBC 0x62, continuous header/body CTR',size,actual.hexdigest(),flush=True)
  def incoming(name,size,index=None,case='normal'):
   nonlocal next_incoming_offer
   print('TEST incoming',case,name,flush=True)
   offer=next_incoming_offer;next_incoming_offer+=1
   wire=seal(peer,metadata(offer,name,size));peer.sock.sendto(wire,peer.target)
   # Retry offer while the previous transfer reaches its terminal state.
   end=time.monotonic()+8
   while time.monotonic()<end:
    try:b,_=peer.sock.recvfrom(65535)
    except socket.timeout:peer.sock.sendto(wire,peer.target);continue
    if not b.startswith(b'IP2:') and b.split(b':',5)[4]==b'33' and b.split(b':',5)[5].split(b'\0')[0]==str(offer).encode():break
   else:raise AssertionError('incoming offer ACK timeout '+case+' process='+str(p.poll())+(p.stdout.read().decode() if p.poll() is not None else ''))
   if case in ['oversize-in','existing','symlink','reject']:
    time.sleep(.15);return
   conn,_=server.accept()
   with conn:
    conn.settimeout(15);request=readframe(conn);d=dict(parse(open_envelope(request,peer.key,peer.public)[0]));pkt=int(d[b'PKT'],16);fields=d[b'BODY'].decode().split(':');assert int(fields[0],16)==offer and int(fields[1],16)==0x42
    mode=int(d[b'CMD'],16);key=bytes.fromhex(fields[4 if mode==0x60 else 3]);assert len(key)==32;encoder=cryptor(key,pkt)
    if case=='timeout':time.sleep(10.5);return
    if case=='race':(root/'race-saved.bin').write_bytes(b'created during transfer')
    if case=='disconnect':time.sleep(.2);return
    if mode==0x62:
     h=header('wrong.bin' if case=='header-bad' else name,size)
     for at in range(0,len(h),3):conn.sendall(encoder.update(h[at:at+3]))
     if case=='header-bad':return
    data=(root/f'Mac 资料 👋 {index}.bin').read_bytes() if index is not None else b'x'*size
    if case=='truncated':data=data[:5]
    if case=='cancel':
     conn.sendall(encoder.update(data[:32768]));end=time.monotonic()+3
     while time.monotonic()<end:pump()
     try:
      for at in range(32768,len(data),997):conn.sendall(encoder.update(data[at:at+997]));time.sleep(.001)
     except (BrokenPipeError,ConnectionResetError):pass
     return
    for at in range(0,len(data),32749):conn.sendall(encoder.update(data[at:at+32749]))
   if index is not None:
    dest=root/(name.replace('repeat-in-','repeat-saved-') if name.startswith('repeat-in-') else f'saved-{index}.bin');end=time.monotonic()+5
    while not dest.exists() and time.monotonic()<end:time.sleep(.01)
    assert hashlib.sha256(dest.read_bytes()).hexdigest()==hashes_out[index]
    print('PASS independent -> Mac signed IPDict request and fragmented CTR',size,hashes_out[index],flush=True)
  try:
   for repeat in range(20):
    index=0 if repeat%3==0 else 1
    outgoing(index,fixed_packet=900000-repeat if repeat%2==0 else 100+repeat)
    incoming(f'repeat-in-{repeat}.bin',0 if index==0 else 17,index)
   # Restart the independent endpoint with the same persisted key and addresses.
   address=peer.sock.getsockname();peer.sock.close();server.close()
   encoded=peer.key.private_bytes(serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption())
   peer.key=serialization.load_pem_private_key(encoded,password=None)
   peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.bind(address);peer.sock.settimeout(.1)
   server=socket.socket();server.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);server.bind(address);server.listen(4);server.settimeout(20)
   outgoing(1,fixed_packet=3)
   for i,n in enumerate([0,17,65537,64*1024*1024]):outgoing(i);incoming(f'Windows 资料 👋 {i}.bin',n,i)
   outgoing(1,ipdict=True)
   outgoing(0,changed=True)
   for case in ['oversize-in','existing','symlink','race','truncated','header-bad','cancel','timeout','reject','disconnect']:
    incoming(case+'.bin',64*1024**3+1 if case=='oversize-in' else 0 if case=='header-bad' else 1024*1024 if case=='cancel' else 17,case=case)
    if case=='cancel':outgoing(1,fixed_packet=2)
   code=p.wait(timeout=15);output=p.stdout.read().decode();assert code==0,output
   assert (root/'existing.bin').read_bytes()==b'preserve existing'
   assert (root/'race-saved.bin').read_bytes()==b'created during transfer'
   assert not list(root.glob('*.part')) and not list(root.glob('.LanTrans-*'))
   for name in ['truncated','header-bad','cancel','timeout','disconnect']:assert not (root/(name+'-saved.bin')).exists()
   print(output.strip());print('PASS 20 alternating pairs, descending new-offer requests, old-offer isolation, peer restart, reconnect/cancel then resend; wrong FI/identity/signature/CBC/plaintext/key/offset/replay denied; owned .part cleanup; existing target preserved')
  finally:
   if p.poll() is None:p.terminate();p.wait(timeout=5)
   print(p.stdout.read().decode(),flush=True)
   server.close();peer.sock.close()
if __name__=='__main__':main(sys.argv[1])
