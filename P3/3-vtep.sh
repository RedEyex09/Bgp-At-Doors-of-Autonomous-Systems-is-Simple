#!/bin/bash
# ---------------------------------------------------------------------------
# P3 layer 3 - the VTEPs, and the host addressing.
#
# ON THE LEAVES ONLY. The spine is a pure IP router: it forwards packets that
# are already wrapped and it reflects BGP routes. It never encapsulates, has
# no bridge, and has never heard of VNI 10. Creating vxlan10 on the spine is
# the clearest sign of still thinking in Part 2.
#
# *** THIS IS THE ONE SCRIPT YOU RE-RUN AFTER A NODE RESTART ***
# Scripts 1, 2, 4 and 5 go through vtysh, so FRR writes them to
# /etc/frr/frr.conf and they survive. Everything here is a KERNEL object and
# nothing writes it to a file - it dies with the node. A restarted leaf comes
# back with BGP Established and advertising nothing, because advertise-all-vni
# advertises the VNIs present in the kernel and there are none.
#
# GATE AFTER THIS:  make -C P3 check-vtep
#   Host-to-host ping still FAILS at this point, and that is correct.
# ---------------------------------------------------------------------------
set -eu
cd "$(dirname "$0")" && . ./_lib.sh

banner "layer 3: VTEPs on the leaves"

vtep() {   # vtep <leaf-n> <its loopback>
    local n="routeur-$LOGIN-$1"
    node_sh "$n" "
      # id 10        the VNI, identical on every leaf
      # dstport 4789 the IANA port; Linux would otherwise default to 8472
      # local $2     source the outer packets from the LOOPBACK, not from an
      #              interface - a loopback has no cable to unplug, so the
      #              tunnel survives any single link failing
      # nolearning   switch OFF data-plane MAC learning: EVPN installs those
      #              entries from BGP, and if the kernel learns on its own the
      #              two write to the same table and overwrite each other
      # no 'remote', no 'group' - that ABSENCE is Part 3. Peers come from BGP.
      ip link show vxlan10 >/dev/null 2>&1 || \
        ip link add vxlan10 type vxlan id 10 dstport 4789 local $2 nolearning
      ip link show br0 >/dev/null 2>&1 || ip link add br0 type bridge
      ip link set br0 up
      ip link set eth1 up
      ip link set eth1 master br0
      ip link set vxlan10 up
      ip link set vxlan10 master br0
      # Answer ARP locally from what EVPN already told us, rather than
      # flooding the request across the whole fabric.
      ip link set vxlan10 type bridge_slave neigh_suppress on learning off
    "
}
vtep 2 1.1.1.2
vtep 3 1.1.1.3
vtep 4 1.1.1.4

banner "the hosts"
# One address each in 20.1.1.0/24, on eth1 - the interface the cabling table
# puts the leaf on. No gateway: all three believe they share a cable, which is
# exactly the illusion the overlay has to produce.
host_addr() {   # host_addr <n> <addr>
    node_sh "host-$LOGIN-$1" "ip addr add $2/24 dev eth1 2>/dev/null; ip link set eth1 up"
}
host_addr 1 20.1.1.1
host_addr 2 20.1.1.2
host_addr 3 20.1.1.3
