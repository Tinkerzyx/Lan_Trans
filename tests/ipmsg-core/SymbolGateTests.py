"""The symbol gate must reject forbidden, empty, missing and unreadable output."""
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='lantrans-symbols-') as directory:
    production, undefined = Path(directory) / 'production.txt', Path(directory) / 'undefined.txt'

    def check(p, u, expected):
        production.write_bytes(p)
        undefined.write_bytes(u)
        result = subprocess.run([sys.executable, str(root / 'tools/check-ipmsg-core-symbols.py'), str(production), str(undefined)], capture_output=True, text=True)
        assert (result.returncode == 0) == expected, (p, u, result.stdout, result.stderr)

    clean = b'000001 T _LT_ICStart\n'
    allowed = b' U _OBJC_CLASS_$_NSImage\n U _OBJC_CLASS_$_NSFont\n'
    check(clean, allowed, True)
    for symbol in ('LT_ICTestHook', 'ProducerTestHooks', 'testRequest'):
        check(clean + (' T _' + symbol + '\n').encode(), allowed, False)
    for symbol in ('NSApp', 'OBJC_CLASS_$_NSAlert', 'OBJC_CLASS_$_NSApplication', 'OBJC_CLASS_$_AppControl', 'OBJC_CLASS_$_PortChangeControl', 'OBJC_CLASS_$_SendControl', 'OBJC_CLASS_$_ReceiveControl', 'OBJC_CLASS_$_NoticeControl', 'OBJC_CLASS_$_SPUUpdater'):
        check(clean, allowed + (' U _' + symbol + '\n').encode(), False)
    check(b'', allowed, False)
    check(clean, b'', False)
    check(clean, b'\xff', False)
    undefined.unlink()
    result = subprocess.run([sys.executable, str(root / 'tools/check-ipmsg-core-symbols.py'), str(production), str(undefined)], capture_output=True)
    assert result.returncode != 0
print('PASS symbol gate positive/forbidden/missing/empty/invalid-output checks without rg')
