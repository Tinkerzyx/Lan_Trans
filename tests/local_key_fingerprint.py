"""Compare the local fingerprint helper to an actual Windows engine, no key logs."""
import hashlib
import json
from pathlib import Path
import socket
import subprocess
import threading
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives import serialization
import integration as win


def main():
    script = Path(__file__).resolve().parents[1]/'tools/Get-Local-Chat-Fingerprint.ps1'
    win.start()
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as peer:
        peer.bind(('127.0.0.1', 0))
        win.send(peer, 0x72 | 0x2000, '40500004')
        response, _ = win.receive(peer, 0x73)
        _, body = response[5].split(b'\0')[0].split(b':')
        exponent, modulus = body.split(b'-')
        public = rsa.RSAPublicNumbers(int(exponent,16), int(modulus,16)).public_key()
        der = public.public_bytes(serialization.Encoding.DER, serialization.PublicFormat.PKCS1)
        result = subprocess.run(['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File',str(script),'-Port',str(win.PORT),'-AsJson'],capture_output=True,text=True,timeout=12)
        assert result.returncode == 0, 'fingerprint helper failed (values withheld)'
        report = json.loads(result.stdout)
        assert report['algorithm']=='SHA256-PKCS1-DER' and report['port']==win.PORT
        assert report['fingerprint']==hashlib.sha256(der).hexdigest(), 'helper differs from independent PKCS1 DER'
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as silent:
        silent.bind(('127.0.0.1',0))
        result = subprocess.run(['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File',str(script),'-Port',str(silent.getsockname()[1]),'-TimeoutSeconds','1','-AsJson'],capture_output=True,text=True,timeout=5)
        assert result.returncode != 0 and not result.stdout.strip(), 'silent port must not print a fingerprint'
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as server, socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as unrelated:
        server.bind(('127.0.0.1',0));server.settimeout(.1)
        unrelated.bind(('127.0.0.1',0));stop=threading.Event()
        valid=b'1:1:TEST:LOCAL:115:40500004:10001-'+modulus+b'\0'
        def reply():
            while not stop.is_set():
                try:_,address=server.recvfrom(4096)
                except socket.timeout:continue
                unrelated.sendto(valid,address)
                server.sendto(valid.replace(b':10001-',b':3-'),address)
                server.sendto(b'1:1:TEST:LOCAL:115:broken\0',address)
        worker=threading.Thread(target=reply);worker.start()
        try:
            result=subprocess.run(['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File',str(script),'-Port',str(server.getsockname()[1]),'-TimeoutSeconds','1','-AsJson'],capture_output=True,text=True,timeout=5)
            assert result.returncode!=0 and not result.stdout.strip(), 'wrong source/invalid key must not print a fingerprint'
        finally:stop.set();worker.join(2)
    print('PASS local fingerprint matches actual Windows key via independent DER/SHA256; silent/malformed/unrelated replies fail without value')


if __name__=='__main__':
    try:
        main()
    finally:
        win.stop()
