"""Disposable native-window oracle; all identities/files are synthetic loopback."""
from FilePeerTests import *
import select,plistlib
root=Path(sys.argv[1]).resolve();root.mkdir(parents=True,exist_ok=True)
(root/'UI source 中文.bin').write_bytes(bytes(range(17)))
peer=Harness.__new__(Harness);peer.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);peer.public=None
peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.bind(('127.0.0.1',0));peer.sock.settimeout(.1)
with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as p:p.bind(('127.0.0.1',0));port=p.getsockname()[1]
peer.target=('127.0.0.1',port);server=socket.socket();server.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);server.bind(peer.sock.getsockname());server.listen(2);server.settimeout(8)
config={'--test-store':str(root/'keys'),'--test-bind':str(port),'--test-target':str(peer.sock.getsockname()[1])}
with (Path(sys.argv[2])/'Contents/Resources/SessionTestConfig.plist').open('wb') as f:plistlib.dump(config,f)
(root/'config.json').write_text(json.dumps({'synthetic':True,'bind':port,'target':peer.sock.getsockname()[1]}))
results={'synthetic':True};current={};seen=set();threads=[]
def record(key,value=True):results[key]=value;(root/'result.json').write_text(json.dumps(results))
def fetch(frame):
 try:
  d=dict(parse(open_envelope(frame,peer.key,peer.public)[0]));raw=d[b'FILE'];i=raw.index(b':');f=dict(parse(b'IP2:'+raw[:i]+b':'+raw[i+1:]+b':Z'));offer=int(d[b'PKT'],16);fi=int(f[b'FI'],16);size=int(f[b'FS'],16);packet=42000;key=os.urandom(32);body=f'{offer:x}:{fi:x}:900000:{key.hex()}:{packet:x}'.encode();decoder=cryptor(key,packet)
  with socket.create_connection(peer.target,timeout=8) as c:
   c.sendall(cbc(peer,packet,body));start=decoder.update(read(c,4));h=start+decoder.update(read(c,int(start,16)-4));actual=decoder.update(read(c,size));assert actual==bytes(range(17));record('outbound_sha256',hashlib.sha256(actual).hexdigest())
 except Exception as e:record('outbound_error',str(e))
def serve(conn,offer):
 try:
  with conn:
   conn.settimeout(5);d=dict(parse(open_envelope(readframe(conn),peer.key,peer.public)[0]));pkt=int(d[b'PKT'],16);f=d[b'BODY'].decode().split(':');assert int(f[0],16)==offer['packet'];mode=int(d[b'CMD'],16);key=bytes.fromhex(f[4 if mode==0x60 else 3]);c=cryptor(key,pkt)
   if mode==0x62:conn.sendall(c.update(header(offer['name'],offer['size'])))
   if offer['case']=='save':conn.sendall(c.update(bytes(range(17))));record('inbound_stream_sent')
   elif offer['case']=='fail':conn.sendall(c.update(b'12345'));record('truncated_stream_sent')
   else:
    conn.sendall(c.update(b'x'*32768))
    # Hold stream open, so native cancel is observable without racing completion.
    end=time.monotonic()+90
    while time.monotonic()<end:
     if select.select([conn],[],[],.1)[0] and conn.recv(1)==b'':record('cancel_socket_closed');break
 except (BrokenPipeError,ConnectionResetError):record('cancel_socket_closed')
 except Exception as e:record('inbound_error',str(e))
end=time.monotonic()+900
while time.monotonic()<end and not (root/'stop').exists():
 for case in ['save','cancel','fail']:
  if (root/('offer-'+case)).exists() and case not in seen and peer.public is not None:
   seen.add(case);current={'case':case,'name':{'save':'合成接收 👋.bin','cancel':'合成取消.bin','fail':'合成失败.bin'}[case],'size':1024*1024 if case=='cancel' else 17,'packet':50000+len(seen)};current['wire']=seal(peer,metadata(current['packet'],current['name'],current['size']));current['next']=0
 if current and time.monotonic()>=current['next']:peer.sock.sendto(current['wire'],peer.target);current['next']=time.monotonic()+1
 readers,_,_=select.select([peer.sock,server],[],[],.05)
 if server in readers:
  conn,_=server.accept();thread=threading.Thread(target=serve,args=(conn,dict(current)),daemon=True);thread.start();threads.append(thread);current={}
 if peer.sock in readers:
  b,_=peer.sock.recvfrom(65535)
  if b.startswith(b'IP2:'):
   d=dict(parse(open_envelope(b,peer.key,peer.public)[0]));pkt=int(d[b'PKT'],16);peer.v1(0x21,str(pkt).encode())
   if b'FILE' in d:thread=threading.Thread(target=fetch,args=(b,),daemon=True);thread.start();threads.append(thread)
   continue
  f=b.split(b':',5);mode=int(f[4])&255
  if mode in (1,3):peer.v1(3|0x03e40000,b'Synthetic File Peer')
  elif mode==0x72:
   pub=peer.key.public_key().public_numbers();peer.v1(0x73,f'{CAPS:x}:{pub.e:x}-{pub.n:0512x}'.encode());peer.v1(0x72,b'41d00004')
  elif mode==0x73:
   e,n=f[5].split(b'\0')[0].split(b':')[1].split(b'-');peer.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
for thread in threads:thread.join(timeout=.2)
peer.sock.close();server.close()
