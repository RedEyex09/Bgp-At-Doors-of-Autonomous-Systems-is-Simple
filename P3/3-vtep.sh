#!/bin/bash
# Layer 3 - VTEPs on the leaves, and the host addresses. Leaves only; the
# spine never encapsulates. Flags are explained in the config files.
#
# The one script to re-run after a restart: this is all kernel state and
# nothing writes it to a file. The other four layers live in frr.conf.
#
# Check it with:  make -C P3 check-vtep
#   Host-to-host ping still fails here, and that is correct.
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 3: VTEPs on the leaves"

vtep() {   # vtep <leaf-n> <its loopback>
    local n="routeur-$LOGIN-$1"
    node_sh "$n" "
      # no 'remote', no 'group' - the peers arrive over BGP instead.
      ip link show vxlan10 >/dev/null 2>&1 || \
        ip link add vxlan10 type vxlan id 10 dstport 4789 local $2 nolearning
      ip link show br0 >/dev/null 2>&1 || ip link add br0 type bridge
      ip link set br0 up
      ip link set eth1 up
      ip link set eth1 master br0
      ip link set vxlan10 up
      ip link set vxlan10 master br0
      # ARP suppression
      ip link set vxlan10 type bridge_slave neigh_suppress on learning off
    "
}
vtep 2 1.1.1.2
vtep 3 1.1.1.3
vtep 4 1.1.1.4

banner "the hosts"
# One address each in 20.1.1.0/24 on eth1, no gateway.
host_addr() {   # host_addr <n> <addr>
    node_sh "host-$LOGIN-$1" "ip addr add $2/24 dev eth1 2>/dev/null; ip link set eth1 up"
}
host_addr 1 20.1.1.1
host_addr 2 20.1.1.2
host_addr 3 20.1.1.3
