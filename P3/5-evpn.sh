#!/bin/bash
# Layer 5 - the l2vpn evpn address family. Layer 2 information carried by a
# Layer 3 protocol, which is the whole point of the project.
#
# Check it with:  make -C P3 check-evpn   and then  make -C P3 ping
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 5: EVPN"

# route-reflector-client is the line that makes the spine a reflector.
# Without it the sessions come up and the spine tells nobody.
rtr $SPINE -c "configure terminal" \
    -c "router bgp 1" \
      -c "address-family l2vpn evpn" \
        -c "neighbor 1.1.1.2 activate" -c "neighbor 1.1.1.2 route-reflector-client" \
        -c "neighbor 1.1.1.3 activate" -c "neighbor 1.1.1.3 route-reflector-client" \
        -c "neighbor 1.1.1.4 activate" -c "neighbor 1.1.1.4 route-reflector-client" \
      -c "exit-address-family" \
    -c "end" -c "write memory"

# advertise-all-vni advertises the VNIs present in the kernel. After a node
# restart that is none, which is why layer 3 has to be re-run.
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
