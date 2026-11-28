#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bash "$root/tools/check-discovery.sh"
python3 "$root/tests/discovery/LauncherTests.py"
