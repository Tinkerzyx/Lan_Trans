"""Disposable native image-window oracle; synthetic files/keys/loopback only."""
from FilePeerTests import *
import select,plistlib,shutil
root=Path(sys.argv[1]).resolve();root.mkdir(parents=True,exist_ok=True)
subprocess.run([sys.argv[3],str(root)],check=True);shutil.copyfile(root/'source.png',root/'spoof.jpg')
peer=Harness.__new__(Harness);peer.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);peer.public=None
peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.bind(('127.0.0.1',0));peer.sock.settimeout(.1)
with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:s.bind(('127.0.0.1',0));port=s.getsockname()[1]
peer.target=('127.0.0.1',port);server=socket.socket();server.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);server.bind(peer.sock.getsockname());server.listen(2)
config={'--test-store':str(root/'keys'),'--test-bind':str(port),'--test-target':str(peer.sock.getsockname()[1])}
with (Path(sys.argv[2])/'Contents/Resources/SessionTestConfig.plist').open('wb') as f:plistlib.dump(config,f)
(root/'config.json').write_text(json.dumps({'synthetic':True,'bind':port,'target':peer.sock.getsockname()[1]}))
results={'synthetic':True};current={};seen=set();threads=[];fetched=set()
def record(key,value=True):results[key]=value;(root/'result.json').write_text(json.dumps(results))
def fetch(frame):
 try:
  d=dict(parse(open_envelope(frame,peer.key,peer.public)[0]));raw=d[b'FILE'];i=raw.index(b':');f=dict(parse(b'IP2:'+raw[:i]+b':'+raw[i+1:]+b':Z'));offer=int(d[b'PKT'],16);fi=int(f[b'FI'],16);size=int(f[b'FS'],16);assert int(f[b'FA'],16)==0x01000001
  packet=42000;key=os.urandom(32);body=f'{offer:x}:{fi:x}:900000:{key.hex()}:{packet:x}'.encode();decoder=cryptor(key,packet)
  with socket.create_connection(peer.target,timeout=8) as c:
   c.sendall(cbc(peer,packet,body));start=decoder.update(read(c,4));start+=decoder.update(read(c,int(start,16)-4));actual=decoder.update(read(c,size));assert actual==(root/'source.png').read_bytes();record('outbound_image_sha256',hashlib.sha256(actual).hexdigest())
 except Exception as e:record('outbound_error',str(e))
def serve(conn,offer):
 try:
  with conn:
   conn.settimeout(10);d=dict(parse(open_envelope(readframe(conn),peer.key,peer.public)[0]));packet=int(d[b'PKT'],16);fields=d[b'BODY'].decode().split(':');assert int(fields[0],16)==offer['packet'];mode=int(d[b'CMD'],16);key=bytes.fromhex(fields[4 if mode==0x60 else 3]);encoder=cryptor(key,packet)
   data=b'not an image' if offer['case']=='broken' else (root/'source.png').read_bytes()
   if offer['case']=='cancel':
    conn.sendall(encoder.update(data+b'x'*(32768-len(data))));assert conn.recv(1)==b'';record('cancel_socket_closed')
   else:conn.sendall(encoder.update(data));record('sent_'+offer['case'])
 except (BrokenPipeError,ConnectionResetError):record('cancel_socket_closed')
 except Exception as e:record('inbound_error',str(e))
end=time.monotonic()+900
while time.monotonic()<end and not (root/'stop').exists():
 for case in ['image','broken','cancel']:
  if (root/('offer-'+case)).exists() and case not in seen and peer.public is not None:
   seen.add(case);current={'case':case,'packet':50000+len(seen),'name':{'image':'合成图片 👋.png','broken':'合成损坏.png','cancel':'合成取消图片.png'}[case]};current['size']=1024*1024 if case=='cancel' else 12 if case=='broken' else (root/'source.png').stat().st_size;current['wire']=seal(peer,metadata(current['packet'],current['name'],current['size'],0x01000001));current['next']=0
 if current and time.monotonic()>=current['next']:peer.sock.sendto(current['wire'],peer.target);current['next']=time.monotonic()+1
 ready,_,_=select.select([peer.sock,server],[],[],.05)
 if server in ready:
  conn,_=server.accept();thread=threading.Thread(target=serve,args=(conn,dict(current)),daemon=True);thread.start();threads.append(thread);current={}
 if peer.sock in ready:
  frame,_=peer.sock.recvfrom(65535)
  if frame.startswith(b'IP2:'):
   d=dict(parse(open_envelope(frame,peer.key,peer.public)[0]));packet=int(d[b'PKT'],16);peer.v1(0x21,str(packet).encode())
   if b'FILE' in d and packet not in fetched:fetched.add(packet);thread=threading.Thread(target=fetch,args=(frame,),daemon=True);thread.start();threads.append(thread)
   continue
  fields=frame.split(b':',5);mode=int(fields[4])&255
  if mode in (1,3):peer.v1(3|0x03e40000,b'Synthetic Image Peer')
  elif mode==0x72:
   pub=peer.key.public_key().public_numbers();peer.v1(0x73,f'{CAPS:x}:{pub.e:x}-{pub.n:0512x}'.encode());peer.v1(0x72,b'41d00004')
  elif mode==0x73:
   e,n=fields[5].split(b'\0')[0].split(b':')[1].split(b'-');peer.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
for thread in threads:thread.join(timeout=.2)
peer.sock.close();server.close()
