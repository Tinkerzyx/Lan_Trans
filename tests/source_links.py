"""Follow source junctions as content; reject ancestor cycles before and during TCP."""
import concurrent.futures
import contextlib
import json
import os
from pathlib import Path
import subprocess
import stat
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from instances import available_port
from native_api import NativeEngine


def junction(path, target):
    subprocess.run(['cmd', '/c', 'mklink', '/J', str(path), str(target)],
                   check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def main():
    engine = NativeEngine()
    port, remote_port = available_port(), available_port()
    while remote_port == port:
        remote_port = available_port()
    env = dict(os.environ, LANTRANS_ENGINE_PATH=os.environ['LANTRANS_PEER_ENGINE_PATH'])
    remote = subprocess.Popen([sys.executable, str(Path(__file__).with_name('instances.py')), '--peer', str(remote_port)],
                              env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding='utf-8')
    reader = concurrent.futures.ThreadPoolExecutor(max_workers=1)
    def response():
        line = reader.submit(remote.stdout.readline).result(timeout=20)
        assert line, remote.stderr.read()
        return json.loads(line)
    def peer(operation, *args):
        remote.stdin.write(json.dumps(dict(operation=operation, arguments=[str(a) for a in args]))+'\n')
        remote.stdin.flush()
        return ET.fromstring(response()['xml'])
    def wait(condition):
        end = time.monotonic()+25
        while time.monotonic()<end:
            value=condition()
            if value:
                return value
            time.sleep(.05)
        raise AssertionError('Source junction transfer timed out')
    def message(call, body):
        return next((m for m in call('STATE').find('messages') if m.findtext('body') == body), None)
    try:
        assert response()['ready']
        assert engine.start(port).get('ok')=='1'
        mine, other=engine.call('STATE').get('deviceId'), peer('STATE').get('deviceId')
        engine.call('DISCOVER','127.0.0.1',remote_port)
        peer('DISCOVER','127.0.0.1',port)
        wait(lambda:any(h.get('id')==other for h in engine.call('STATE').find('hosts')))
        wait(lambda:any(h.get('id')==mine for h in peer('STATE').find('hosts')))
        # Keep synthetic fixtures under build for post-failure inspection.
        with contextlib.nullcontext(tempfile.mkdtemp(prefix='source-links-', dir=Path(__file__).resolve().parents[1]/'build')) as temp:
            root=Path(temp)
            source=root/'选择目录'; source.mkdir()
            target=root/'external'; (target/'deep').mkdir(parents=True)
            (target/'empty').mkdir()
            payload=b'actual linked file bytes\0'+bytes(range(256))*13
            (target/'deep'/'data.bin').write_bytes(payload)
            for name in ('first','second','third'):
                junction(source/name,target)
            expected=len(payload)*3
            assert int(engine.call('INSPECT',source).get('bytes'))==expected
            assert int(engine.call('INSPECT',source/'first').get('bytes'))==len(payload)
            for reverse in (False,True):
                send,receive,identity=(peer,engine.call,mine) if reverse else (engine.call,peer,other)
                body='linked-source-'+str(reverse)
                assert send('SEND',identity,body,'0',source).get('ok')=='1'
                offer=wait(lambda:message(receive,body))
                assert offer.get('encrypted')=='1' and int(offer.get('totalBytes'))==expected
                dest=root/('saved-'+str(reverse));dest.mkdir()
                assert receive('RECEIVE',offer.get('id'),dest).get('ok')=='1'
                wait(lambda:message(receive,body).get('transfer') in ('complete','error'))
                assert message(receive,body).get('transfer')=='complete'
                assert int(message(receive,body).get('bytes'))==expected
                for name in ('first','second','third'):
                    saved=dest/source.name/name
                    assert not os.lstat(saved).st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT
                    assert (saved/'deep'/'data.bin').read_bytes()==payload
                    assert (saved/'empty').is_dir()
            print('PASS three sibling junctions materialize all content at each entry; exact totals and encrypted TCP both directions',flush=True)
            # Top-level selected junction also preserves its selected name.
            body='root-junction'
            assert engine.call('SEND',other,body,'0',source/'first').get('ok')=='1'
            offer=wait(lambda:message(peer,body)); dest=root/'root-saved';dest.mkdir()
            peer('RECEIVE',offer.get('id'),dest)
            wait(lambda:message(peer,body).get('transfer')=='complete')
            assert (dest/'first'/'deep'/'data.bin').read_bytes()==payload
            junction(target/'back',source)
            error=engine.call('INSPECT',source)
            assert error.get('ok')=='0' and '循环' in error.get('error') and 'back' in error.get('error')
            assert engine.call('SEND',other,'cycle-rejected','0',source).get('ok')=='0'
            os.rmdir(target/'back')
            # Mutation AFTER a successful preflight must still stop in the actual producer.
            body='late-cycle'
            assert engine.call('SEND',other,body,'0',source).get('ok')=='1'
            offer=wait(lambda:message(peer,body))
            junction(target/'back',source)
            dest=root/'late-saved';dest.mkdir()
            peer('RECEIVE',offer.get('id'),dest)
            wait(lambda:message(peer,body).get('transfer')=='error')
            wait(lambda:message(engine.call,body).get('transfer')=='error')
            assert '循环' in message(engine.call,body).get('transferError','')
            os.rmdir(target/'back')
            missing=root/'broken-target';missing.mkdir()
            junction(source/'broken',missing);missing.rmdir()
            error=engine.call('INSPECT',source)
            assert error.get('ok')=='0' and 'broken' in error.get('error') and '系统错误' in error.get('error')
            os.rmdir(source/'broken')
            assert int(engine.call('INSPECT',source).get('bytes'))==expected
            print('PASS ancestor cycle rejected with location, late TCP cycle aborts, broken target reported and scan recovers',flush=True)
    finally:
        engine.stop(); remote.stdin.close()
        try: remote.wait(timeout=10)
        except subprocess.TimeoutExpired: remote.kill();remote.wait(timeout=5)
        reader.shutdown(wait=False)

if __name__=='__main__':
    main()
