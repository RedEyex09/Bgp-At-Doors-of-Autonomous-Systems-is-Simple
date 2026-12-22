#!/bin/bash
# Run the five layers in order, stopping at the first failure - each one
# depends on the one below it.
#
# After a node restart or a re-import only layer 3 is missing, so `make
# restart` is enough. Running all five anyway is harmless.
set -eu
cd "$(dirname "$0")"

for s in 1-addressing.sh 2-ospf.sh 3-vtep.sh 4-ibgp.sh 5-evpn.sh; do
    bash "$s" || { echo; echo "STOPPED at $s - fix that before going further." >&2; exit 1; }
done

echo
echo "All five layers applied. Now verify:  make check"
