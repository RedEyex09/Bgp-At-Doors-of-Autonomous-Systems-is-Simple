#!/bin/bash
# Run all five Part 3 layers in order, stopping at the first failure.
#
# The order is not a suggestion. Each layer depends on the one beneath it, and
# a failure at any layer looks identical from the top: an empty BGP table, or
# a ping that does not come back. Stopping at the first failure means the
# layer that broke is the layer you are told about.
#
# After a node restart, or after re-importing the project, you do not need all
# five - run 3-vtep.sh alone (make restart). Everything else was written to
# /etc/frr/frr.conf and comes back with it. Running all five is harmless
# either way: the vtysh layers simply report that there is nothing to change.
set -eu
cd "$(dirname "$0")"

for s in 1-addressing.sh 2-ospf.sh 3-vtep.sh 4-ibgp.sh 5-evpn.sh; do
    bash "$s" || { echo; echo "STOPPED at $s - fix that before going further." >&2; exit 1; }
done

echo
echo "All five layers applied. Now verify:  make check"
