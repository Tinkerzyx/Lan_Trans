#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bash "$root/tools/check-macos-identity.sh"
python3 "$root/tests/identity/RealLauncherTests.py"
