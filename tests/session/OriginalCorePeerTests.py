"""Actual Swift transport/model and C bridge against independent crypto peer."""
from pathlib import Path
import socket,subprocess,sys,tempfile,time
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'chat'))
from ChatPeerTests import Harness,LOCAL,REMOTE,CAPS,open_envelope,parse
from OriginalCoreFileOracle import FileOracle
from OriginalCoreWindowsFileOracle import WindowsFileOracle
from OriginalCoreDirectoryOracle import DirectoryOracle
from OriginalCoreImageOracle import ImageOracle
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives import serialization

def main(binary):
 with tempfile.TemporaryDirectory(prefix='lantrans-swift-session-') as tmp:
  root=Path(tmp).resolve();subprocess.run(['build/ipmsg-core/make-images',str(root/'images')],check=True);peer=Harness.__new__(Harness)
  peer.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);peer.public=None
  peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.setsockopt(socket.SOL_SOCKET,socket.SO_SNDBUF,131072);peer.sock.bind(('127.0.0.1',0));peer.sock.settimeout(.1)
  with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as port:port.bind(('127.0.0.1',0));bind=port.getsockname()[1]
  peer.target=('127.0.0.1',bind)
  (root/'peer.der').write_bytes(peer.key.public_key().public_bytes(serialization.Encoding.DER,serialization.PublicFormat.PKCS1))
  files=FileOracle(peer,root);legacy=WindowsFileOracle(peer);directories=DirectoryOracle(peer,root,files.server);images=ImageOracle(peer,root,files.server)
  p=subprocess.Popen([binary,'--test-peer-key',str(root/'peer.der'),'--test-store',str(root/'keys'),'--test-bind',str(bind),'--test-target',str(peer.sock.getsockname()[1])],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
  seen={};replied=set();incoming_round=0;public=None;checked_stage=0;contender=None;last_presence=0;end=time.monotonic()+420;output=None
  try:
   while p.poll() is None and time.monotonic()<end:
    files.pump();directories.pump();images.pump()
    # This longer file/image suite must keep its independent peer present.
    # Deliberate capability withdrawals remain withdrawn until explicit restore.
    if checked_stage==4 and (root/'image-phase').exists() and time.monotonic()-last_presence>=5:
     capable=not directories.offline and not (images.revoked and not images.restored)
     name=b'Independent Windows-like peer'
     peer.v1(3|(0x03e40000 if capable else 0x03c00000),name);last_presence=time.monotonic()
    if checked_stage==0 and (root/'checked-start').exists():
     contender=socket.socket(socket.AF_INET,socket.SOCK_STREAM);contender.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);contender.bind(('127.0.0.1',bind));contender.listen(1)
     peer.v1(3|0x03e40000,b'Independent Windows-like peer')
     n=peer.key.public_key().public_numbers();peer.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode());checked_stage=1
     (root/'checked-conflict').touch()
    if checked_stage==1 and (root/'checked-release').exists():
     contender.close();contender=None;checked_stage=2
    if checked_stage==2 and (root/'checked-revoke').exists():
     peer.v1(3|0x03c00000,b'Independent Windows-like peer');checked_stage=3
    if checked_stage==3 and (root/'checked-restore').exists():
     peer.v1(3|0x03e40000,b'Independent Windows-like peer')
     n=peer.key.public_key().public_numbers();peer.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode());checked_stage=4

    try:frame,source=peer.sock.recvfrom(65535)
    except socket.timeout:continue
    assert source==peer.target
    if not frame.startswith(b'IP2:'):
     f=frame.split(b':',5);mode=int(f[4])&255
     legacy.observe(frame)
     if mode in (1,3):peer.v1(3|(0x03e40000 if checked_stage in (1,2,4) and not directories.offline and not (images.revoked and not images.restored) else 0x03c00000),b'Independent Windows-like peer')
     elif mode==0x72:
      if checked_stage:
       n=peer.key.public_key().public_numbers();peer.v1(0x73,f'65920006:{n.e:X}-{n.n:0512X}'.encode())
      else:peer.answer()
      peer.v1(0x72,b'40500004')
     elif mode==0x73:
      caps,k=f[5].split(b'\0')[0].split(b':');e,n=k.split(b'-');value=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
      if public is not None:assert public.public_numbers()==value.public_numbers()
      public=value;peer.public=value
     continue
    assert public is not None
    signed,_=open_envelope(frame,peer.key,public);d=dict(parse(signed));packet=int(d[b'PKT'],16)
    if b'FILE' in d:
     directories.download(d);images.download(d);legacy.download(d);continue # only named matrix fixtures authorize an outgoing read
    if packet not in seen:
     expected=['Swift 界面模型 👋\n第二行','Swift 重连 👋\n第二轮','conflict text receipt','timeout draft'][len(seen)].encode()
     assert d[b'BODY']==expected,'complete UTF8/LF body mismatch'
     seen[packet]=frame
     continue # withhold initial receipt, require identical cached retry
    assert seen[packet]==frame
    if len(seen)>=4:continue # timeout case: never acknowledge
    peer.v1(0x21,str(packet).encode())
    if packet in replied:continue
    replied.add(packet)
    if len(seen)==3:continue # conflict test needs only a real outgoing receipt
    incoming_round+=1
    text='独立对端 👋\n'+('第一轮' if incoming_round==1 else '第二轮')
    incoming=peer.seal(100+incoming_round,text.encode());peer.sock.sendto(incoming,peer.target);peer.sock.sendto(incoming,peer.target)
    seen[packet]=frame
   code=p.wait(timeout=5);output=p.stdout.read().decode()
   assert code==0,output
   assert len(seen)==4 and 'PASS actual Swift original-core' in output
   assert files.saved==4 and files.stage==7, 'raw plus checked and reused-ID saves required'
   assert images.saved==8 and len(images.downloaded)==8, 'four real formats both directions and sender encodings required'
   assert directories.stage==4 and directories.requests==4, 'checked directory receive scenarios required'
   assert directories.downloaded=={'outgoing-base64-folder','outgoing-hex-folder','outgoing-cancel-folder','outgoing-stall-folder','outgoing-slow-folder'}, 'both directory sender encodings, active cancel and stalled receiver required'
   assert legacy.completed=={f'request-{encoding}-{mode}-{size}.json' for encoding in ('base64','hex') for mode in ('60','62') for size in (0,900)}, 'complete authenticated encoding/mode/size matrix required'
   print(output.strip())
  finally:
   if p.poll() is None:
    p.terminate();p.wait(timeout=5)
   if output is None:
    print("Swift child exit:",p.returncode,flush=True)
    print(p.stdout.read().decode(errors="replace"),flush=True)
   if contender is not None:contender.close()
   directories.close();files.close();peer.sock.close()
if __name__=='__main__':main(sys.argv[1])
