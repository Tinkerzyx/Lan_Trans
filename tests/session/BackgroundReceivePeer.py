"""Real original-core/Swift unselected inbox, signed encrypted loopback offers only."""
from pathlib import Path
import sys,socket,subprocess,tempfile,time,os
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'chat'))
from ChatPeerTests import Harness,LOCAL,REMOTE,open_envelope,parse,Cipher,algorithms,modes
from OriginalCoreFileOracle import FileOracle
from cryptography.hazmat.primitives.asymmetric import rsa

def run(binary,root,key,repeat,negative=None):
 peer=Harness.__new__(Harness);peer.key=key;peer.public=None
 peer.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);peer.sock.bind(('127.0.0.1',0));peer.sock.settimeout(.04)
 with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:s.bind(('127.0.0.1',0));bind=s.getsockname()[1]
 peer.target=('127.0.0.1',bind)
 oracle=FileOracle(peer,root);oracle.stage=0;oracle.names=['auto.png'];oracle.attribute=b'1000001';oracle.payload=(root/'images/source.png').read_bytes()
 args=[binary,'--root',str(root),'--test-store',str(root.parent/('keys-reject' if negative=='reject' else 'keys')),'--test-bind',str(bind),'--test-target',str(peer.sock.getsockname()[1])]
 if repeat:args+=['--repeat']
 if negative:args+=['--'+negative]
 p=subprocess.Popen(args,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
 phase=0;wire=None;last=0;end=time.monotonic()+80;advertised=False;requests=0
 try:
  while p.poll() is None and time.monotonic()<end:
   try:
    frame,address=peer.sock.recvfrom(60000)
    if not frame.startswith(b'IP2:'):
     parts=frame.split(b':',5);mode=int(parts[4])&255
     if mode in (1,3,4):
      if int(parts[4])&0x00200000:advertised=True
      peer.v1(3|0x03e40000,b'Background Sender');peer.v1(0x72,b'40500004')
     elif mode==0x72:
      numbers=peer.key.public_key().public_numbers();peer.v1(0x73,f'65920006:{numbers.e:X}-{numbers.n:0512X}'.encode())
     elif mode==0x73:
      caps,data=parts[5].split(b'\0')[0].split(b':');e,n=data.split(b'-');peer.public=rsa.RSAPublicNumbers(int(e,16),int(n,16)).public_key()
   except socket.timeout:pass
   if advertised and peer.public is not None and wire is None:wire=oracle.offer(0x993300+phase)
   if phase==0 and (root/'image-done').exists():
    phase=1;oracle.names=['ordinary.png'];oracle.attribute=b'1';oracle.payload=b'ordinary-file';wire=oracle.offer(0x993301)
   if phase==1 and (root/'ordinary-done').exists():
    phase=2;oracle.names=['目录 资料 👋'];oracle.directory=True;oracle.expected_total=65575;oracle.attribute=b'2'
    rows={}
    for line in (Path(__file__).parents[1]/'protocol/windows-directory-stream-reference.txt').read_text().splitlines():
     if line and not line.startswith('#'):k,v=line.split(' ',1);rows[k]=bytes.fromhex(v)
    oracle.payload=rows['tree.stream'];wire=oracle.offer(0x993302)
   now=time.monotonic()
   if wire is not None and now-last>.25:peer.sock.sendto(wire,peer.target);last=now
   try:connection,_=oracle.server.accept()
   except BlockingIOError:continue
   requests+=1
   with connection:
    assert repeat or (root/'consent-visible').exists(),'TCP before device consent'
    if phase==1:assert (root/'manual-authorized').exists(),'ordinary file auto-saved'
    if phase==2:assert (root/'directory-authorized').exists(),'directory auto-saved'
    connection.settimeout(4);frame=bytearray()
    while True:
     b=connection.recv(1);assert b and len(frame)<60000;frame.extend(b);colon=frame.find(b':',4)
     if frame.startswith(b'IP2:') and colon>0 and len(frame)==colon+1+int(frame[4:colon],16)+2:break
    signed,_=open_envelope(bytes(frame),peer.key,peer.public);fields=dict(parse(signed));assert fields[b'UID']==LOCAL.encode()
    body=fields[b'BODY'].split(b':');assert int(body[0],16)==0x993300+phase
    session=bytes.fromhex(body[3 if phase==2 else 4].decode());packet=int(fields[b'PKT'],16)
    encoder=Cipher(algorithms.AES(session),modes.CTR(str(packet).encode().ljust(16,b'\0'))).encryptor()
    encrypted=encoder.update(oracle.payload)+encoder.finalize()
    if phase==1:
     connection.sendall(encrypted[:1])
     deadline=time.monotonic()+8
     while not (root/'switched-during-receive').exists() and time.monotonic()<deadline:time.sleep(.01)
     assert (root/'switched-during-receive').exists(),'conversation switch during in-flight receive did not finish'
     connection.sendall(encrypted[1:])
    else:connection.sendall(encrypted)
    wire=None
  if p.poll() is None:p.kill();raise AssertionError('background fixture deadline')
  output=p.communicate(timeout=3)[0].decode();print(output);assert p.returncode==0 and requests==(0 if negative else 3) and advertised,output
 finally:
  if p.poll() is None:p.kill();p.wait()
  oracle.close();peer.sock.close()

def main(binary):
 with tempfile.TemporaryDirectory(prefix='lantrans-background-') as tmp:
  root=Path(tmp).resolve();key=rsa.generate_private_key(public_exponent=65537,key_size=2048)
  for i in range(2):
   work=root/str(i);work.mkdir();subprocess.run(['build/ipmsg-core/make-images',str(work/'images')],check=True)
   run(binary,work,key,i==1)
  for negative in ['reject','changed-key']:
   work=root/negative;work.mkdir();subprocess.run(['build/ipmsg-core/make-images',str(work/'images')],check=True)
   changed=rsa.generate_private_key(public_exponent=65537,key_size=2048)
   run(binary,work,changed,False,negative)
if __name__=='__main__':main(sys.argv[1])
