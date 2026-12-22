#!/bin/bash
# Layer 2 - OSPF. Its only job is to make every loopback reachable from
# every other one; nothing above this works until it is.
#
# Check it with:  make -C P3 check-ospf
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 2: OSPF"

# network statements take the /30's network address, not the router's own:
# 10.1.1.6 lives inside 10.1.1.4/30. Easy one to get wrong.
rtr $SPINE -c "configure terminal" \
    -c "interface eth0" -c "ip ospf network point-to-point" -c "exit" \
    -c "interface eth1" -c "ip ospf network point-to-point" -c "exit" \
    -c "interface eth2" -c "ip ospf network point-to-point" -c "exit" \
    -c "router ospf" \
      -c "ospf router-id 1.1.1.1" \
      -c "network 1.1.1.1/32 area 0" \
      -c "network 10.1.1.0/30 area 0" \
      -c "network 10.1.1.4/30 area 0" \
      -c "network 10.1.1.8/30 area 0" \
    -c "end" -c "write memory"

ospf_leaf() {   # ospf_leaf <n> <loopback> <fabric /30>
    rtr "$1" -c "configure terminal" \
             -c "interface eth0" -c "ip ospf network point-to-point" -c "exit" \
             -c "router ospf" \
               -c "ospf router-id $2" \
               -c "network $2/32 area 0" \
               -c "network $3 area 0" \
             -c "end" -c "write memory"
}
ospf_leaf 2 1.1.1.2 10.1.1.0/30
ospf_leaf 3 1.1.1.3 10.1.1.4/30
ospf_leaf 4 1.1.1.4 10.1.1.8/30
