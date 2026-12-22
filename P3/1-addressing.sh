#!/bin/bash
# Layer 1 - loopbacks and the fabric /30s. All via vtysh, so `write memory`
# persists it. Addresses are explained in the config files.
#
# Check it with:  make -C P3 check-addr
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 1: loopbacks and the fabric /30s"

rtr $SPINE -c "configure terminal" \
    -c "interface lo"   -c "ip address 1.1.1.1/32"  -c "exit" \
    -c "interface eth0" -c "ip address 10.1.1.1/30" -c "exit" \
    -c "interface eth1" -c "ip address 10.1.1.5/30" -c "exit" \
    -c "interface eth2" -c "ip address 10.1.1.9/30" -c "exit" \
    -c "end" -c "write memory"

# Leaves differ only in loopback and fabric address.
addr_leaf() {   # addr_leaf <n> <loopback> <eth0 addr>
    rtr "$1" -c "configure terminal" \
             -c "interface lo"   -c "ip address $2/32" -c "exit" \
             -c "interface eth0" -c "ip address $3"    -c "exit" \
             -c "end" -c "write memory"
}
addr_leaf 2 1.1.1.2 10.1.1.2/30
addr_leaf 3 1.1.1.3 10.1.1.6/30
addr_leaf 4 1.1.1.4 10.1.1.10/30
