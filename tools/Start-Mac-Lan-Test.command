#!/bin/bash
# Fixed TEST identity entry; retain original behavior.
exec bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/mac-lan-test-common.sh" fixed "$@"
