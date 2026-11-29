#!/bin/sh
# Native smoke test: contracts on (-gnata), warnings are errors (-gnatwe).
set -eu
cd "$(dirname "$0")"
gprbuild -q -p -P rainpocket.gpr -XRAINPOCKET_WARNINGS=error "$@"
./bin/smoke
./bin/rainpocket_sim
