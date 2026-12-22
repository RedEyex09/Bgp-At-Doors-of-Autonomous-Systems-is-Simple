#!/bin/bash
# Layer 4 - the iBGP sessions. One AS, so every session is internal; the
# spine is the route reflector. See the config files for why.
#
# Sessions only. The EVPN family is layer 5, because the two fail for
# different reasons: a session that will not come up is a TCP or OSPF
# problem, an empty route table is not.
#
# Check it with:  make -C P3 check-bgp
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 4: iBGP sessions"

# The spine peers with all three leaves.
rtr $SPINE -c "configure terminal" \
    -c "router bgp 1" \
      -c "bgp router-id 1.1.1.1" \
      -c "no bgp default ipv4-unicast" \
      -c "neighbor 1.1.1.2 remote-as 1" -c "neighbor 1.1.1.2 update-source lo" \
      -c "neighbor 1.1.1.3 remote-as 1" -c "neighbor 1.1.1.3 update-source lo" \
      -c "neighbor 1.1.1.4 remote-as 1" -c "neighbor 1.1.1.4 update-source lo" \
    -c "end" -c "write memory"

# Each leaf peers with the reflector and nothing else.
ibgp_leaf() {   # ibgp_leaf <n> <loopback>
    rtr "$1" -c "configure terminal" \
             -c "router bgp 1" \
               -c "bgp router-id $2" \
               -c "no bgp default ipv4-unicast" \
               -c "neighbor 1.1.1.1 remote-as 1" \
               -c "neighbor 1.1.1.1 update-source lo" \
             -c "end" -c "write memory"
}
ibgp_leaf 2 1.1.1.2
ibgp_leaf 3 1.1.1.3
ibgp_leaf 4 1.1.1.4
