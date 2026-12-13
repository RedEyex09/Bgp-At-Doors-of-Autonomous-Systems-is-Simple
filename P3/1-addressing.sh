#!/bin/bash
# ---------------------------------------------------------------------------
# P3 layer 1 - interface addressing.
#
# Everything goes through vtysh rather than `ip addr add`. An address set with
# `ip addr add` lives only in the kernel and dies on a node restart, while the
# OSPF configuration FRR writes to /etc/frr/frr.conf survives - which leaves a
# router with a complete routing configuration and no addresses to run it on.
# Both in vtysh means one `write memory` persists the lot.
#
# GATE AFTER THIS:  make -C P3 check-addr
# ---------------------------------------------------------------------------
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 1: loopbacks and the fabric /30s"

# The spine: one /30 per leaf. The loopback is this router's identity -
# OSPF router-id, BGP router-id, and the source of its BGP sessions.
rtr $SPINE -c "configure terminal" \
    -c "interface lo"   -c "ip address 1.1.1.1/32"  -c "exit" \
    -c "interface eth0" -c "ip address 10.1.1.1/30" -c "exit" \
    -c "interface eth1" -c "ip address 10.1.1.5/30" -c "exit" \
    -c "interface eth2" -c "ip address 10.1.1.9/30" -c "exit" \
    -c "end" -c "write memory"

# The leaves: identical but for their loopback and their one fabric address.
# That sameness is why every leaf faces the spine on eth0 - a misbehaving one
# can be diffed against its two siblings in seconds.
addr_leaf() {   # addr_leaf <n> <loopback> <eth0 addr>
    rtr "$1" -c "configure terminal" \
             -c "interface lo"   -c "ip address $2/32" -c "exit" \
             -c "interface eth0" -c "ip address $3"    -c "exit" \
             -c "end" -c "write memory"
}
addr_leaf 2 1.1.1.2 10.1.1.2/30
addr_leaf 3 1.1.1.3 10.1.1.6/30
addr_leaf 4 1.1.1.4 10.1.1.10/30
