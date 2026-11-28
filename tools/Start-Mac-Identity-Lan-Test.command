#!/bin/bash
# Real machine identity DEV entry; no identity override is accepted.
exec bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/mac-lan-test-common.sh" machine "$@"
