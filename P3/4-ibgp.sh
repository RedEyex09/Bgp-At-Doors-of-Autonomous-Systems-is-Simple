#!/bin/bash
# ---------------------------------------------------------------------------
# P3 layer 4 - the iBGP sessions.
#
# An Autonomous System is one organisation's piece of the internet. This whole
# fabric is ONE of them, AS 1, because a data centre is one administration with
# no treaties to negotiate. So every router says `router bgp 1` and every
# neighbour is `remote-as 1`, which makes every session INTERNAL - iBGP.
#
# iBGP has a rule: a router does not re-advertise a route learned from one iBGP
# peer to another. BGP detects loops by finding its own AS number in a route's
# AS path, but inside one AS that path never grows, so the check cannot work
# and the rule stands in for it. Left alone that forces a full mesh. The spine
# being a route reflector is what lets each leaf hold exactly one session.
#
# This script builds the sessions only. The EVPN address family is script 5,
# because the two fail for completely different reasons: a session that will
# not come up is a TCP or OSPF problem, an empty route table is not.
#
# GATE AFTER THIS:  make -C P3 check-bgp
# ---------------------------------------------------------------------------
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 4: iBGP sessions"

# The spine peers with all three leaves.
# `no bgp default ipv4-unicast`: do not activate the IPv4 family automatically.
# Only EVPN is wanted here - carrying the underlay in BGP as well is OSPF's job
# being done twice.
# `update-source lo`: open the TCP session FROM the loopback, so it stays up as
# long as OSPF can find any path at all.
rtr $SPINE -c "configure terminal" \
    -c "router bgp 1" \
      -c "bgp router-id 1.1.1.1" \
      -c "no bgp default ipv4-unicast" \
      -c "neighbor 1.1.1.2 remote-as 1" -c "neighbor 1.1.1.2 update-source lo" \
      -c "neighbor 1.1.1.3 remote-as 1" -c "neighbor 1.1.1.3 update-source lo" \
      -c "neighbor 1.1.1.4 remote-as 1" -c "neighbor 1.1.1.4 update-source lo" \
    -c "end" -c "write memory"

# Each leaf peers with the route reflector and nothing else. That is the point
# of route reflection: adding a fourth leaf touches no existing leaf.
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
