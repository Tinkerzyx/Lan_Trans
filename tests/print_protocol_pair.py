import base64, concurrent.futures, json, os, subprocess, sys, tempfile, time
from pathlib import Path
import xml.etree.ElementTree as ET
from instances import available_port
from native_api import NativeEngine

def main():
    engine=NativeEngine(); port,other=available_port(),available_port()
    environment=dict(os.environ,LANTRANS_ENGINE_PATH=os.environ['LANTRANS_PEER_ENGINE_PATH'])
    peer=subprocess.Popen([sys.executable,str(Path(__file__).with_name('instances.py')),'--peer',str(other)],env=environment,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,encoding='utf-8')
    pool=concurrent.futures.ThreadPoolExecutor(max_workers=1)
    def response():
        line=pool.submit(peer.stdout.readline).result(timeout=20)
        assert line,peer.stderr.read()
        return json.loads(line)
    def call(op,*args):
        peer.stdin.write(json.dumps({'operation':op,'arguments':[str(a) for a in args]})+'\n');peer.stdin.flush();return ET.fromstring(response()['xml'])
    def wait(predicate):
        until=time.monotonic()+25
        while time.monotonic()<until:
            value=predicate()
            if value is not None and value is not False:return value
            time.sleep(.1)
        raise AssertionError('Print wire condition timed out')
    try:
        assert response()['ready'];assert engine.start(port).get('ok')=='1'
        engine.call('POLICY','off');call('POLICY','image')
        engine.call('DISCOVER','127.0.0.1',other);call('DISCOVER','127.0.0.1',port)
        target=wait(lambda:next((n for n in engine.call('STATE').find('hosts') if n.get('port')==str(other) and n.get('printImages')=='1'),None)).get('id')
        me=engine.call('STATE').get('deviceId')
        wait(lambda:next((n for n in call('STATE').find('hosts') if n.get('id')==me and n.get('printProtocol')=='1'),None))
        body='<lan-print v="1" kind="request" id="'+('c'*32)+'" packet="100" quality="standard" hash="'+('d'*64)+'" />'
        assert engine.call('CONTROL',target,body,'').get('ok')=='1'
        incoming=wait(lambda:next((n for n in call('STATE').find('messages') if n.get('direction')=='in' and n.get('kind')=='control'),None))
        assert incoming.get('encrypted')=='1' and incoming.get('signed')=='1',ET.tostring(incoming,encoding='unicode')
        assert incoming.findtext('body')==body
        call('RELEASE_CONTROLS',incoming.get('id'))
        assert not any(n.get('id')==incoming.get('id') for n in call('STATE').find('messages'))
        with tempfile.TemporaryDirectory(prefix='LanTrans-print-wire-') as directory:
            path=Path(directory)/'repair.png';data=base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII=');path.write_bytes(data)
            assert engine.call('CONTROL',target,body.replace('request','repair'),path).get('ok')=='1'
            repair=wait(lambda:next((n for n in call('STATE').find('messages') if n.get('direction')=='in' and n.get('kind')=='repair'),None))
            assert repair.get('signed')=='1' and repair.get('encrypted')=='1'
            call('RELEASE_CONTROLS',repair.get('id'))
            assert any(n.get('id')==repair.get('id') for n in call('STATE').find('messages')), 'active repair must not be released'
            dest=Path(directory)/'received';dest.mkdir();assert call('RECEIVE',repair.get('id'),dest).get('ok')=='1'
            wait(lambda:next(n for n in call('STATE').find('messages') if n.get('id')==repair.get('id')).get('transfer')=='complete')
            assert (dest/path.name).read_bytes()==data
            call('RELEASE_CONTROLS',repair.get('id'))
            assert not any(n.get('id')==repair.get('id') for n in call('STATE').find('messages'))
        call('POLICY','off')
        wait(lambda:next((n for n in engine.call('STATE').find('hosts') if n.get('id')==target and n.get('printImages')=='0'),None))
        call('STOP')
        # Stop without waiting for discovery expiry: this models a request interrupted before ACK.
        queued=engine.call('CONTROL',target,body,'')
        assert queued.get('ok')=='1',ET.tostring(queued,encoding='unicode')
        packet=queued.get('packet')
        engine.stop();assert engine.start(port).get('ok')=='1'
        recovered=wait(lambda:next((n for n in engine.call('STATE').find('messages') if n.get('id')=='s-'+packet+'-'+target),None))
        assert recovered.get('kind')=='control','recovered print command must stay hidden'
        print('PASS real encrypted/signed hidden print control, capability advertisement/revocation, exact-byte TCP repair, consumed-control release and hidden queue recovery')
    finally:
        engine.stop();peer.stdin.close()
        try:peer.wait(timeout=10)
        except subprocess.TimeoutExpired:peer.kill();peer.wait(timeout=5)
        pool.shutdown(wait=False)
if __name__=='__main__':main()
