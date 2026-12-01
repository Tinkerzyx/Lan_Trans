#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/session-check"; if [[ -n "${LANTRANS_SANITIZER_FLAGS:-}" ]]; then output="$root/build/session-sanitizers"; fi
mkdir -p "$output"
sources=(shared/engine/FileWire.cpp shared/engine/Chat.cpp shared/engine/Crypto.cpp shared/engine/IPDict.cpp shared/engine/WirePacket.cpp shared/engine/Discovery.cpp shared/engine/DiscoveryWire.cpp platform/macos/MacCrypto.cpp platform/macos/ChatStore.cpp platform/macos/MacIdentity.cpp platform/macos/IdentityInternal.cpp platform/macos/MacSession.cpp platform/macos/MacSessionEngine.cpp platform/macos/MacFiles.cpp platform/macos/MacFilesSession.cpp)
args=();for source in "${sources[@]}"; do args+=("$root/$source"); done
c++ -std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0 -DLANTRANS_CHAT_TEST ${LANTRANS_SANITIZER_FLAGS:-} "${args[@]}" "$root/tests/session/LifecycleTests.cpp" -framework Security -framework CoreFoundation -framework IOKit -o "$output/lifecycle"
python3 - "$output/lifecycle" <<'PY'
import pathlib,subprocess,sys,tempfile
with tempfile.TemporaryDirectory(prefix='session-lifecycle-') as d:
 root=pathlib.Path(d).resolve();subprocess.run([sys.argv[1],str(root/'report.txt'),str(root/'keys')],check=True)
PY
