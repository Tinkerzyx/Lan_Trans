"""Fail closed on forbidden symbols in both nm outputs; no ripgrep dependency."""
import re
import sys
from pathlib import Path


def verify(production, undefined):
    for path, pattern, label in (
        (production, r'LT_ICTest|ProducerTestHooks|testRequest', 'Test API in production library'),
        (undefined, r'_(NSApp$|OBJC_CLASS_\$_(NSAlert|NSApplication|AppControl|PortChangeControl|SendControl|ReceiveControl|NoticeControl|SPU))', 'Unexpected original UI/updater dependency'),
    ):
        text = Path(path).read_text(encoding='utf-8')
        if not text.strip():
            raise ValueError('Empty nm output: ' + str(path))
        matches = [line for line in text.splitlines() if re.search(pattern, line)]
        if matches:
            raise ValueError(label + ':\n' + '\n'.join(matches))


if __name__ == '__main__':
    try:
        if len(sys.argv) != 3:
            raise ValueError('Usage: check-ipmsg-core-symbols.py production-symbols.txt undefined-symbols.txt')
        verify(sys.argv[1], sys.argv[2])
    except (OSError, UnicodeError, ValueError) as error:
        sys.exit(str(error))
    print('PASS production symbol gate: no test API or original UI/updater dependency')
