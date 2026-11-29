"""Independent encrypted image peer for the real Swift model and C session.
All files/keys/endpoints are temporary synthetic fixtures. No Pillow/runtime deps.
"""
from FilePeerTests import *
import shutil,struct,zlib

def main(binary,generator):
 with tempfile.TemporaryDirectory(prefix='lantrans-images-') as tmp:
  root=Path(tmp).resolve();subprocess.run([generator,str(root)],check=True)
  shutil.copyfile(root/'source.png',root/'limit.png')
  with (root/'limit.png').open('r+b') as f:f.truncate(50*1024*1024)
  (root/'empty.png').write_bytes(b'');(root/'corrupt.png').write_bytes(b'not an image')
  (root/'unsupported.txt').write_bytes(b'ordinary');shutil.copyfile(root/'source.png',root/'spoof.jpg')
  (root/'source-link.png').symlink_to(root/'source.png')
  with (root/'oversize.png').open('wb') as f:f.truncate(50*1024*1024+1)
  # Valid IHDR/CRC with excessive dimensions: reject metadata before decompression.
  png=bytearray((root/'source.png').read_bytes());png[16:24]=struct.pack('>II',40000,40000);png[29:33]=struct.pack('>I',zlib.crc32(png[12:29])&0xffffffff);(root/'huge.png').write_bytes(png)
  png[16:24]=struct.pack('>II',5000,10000);png[29:33]=struct.pack('>I',zlib.crc32(png[12:29])&0xffffffff);(root/'pixel-budget.png').write_bytes(png)
  peer=Harness.__new__(Harness);peer.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);peer.public=None
  peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.bind(('127.0.0.1',0));peer.sock.settimeout(.1)
  with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:s.bind(('127.0.0.1',0));port=s.getsockname()[1]
  peer.target=('127.0.0.1',port);server=socket.socket();server.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);server.bind(peer.sock.getsockname());server.listen(4);server.settimeout(20)
  process=subprocess.Popen([binary,'--test-store',str(root/'keys'),'--test-bind',str(port),'--test-target',str(peer.sock.getsockname()[1]),'--images',str(root)],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
  def pump():
   try:frame,source=peer.sock.recvfrom(65535)
   except socket.timeout:return None
   assert source==peer.target
   if frame.startswith(b'IP2:'):
    message=dict(parse(open_envelope(frame,peer.key,peer.public)[0]));peer.v1(0x21,str(int(message[b'PKT'],16)).encode());return message
   fields=frame.split(b':',5);mode=int(fields[4])&255
   if mode in (1,3):peer.v1(3|0x03e40000,b'Image oracle')
   elif mode==0x72:
    pub=peer.key.public_key().public_numbers();peer.v1(0x73,f'{CAPS:x}:{pub.e:x}-{pub.n:0512x}'.encode());peer.v1(0x72,b'41d00004')
   elif mode==0x73:
    e,n=fields[5].split(b'\0')[0].split(b':')[1].split(b'-');peer.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
   return None
  def wait_offer():
   end=time.monotonic()+20
   while time.monotonic()<end:
    message=pump()
    if message and b'FILE' in message:return message
    if process.poll() is not None:raise AssertionError(process.stdout.read().decode())
   raise AssertionError('image offer timeout')
  def outgoing(extension,packet):
   message=wait_offer();offer=int(message[b'PKT'],16);raw=message[b'FILE'];colon=raw.index(b':');meta=dict(parse(b'IP2:'+raw[:colon]+b':'+raw[colon+1:]+b':Z'))
   assert int(meta[b'FA'],16)==0x01000001 and meta[b'FN'].decode()=='source.'+extension
   data=(root/('source.'+extension)).read_bytes();assert int(meta[b'FS'],16)==len(data)
   key=os.urandom(32);file_id=int(meta[b'FI'],16);body=f'{offer:x}:{file_id:x}:900000:{key.hex()}:{packet:x}'.encode();decoder=cryptor(key,packet)
   with socket.create_connection(peer.target,timeout=8) as connection:
    request=cbc(peer,packet,body);connection.sendall(request[:17]);connection.sendall(request[17:]);prefix=decoder.update(read(connection,4));header_bytes=prefix+decoder.update(read(connection,int(prefix,16)-4));assert int(header_bytes.split(b':')[3],16)&0x01000000
    actual=decoder.update(read(connection,len(data)));assert actual==data
   print('PASS Mac image FA + Windows-style CBC/CTR exact bytes',extension,len(data),hashlib.sha256(data).hexdigest(),flush=True)
  counter=30000
  def incoming(name,data,attribute=0x01000001,declared=None,invalid=False,cancel=False):
   nonlocal counter
   counter+=1;offer=counter;size=len(data) if declared is None else declared
   wire=seal(peer,metadata(offer,name,size,attribute));peer.sock.sendto(wire,peer.target)
   # Wait for notification ACK; never equate it to a completed file save.
   end=time.monotonic()+8
   while time.monotonic()<end:
    try:frame,_=peer.sock.recvfrom(65535)
    except socket.timeout:peer.sock.sendto(wire,peer.target);continue
    if not frame.startswith(b'IP2:') and frame.split(b':',5)[4]==b'33' and frame.split(b':',5)[5].split(b'\0')[0]==str(offer).encode():break
   else:raise AssertionError('image notification not acknowledged')
   if invalid:time.sleep(.15);return
   connection,_=server.accept()
   with connection:
    connection.settimeout(8);request=dict(parse(open_envelope(readframe(connection),peer.key,peer.public)[0]));packet=int(request[b'PKT'],16);fields=request[b'BODY'].decode().split(':');assert int(fields[0],16)==offer
    mode=int(request[b'CMD'],16);key=bytes.fromhex(fields[4 if mode==0x60 else 3]);encoder=cryptor(key,packet)
    if mode==0x62:connection.sendall(encoder.update(header(name,size)))
    if cancel:
     connection.sendall(encoder.update(data[:32768]));assert connection.recv(1)==b'';return
    for offset in range(0,len(data),997):connection.sendall(encoder.update(data[offset:offset+997]))
   target=root/('saved.'+name.split('.')[-1] if name.startswith('incoming.') else 'ordinary-saved.png' if name=='ordinary.png' else 'saved-'+name)
   end=time.monotonic()+3
   while not target.exists() and time.monotonic()<end:time.sleep(.01)
   assert target.read_bytes()==data
   print('PASS received exact image/file bytes',name,len(data),hashlib.sha256(data).hexdigest(),flush=True)
  try:
   for extension,packet in [('png',900000),('jpg',17),('gif',800000),('bmp',3)]:
    outgoing(extension,packet);incoming('incoming.'+extension,(root/('source.'+extension)).read_bytes())
   incoming('ordinary.png',(root/'source.png').read_bytes(),attribute=1)
   incoming('zero.png',b'',invalid=True)
   incoming('over.png',b'',declared=50*1024*1024+1,invalid=True)
   incoming('wrong.txt',b'not image',invalid=True)
   incoming('broken.png',b'not an image')
   incoming('huge-in.png',(root/'huge.png').read_bytes())
   incoming('spoof-in.jpg',(root/'source.png').read_bytes())
   incoming('cancel-image.png',(root/'source.png').read_bytes()+b'x'*(1024*1024),cancel=True)
   code=process.wait(timeout=10);output=process.stdout.read().decode();assert code==0,output
   assert not list(root.glob('.LanTrans-*')) and not (root/'cancel-image-saved.png').exists()
   print(output.strip());print('PASS image bytes preserved, preview failures retain saved files, cancelled image has no final/part residue')
  finally:
   if process.poll() is None:process.terminate();process.wait(timeout=5)
   print(process.stdout.read().decode(),flush=True);server.close();peer.sock.close()
if __name__=='__main__':main(sys.argv[1],sys.argv[2])
