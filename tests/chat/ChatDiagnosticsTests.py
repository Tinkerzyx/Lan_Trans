"""Diagnostic/recovery process tests; isolated loopback and temporary stores only."""
import hashlib
from pathlib import Path
import re
import socket
import subprocess
import sys
import tempfile
import time
from ChatPeerTests import Harness, LOCAL, REMOTE, open_envelope, parse


def wait_output(h,text,timeout=6,count=1):
    end=time.monotonic()+timeout
    while time.monotonic()<end:
        if sum(text in line for line in h.lines)>=count:return
        assert h.p.poll() is None, 'process exited before diagnostic state: '+text
        time.sleep(.02)
    raise AssertionError('diagnostic output timed out: '+text)


def report_fields(path):
    rows=[line.split('=',1) for line in path.read_text().splitlines()]
    result=dict(rows);assert len(rows)==len(result)
    return result


def check_report(h,fields=None):
    r=fields or report_fields(h.report)
    assert r['schema_version']=='2' and r['current_stage']=='exiting' and r['report_complete']=='1'
    assert r['windows_ui']=='not_observed'
    count=sum(int(v) for k,v in r.items() if k.startswith('packet.'))
    assert count==int(r['datagrams_received'])
    assert count==sum(int(r[k]) for k in ('datagrams_accepted','datagrams_ignored','datagrams_rejected'))
    assert r['rejected']==r['datagrams_rejected']
    assert sum(int(v) for k,v in r.items() if k.startswith('stage_') and k.endswith('_ms'))==int(r['elapsed_ms'])
    events=[r[f'event.{i}'].split(',') for i in range(int(r['diagnostic_events']))]
    assert len(events)<=32 and all(len(e)==7 for e in events)
    times=[int(e[0]) for e in events];assert times==sorted(times)
    text=h.report.read_text()
    assert 'LT3-' not in text and LOCAL not in text and REMOTE not in text
    assert '127.0.0.1' not in text and 'offline-pending' not in text and 'recover-line' not in text
    return r


def fetch_public(h):
    h.v1(0x72,b'40500004')
    deadline=time.monotonic()+5
    while h.public is None and time.monotonic()<deadline:h.pump()
    assert h.public is not None


def send_and_deliver(h,text):
    old=sum('送达 #' in x for x in h.lines)
    h.line(text)
    envelope=h.receive(lambda r:isinstance(r,bytes))
    signed,_=open_envelope(envelope,h.key,h.public);d=dict(parse(signed))
    assert d[b'BODY'].decode()==text
    number=int(d[b'PKT'],16);h.v1(0x21,str(number).encode())
    wait_output(h,'送达 #',count=old+1)
    return number


def incoming(h,number,text):
    h.sock.sendto(h.seal(number,text.encode()),h.target)
    h.receive(lambda r:r==('receipt',number))


def phase_tests(binary,base):
    invalid_report=base/'invalid-input-report.txt'
    result=subprocess.run([binary,'invalid-ip','1000',str(invalid_report),str(base/'must-not-exist'),LOCAL,'12345','12346'],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    assert result.returncode==1
    invalid=report_fields(invalid_report)
    assert invalid['error_code']=='input_ipv4_invalid' and invalid['last_success_stage']=='none' and invalid['exit_from_stage']=='startup'
    assert not (base/'must-not-exist').exists()
    h=Harness(binary,base/'silent',duration=2000)
    try:
        assert h.p.wait(timeout=5)==3
        r=check_report(h)
        assert r['reason']=='deadline' and r['exit_from_stage']=='discovery'
        assert r['last_success_stage']=='socket' and r['ever_ready']=='0'
        assert r['datagrams_received']=='0' and int(r['stage_discovery_ms'])>0 and int(r['elapsed_ms'])>=2000
    finally:h.close()
    h=Harness(binary,base/'exchange',duration=3000)
    try:
        h.answer=lambda:h.v1(0x73,b'4:10001-00')
        deadline=time.monotonic()+5
        while h.p.poll() is None and time.monotonic()<deadline:h.pump()
        assert h.p.wait(timeout=2)==3
        r=check_report(h)
        assert r['exit_from_stage']=='key_exchange' and int(r['packet.public_capability_unsupported'])>=1
    finally:h.close()
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as occupied:
        occupied.bind(('127.0.0.1',0))
        h=Harness(binary,base/'bind',bind_port=occupied.getsockname()[1])
        try:
            assert h.p.wait(timeout=5)==1
            r=check_report(h)
            assert r['error_code']=='socket_bind_failed' and r['exit_from_stage']=='socket'
            assert r['last_success_stage']=='storage' and r['datagrams_received']=='0'
        finally:h.close()
    missing=base/'missing';missing.mkdir(mode=0o700)
    h=Harness(binary,missing)
    try:
        assert h.p.wait(timeout=5)==1
        r=check_report(h)
        assert r['error_code']=='storage_private_missing' and r['exit_from_stage']=='storage'
        assert not (missing/'private.der').exists()
    finally:h.close()
    print('PASS silent discovery/key-exchange stages and specific bind/missing-storage failures')


def input_and_classification(binary,base):
    h=Harness(binary,base/'input')
    try:
        wait_output(h,'LanTrans Mac CHAT DEV')
        # Selected source malformed/control traffic before any discovery.
        h.sock.sendto(b'IP2:0::Z',h.target);h.sock.sendto(b'broken',h.target);h.sock.sendto(b'',h.target);h.v1(0x73,b'bad')
        h.v1(3|0x03c00000,b'bad',identity='invalid')
        h.v1(3|0x00800000,b'unsupported-capability')
        h.v1(3,'中文'.encode())  # no UTF8 declaration: unsupported codepage
        h.wait('首次使用信任：')
        h.line('/status');h.line('/status');h.line('/help');h.line('/unknown');h.line('')
        wait_output(h,'STATUS stage=await_trust',count=2)
        statuses=[x for x in h.lines if x.startswith('STATUS ')];assert statuses[-1]==statuses[-2]
        assert h.p.poll() is None and not list((h.root/'trust').glob('*.der'))
        h.p.stdin.write(b'bad\0text\n'+b'x'*16385+b'\n');h.p.stdin.flush()
        wait_output(h,'输入超过 16 KiB')
        assert h.p.poll() is None
        h.line('yes');h.wait('READY');fetch_public(h)
        h.line('');h.line('/status');h.line('/help')
        wait_output(h,'STATUS stage=ready')
        h.line('z'*17000);h.p.stdin.write(b'bad\0text\n');h.p.stdin.flush()
        wait_output(h,'输入超过 16 KiB',count=2)
        first=send_and_deliver(h,'recover-line')
        h.line('');h.line('/status')
        second=send_and_deliver(h,'second-line')
        assert second==first+1, 'empty/status/invalid lines consumed packet numbers'
        incoming(h,501,'display \x1b[31m\u009b safe')
        wait_output(h,'收到：display')
        assert not any('\x1b' in x or '\u009b' in x for x in h.lines)
        # Every branch contributes one category. No raw datagram is saved.
        with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as other:
            other.sendto(b'outside target',h.target)
        h.v1(0x40,b'unsupported');h.v1(2,b'');h.v1(4,b'notice');h.v1(0x73,b'invalid')
        h.v1(0x21,b'1');h.v1(0x21,b'invalid');h.v1(0x21,b'1',identity=LOCAL)
        h.sock.sendto(b'IP2:0::Z',h.target) # same generic Open failure as tampered ciphertext
        broken=bytearray(h.seal(502,b'tamper'));broken[-5]^=1;h.sock.sendto(broken,h.target)
        h.sock.sendto(h.seal(503,b'unknown mode',mode=0x40),h.target)
        h.sock.sendto(b'x'*60001,h.target);time.sleep(.05);h.sock.sendto(b'x'*65507,h.target);time.sleep(.05)
        h.v1(0x72,b'40500004');h.v1(0x72,b'40500004')
        for _ in range(80):h.v1(4,b'notice')
        time.sleep(.3)
        r=check_report(h,h.stop())
        assert r['ever_ready']=='1' and r['exit_from_stage']=='ready'
        assert r['input_oversize']=='2' and r['input_invalid']=='2' and int(r['input_empty'])>=3
        assert int(r['status_requests'])>=4 and int(r['help_requests'])>=2 and r['unknown_command']=='1'
        for name in ('v1_invalid','identity_missing','identity_changed','discovery_invalid','discovery_unsupported',
                     'capability_unsupported','public_invalid','control_rate_limited','empty_datagram','receipt_invalid','receipt_unknown_or_late',
                     'chat_authentication_failed','chat_semantic_unsupported','non_target_source','truncated','oversize','chat_not_ready','unsupported_mode'):
            assert int(r['packet.'+name])>0, name
        assert int(r['packet.chat_authentication_failed'])==2
        assert int(r['diagnostic_events'])==32 and int(r['diagnostic_events_dropped'])>0
        assert r['correct_receipts']=='2' and r['verified_incoming']=='1'
        print('PASS disjoint diagnostics, bounded private events, status/help/empty lines and overlong/invalid input recovery')
    finally:h.close()


def restart_and_recovery(binary,base):
    h=Harness(binary,base/'restart',duration=45000)
    try:
        h.handshake();private=hashlib.sha256((h.root/'private.der').read_bytes()).digest()
        public=h.public.public_numbers()
        incoming(h,601,'before restart');send_and_deliver(h,'before restart outbound')
        check_report(h,h.stop())
    finally:h.close()
    h=Harness(binary,base/'restart',h.key,duration=45000)
    try:
        h.wait('READY');assert not any('首次使用信任：' in x for x in h.lines)
        fetch_public(h);assert h.public.public_numbers()==public
        assert hashlib.sha256((h.root/'private.der').read_bytes()).digest()==private
        incoming(h,602,'after restart');send_and_deliver(h,'after restart outbound')
        peer_port=h.sock.getsockname()[1];h.sock.close()
        prior=sum('待发 #' in x for x in h.lines)
        h.line('offline-pending');wait_output(h,'待发 #',count=prior+1)
        failed=int(re.search(r'待发 #(\d+)',[x for x in h.lines if '待发 #' in x][-1]).group(1))
        wait_output(h,'失败（回执超时）',timeout=13)
        h.line('/status');wait_output(h,'timeouts=1')
        h.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
        h.sock.setsockopt(socket.SOL_SOCKET,socket.SO_SNDBUF,131072);h.sock.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,131072)
        h.sock.bind(('127.0.0.1',peer_port));h.sock.settimeout(.1)
        h.v1(3|0x03c00000,b'restored same endpoint');h.answer()
        h.line('recovered new outbound')
        envelope=h.receive(lambda r:isinstance(r,bytes));signed,_=open_envelope(envelope,h.key,h.public);d=dict(parse(signed))
        current=int(d[b'PKT'],16);assert current!=failed and d[b'BODY']==b'recovered new outbound'
        h.v1(0x21,str(failed).encode());h.line('/status');time.sleep(.2)
        assert not any('送达 #'+str(current) in x for x in h.lines)
        h.v1(0x21,str(current).encode());wait_output(h,'送达 #'+str(current))
        incoming(h,603,'peer resumed inbound')
        r=check_report(h,h.stop())
        assert r['timeouts']=='1' and r['pending']=='0' and r['correct_receipts']=='2' and r['verified_incoming']=='2'
        assert int(r['packet.receipt_unknown_or_late'])>=1 and int(r['packet.public_duplicate'])>=1
        assert sum('失败（回执超时）#'+str(failed) in x for x in h.lines)==1
        assert not any('首次使用信任：' in x for x in h.lines)
        print('PASS persistent-key restart with new bilateral messages, peer stop/timeout/same-key recovery and late-old-receipt isolation')
    finally:h.close()


def rate_limit_test(binary,base):
    h=Harness(binary,base/'rate-limit',duration=15000)
    try:
        h.handshake()
        for _ in range(6):
            for _ in range(100):h.v1(4,b'background')
            time.sleep(.02)
        time.sleep(1.5)
        incoming(h,701,'after bounded receive flood')
        r=check_report(h,h.stop())
        assert int(r['packet.receive_rate_limited'])>0 and int(r['packet.discovery_background'])>0
        assert r['verified_incoming']=='1' and r['errors']=='0'
        print('PASS bounded receive rate limit keeps accounting exclusive and permits subsequent valid chat')
    finally:h.close()


def write_failure_tests(binary,base):
    destination=base/'not-a-report-file';destination.mkdir()
    h=Harness(binary,base/'no-start',report=destination)
    try:
        assert h.p.wait(timeout=5)==1
        h.thread.join(timeout=2);assert any('REPORT_WRITE_FAILED' in x for x in h.lines)
        assert not h.root.exists()
    finally:h.close()
    h=Harness(binary,base/'late-write')
    try:
        h.handshake();h.report.unlink();h.report.mkdir()
        h.line('/quit');assert h.p.wait(timeout=5)==1
        h.thread.join(timeout=2);assert any('REPORT_WRITE_FAILED' in x for x in h.lines)
        assert not any('结束：quit' in x for x in h.lines)
    finally:h.close()
    print('PASS unwritable report preparation and final-save failures return nonzero without false success')


def main(binary):
    with tempfile.TemporaryDirectory(prefix='lantrans-chat-diagnostics-') as tmp:
        base=Path(tmp).resolve()
        phase_tests(binary,base)
        input_and_classification(binary,base)
        restart_and_recovery(binary,base)
        rate_limit_test(binary,base)
        write_failure_tests(binary,base)

if __name__=='__main__':main(sys.argv[1])
