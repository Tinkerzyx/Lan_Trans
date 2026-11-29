"""Disposable independent peer for native UI observation, never production."""
from pathlib import Path
import json,socket,sys,time
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'chat'))
from ChatPeerTests import Harness,open_envelope,parse
from cryptography.hazmat.primitives.asymmetric import rsa
folder=Path(sys.argv[1]);folder.mkdir(parents=True,exist_ok=True)
p=Harness.__new__(Harness);p.key=rsa.generate_private_key(public_exponent=65537,key_size=2048);p.public=None
p.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);p.sock.bind(('127.0.0.1',0));p.sock.settimeout(.1)
with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as free:free.bind(('127.0.0.1',0));bind=free.getsockname()[1]
p.target=('127.0.0.1',bind)
(folder/'ports.json').write_text(json.dumps({'bind':bind,'target':p.sock.getsockname()[1]}))
seen={};sent=False;received=0;acks=0;end=time.monotonic()+1200
while time.monotonic()<end and not (folder/'stop').exists():
 if not sent and p.public and (folder/'send-inbound').exists():
  frame=p.seal(700,'来自合成回环对端：你好 👋\n中文、表情与换行已保留。'.encode());p.sock.sendto(frame,p.target);sent=True
 try:frame,source=p.sock.recvfrom(65535)
 except socket.timeout:continue
 if source!=p.target:continue
 if not frame.startswith(b'IP2:'):
  f=frame.split(b':',5);mode=int(f[4])&255
  if mode in (1,3):p.v1(3|0x03c00000,b'Windows Loopback TEST')
  elif mode==0x72:p.answer();p.v1(0x72,b'40500004')
  elif mode==0x73:
   caps,key=f[5].split(b'\0')[0].split(b':');e,n=key.split(b'-');p.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
  elif mode==0x21:acks+=1
 else:
  signed,_=open_envelope(frame,p.key,p.public);d=dict(parse(signed));number=int(d[b'PKT'],16)
  if number not in seen:seen[number]=frame;received+=1
  else:p.v1(0x21,str(number).encode())
 (folder/'result.json').write_text(json.dumps({'synthetic':True,'received':received,'receipts_from_mac':acks,'sent_to_mac':sent}))
p.sock.close()
