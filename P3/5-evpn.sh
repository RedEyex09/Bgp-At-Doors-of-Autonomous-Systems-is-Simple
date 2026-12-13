#!/bin/bash
# ---------------------------------------------------------------------------
# P3 layer 5 - the EVPN address family.
#
# BGP carries different kinds of information in different "address families".
# The familiar one is IPv4 unicast - which networks exist. l2vpn evpn is a
# different family carrying MAC addresses and VTEP membership: Layer 2
# information distributed by a Layer 3 protocol. That sentence is the project.
#
# GATE AFTER THIS:  make -C P3 check-evpn, then make -C P3 ping
# ---------------------------------------------------------------------------
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 5: EVPN"

# On the spine, `route-reflector-client` is THE line that makes it a reflector:
# explicit permission to re-advertise routes learned from one iBGP peer to
# another, lifting the rule described in script 4. Without it the sessions come
# up, the leaves send their routes to the spine, and the spine tells nobody.
rtr $SPINE -c "configure terminal" \
    -c "router bgp 1" \
      -c "address-family l2vpn evpn" \
        -c "neighbor 1.1.1.2 activate" -c "neighbor 1.1.1.2 route-reflector-client" \
        -c "neighbor 1.1.1.3 activate" -c "neighbor 1.1.1.3 route-reflector-client" \
        -c "neighbor 1.1.1.4 activate" -c "neighbor 1.1.1.4 route-reflector-client" \
      -c "exit-address-family" \
    -c "end" -c "write memory"

# On each leaf, `advertise-all-vni` tells BGP about every VNI configured in the
# kernel on this box. Without it FRR does not consider the VXLAN interface to
# exist as far as EVPN is concerned, and the leaf advertises nothing at all -
# with a perfectly healthy BGP session to show for it.
#
# Note the dependency this creates: it advertises the VNIs PRESENT IN THE
# KERNEL. Script 3's work is kernel state, so after a node restart this line is
# still in frr.conf and still advertising - nothing.
evpn_leaf() {   # evpn_leaf <n>
    rtr "$1" -c "configure terminal" \
             -c "router bgp 1" \
               -c "address-family l2vpn evpn" \
                 -c "neighbor 1.1.1.1 activate" \
                 -c "advertise-all-vni" \
               -c "exit-address-family" \
             -c "end" -c "write memory"
}
evpn_leaf 2
evpn_leaf 3
evpn_leaf 4
