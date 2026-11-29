#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo 'Requires native Apple Silicon macOS.' >&2; exit 1; }
output="$root/build/macos-crypto"
mkdir -p "$output"
python3 - "$root/tests/protocol/crypto-negative.json" "$output/negative.txt" <<'PY'
import json,sys
from pathlib import Path
cases=json.loads(Path(sys.argv[1]).read_text())
Path(sys.argv[2]).write_text(''.join(c['name']+' '+c['kind']+' '+c['frame_hex']+'\n' for c in cases))
PY
common=(-std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0)
sources=("$root/shared/engine/IPDict.cpp" "$root/shared/engine/Crypto.cpp" "$root/platform/macos/MacCrypto.cpp")
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "${sources[@]}" "$root/tests/crypto/CryptoTests.cpp" -framework Security -framework CoreFoundation -o "$output/crypto-tests"
"$output/crypto-tests" "$root/tests/protocol/crypto-test-keys.txt" "$root/tests/protocol/crypto-reference.txt" "$output/negative.txt" "$root/build/mac-crypto-reference.txt" "$root/tests/protocol/crypto-capability-reference.txt"
"${CC:-cc}" -std=c11 -mmacosx-version-min=12.0 -pedantic-errors -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} -c "$root/tests/crypto/CryptoC11.c" -o "$output/c11.o"
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "${sources[@]}" "$output/c11.o" -framework Security -framework CoreFoundation -o "$output/c11-tests"
"$output/c11-tests" "$root/tests/protocol/crypto-test-keys.txt"
# Oracle is development-only. Use a compatible existing Python/venv explicitly.
if [[ -n "${LANTRANS_CRYPTO_PYTHON:-}" ]]; then
    "$LANTRANS_CRYPTO_PYTHON" "$root/tests/protocol/verify_crypto_reference.py" --vectors "$root/build/mac-crypto-reference.txt"
    "$LANTRANS_CRYPTO_PYTHON" "$root/tests/protocol/verify_crypto_reference.py" --negative "$root/tests/protocol/crypto-negative.json"
fi
