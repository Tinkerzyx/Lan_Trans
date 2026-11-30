"""Validate CI-generated synthetic GUI materials without running any client."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-sha', required=True)
    args = parser.parse_args()
    assert re.fullmatch(r'[0-9a-f]{40}', args.source_sha), 'invalid source SHA'
    assert args.source_sha == os.environ['GITHUB_SHA'], 'source SHA differs from CI checkout'
    version = (ROOT / 'VERSION.txt').read_text(encoding='utf-8').strip()
    kit = ROOT / 'build/gui-acceptance'
    build = json.loads((kit / 'acceptance-build.json').read_text(encoding='utf-8'))
    assert set(build) == {'schema', 'sourceSha', 'version', 'executable', 'samples', 'operationCard'}
    assert build['schema'] == 1 and build['sourceSha'] == args.source_sha and build['version'] == version
    assert build['samples'] == {'directory': 'send-to-mac', 'manifest': 'expected-files.json'}
    assert build['operationCard'] == 'gui-acceptance-card.md'

    exe_name = f'LanTrans-{version}.exe'
    exe_bytes = (kit / exe_name).read_bytes()
    assert exe_bytes.startswith(b'MZ') and len(exe_bytes) > 2, 'missing Windows executable header'
    assert exe_bytes == (ROOT / 'dist' / exe_name).read_bytes(), 'kit EXE is not the current CI build'
    assert build['executable'] == {'name': exe_name, 'bytes': len(exe_bytes), 'sha256': digest(exe_bytes)}
    assert (kit / 'gui-acceptance-card.md').read_bytes() == (ROOT / 'docs/gui-acceptance-card.md').read_bytes()
    assert {path.name for path in kit.iterdir()} == {
        exe_name, 'send-to-mac', 'acceptance-build.json', 'expected-files.json', 'gui-acceptance-card.md'
    }, 'unexpected kit contents'
    print('PASS source SHA/version, current-build EXE byte identity, size/hash and operation card')

    fixture = (ROOT / 'tests/fixtures/gui-900.json').read_bytes()
    assert len(fixture) == 900, 'JSON fixture must be exactly 900 UTF-8 bytes'
    value = json.loads(fixture.decode('utf-8', errors='strict'))
    assert set(value) == {'synthetic', 'purpose', 'payload'} and value['synthetic'] is True
    assert value['purpose'] == 'LanTrans GUI acceptance only' and set(value['payload']) == {'x'}
    expected = {
        'empty.bin': b'',
        'boundary-17.bin': bytes(range(17)),
        'pixel.png': base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII='),
        'sample-1MiB.bin': bytes(range(256)) * 4096,
        '中文资料.txt': 'LanTrans GUI test\r\n中文与表情 👋\r\n'.encode('utf-8'),
        'gui-900.json': fixture,
    }
    records = json.loads((kit / 'expected-files.json').read_text(encoding='utf-8'))
    assert len(records) == len(expected) and {record['name'] for record in records} == set(expected)
    samples = kit / 'send-to-mac'
    assert {path.name for path in samples.iterdir()} == set(expected), 'unexpected sample files'
    for record in records:
        name = record['name']
        data = (samples / name).read_bytes()
        assert data == expected[name], f'wrong synthetic sample content: {name}'
        assert record == {'name': name, 'bytes': len(data), 'sha256': digest(data)}, f'wrong sample manifest: {name}'
    print('PASS exactly 900-byte parseable UTF-8 JSON and all six synthetic sample sizes/hashes')

    launcher = (ROOT / 'tools/Start-Windows-Gui-Test.cmd').read_text(encoding='ascii')
    assert not re.search(r'ExecutionPolicy|EncodedCommand|\bBypass\b|\bRunAs\b|\s-(?:Command|enc)\b', launcher, re.I)
    invocation = 'powershell.exe -NoProfile -File "%~dp0Start-Windows-Gui-Test.ps1"'
    assert launcher.splitlines().count(invocation) == 1
    assert len(re.findall(r'powershell(?:\.exe)?', launcher, re.I)) == 1, 'multiple PowerShell invocations'
    assert 'if errorlevel 1 (' in launcher and 'exit /b 1' in launcher
    for name in ('Start-Windows-Gui-Test.ps1', 'Prepare-Gui-Acceptance.ps1'):
        assert (ROOT / 'tools' / name).read_bytes().startswith(b'\xef\xbb\xbf'), 'Windows PowerShell UTF-8 BOM required'
    print('PASS launcher follows existing policy, uses one normal script invocation and stops on failure')
    print('PASS GUI acceptance material checks only; no client, WPF, engine or fingerprint tool launched')


if __name__ == '__main__':
    main()
