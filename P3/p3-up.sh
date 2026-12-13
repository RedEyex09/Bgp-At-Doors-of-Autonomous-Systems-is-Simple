#!/bin/bash
# ---------------------------------------------------------------------------
# Part 3 - layers 1 and 2: interface addressing and the OSPF underlay.
#
# WHY THIS EXISTS
#   Not to save you from understanding the commands - every one of them is
#   explained in the .conf files beside this script, and at the defense you
#   will be asked to type and narrate them by hand.
#
#   It exists because pasting forty lines into a GNS3 telnet console drops
#   characters, and a dropped character becomes a configuration bug you then
#   debug as if it were real. Running the commands through `docker exec`
#   removes both the paste and the chance of typing into the wrong console.
#
# WHY EVERYTHING GOES THROUGH vtysh AND NOT `ip addr add`
#   An address set with `ip addr add` lives only in the kernel and dies when
#   the node restarts - while the OSPF configuration, which FRR writes to
#   /etc/frr/frr.conf, survives. That leaves a router with a complete routing
#   configuration and no addresses to run it on, which looks like a protocol
#   fault and is not one. Put both in vtysh and one `write memory` persists
#   the lot.
#
# USAGE   bash p3-up.sh          (from inside P3/, with the project started)
# ---------------------------------------------------------------------------

set -u
LOGIN="${LOGIN:-hel-magh}"

# Run vtysh commands inside one router's container.
#   GNS3 names its containers GNS3.<node-name>.<project-uuid>, so filtering on
#   the node name finds it without looking up an ID - and without picking the
#   wrong console tab, which is the most common way to configure the wrong node.
r() {
    local n="routeur-$LOGIN-$1"; shift
    local c; c=$(docker ps -qf "name=$n")
    if [ -z "$c" ]; then
        echo "ERROR: $n is not running. Is the P3 project started in GNS3?" >&2
        exit 1
    fi
    printf '%-22s ' "$n"
    docker exec "$c" vtysh "$@" >/dev/null && echo "configured"
}

echo "== layer 1 and 2: addresses + OSPF"

# --- spine -----------------------------------------------------------------
# Three /30s, one per leaf. The loopback is this router's identity: OSPF
# router-id, BGP router-id, and later the source of its BGP sessions.
# `ip ospf network point-to-point` on every fabric link: a /30 holds exactly
# two routers, so the DR/BDR election a broadcast network runs is pure
# overhead - and in virtual labs it sometimes hangs instead of completing.
r 1 -c "configure terminal" \
    -c "interface lo"   -c "ip address 1.1.1.1/32"  -c "exit" \
    -c "interface eth0" -c "ip address 10.1.1.1/30" -c "ip ospf network point-to-point" -c "exit" \
    -c "interface eth1" -c "ip address 10.1.1.5/30" -c "ip ospf network point-to-point" -c "exit" \
    -c "interface eth2" -c "ip address 10.1.1.9/30" -c "ip ospf network point-to-point" -c "exit" \
    -c "router ospf" \
      -c "ospf router-id 1.1.1.1" \
      -c "network 1.1.1.1/32 area 0" \
      -c "network 10.1.1.0/30 area 0" \
      -c "network 10.1.1.4/30 area 0" \
      -c "network 10.1.1.8/30 area 0" \
    -c "end" -c "write memory"

# --- leaves ----------------------------------------------------------------
# Identical to each other except for four values: loopback, eth0 address,
# router-id, and which /30 they advertise. That sameness is why every leaf
# is cabled to the spine on eth0 - a misbehaving one can be diffed against
# its two siblings in seconds.
#
# Note the network statements advertise the /30's NETWORK address, not the
# router's own: 10.1.1.6 lives inside 10.1.1.4/30.
leaf() {   # leaf <n> <loopback> <eth0 addr> <fabric /30>
    r "$1" -c "configure terminal" \
           -c "interface lo"   -c "ip address $2/32" -c "exit" \
           -c "interface eth0" -c "ip address $3"    -c "ip ospf network point-to-point" -c "exit" \
           -c "router ospf" \
             -c "ospf router-id $2" \
             -c "network $2/32 area 0" \
             -c "network $4 area 0" \
           -c "end" -c "write memory"
}

leaf 2 1.1.1.2 10.1.1.2/30  10.1.1.0/30
leaf 3 1.1.1.3 10.1.1.6/30  10.1.1.4/30
leaf 4 1.1.1.4 10.1.1.10/30 10.1.1.8/30

# --- layer 3: the VTEPs ----------------------------------------------------
# ON THE LEAVES ONLY. The spine gets nothing here: it is a pure IP router
# that forwards already-wrapped packets and reflects BGP routes. It never
# encapsulates, has no bridge, and has never heard of VNI 10. Creating
# vxlan10 on the spine is the clearest sign of still thinking in Part 2.
#
# These are KERNEL objects, not FRR configuration, so unlike everything
# above they do NOT survive a node restart - nothing writes them to a file.
# That is why this script exists and why it is safe to re-run.
vtep() {   # vtep <leaf-n> <its loopback>
    local n="routeur-$LOGIN-$1"; shift
    local lo="$1"
    local c; c=$(docker ps -qf "name=$n")
    if [ -z "$c" ]; then echo "ERROR: $n not running." >&2; exit 1; fi
    printf '%-22s ' "$n"
    docker exec "$c" sh -c "
      # id 10        the VNI, same on every leaf
      # dstport 4789 the IANA port; Linux would otherwise default to 8472
      # local $lo    source the outer packets from the LOOPBACK, not an
      #              interface - a loopback cannot go down, so the tunnel
      #              survives any single link failing
      # nolearning   switch OFF data-plane MAC learning: EVPN installs
      #              those entries from BGP, and if the kernel also learns
      #              on its own the two overwrite each other
      # no 'remote', no 'group' - that absence IS Part 3. Peers come from BGP.
      ip link show vxlan10 >/dev/null 2>&1 || \
        ip link add vxlan10 type vxlan id 10 dstport 4789 local $lo nolearning
      ip link show br0 >/dev/null 2>&1 || ip link add br0 type bridge
      ip link set br0 up
      ip link set eth1 up
      ip link set eth1 master br0
      ip link set vxlan10 up
      ip link set vxlan10 master br0
      # Answer ARP locally from what EVPN already told us, instead of
      # flooding the request across the whole fabric.
      ip link set vxlan10 type bridge_slave neigh_suppress on learning off
    " && echo "VTEP up"
}

echo
echo "== layer 3: VTEPs on the leaves"
vtep 2 1.1.1.2
vtep 3 1.1.1.3
vtep 4 1.1.1.4

# --- the hosts -------------------------------------------------------------
# One address each, in 20.1.1.0/24, on eth1 - the interface the cabling
# table puts the leaf on. No gateway: all three believe they share a cable,
# which is exactly the illusion the overlay has to produce.
host() {   # host <n> <addr>
    local n="host-$LOGIN-$1"
    local c; c=$(docker ps -qf "name=$n")
    if [ -z "$c" ]; then echo "ERROR: $n not running." >&2; exit 1; fi
    printf '%-22s ' "$n"
    docker exec "$c" sh -c "ip addr add $2/24 dev eth1 2>/dev/null; ip link set eth1 up" && echo "$2/24 on eth1"
}

echo
echo "== the hosts"
host 1 20.1.1.1
host 2 20.1.1.2
host 3 20.1.1.3

# --- the gate into layer 3 -------------------------------------------------
# OSPF needs a few seconds to form adjacencies: hello, two-way, exchange, full.
echo
echo "== waiting for OSPF adjacencies"
sleep 12

echo
echo "== spine neighbours (want 3, all Full)"
docker exec "$(docker ps -qf "name=routeur-$LOGIN-1")" vtysh -c "show ip ospf neighbor"

echo
echo "== leaf 2 -> leaf 3 loopback (proves OSPF distributed the loopbacks)"
docker exec "$(docker ps -qf "name=routeur-$LOGIN-2")" ping -c2 1.1.1.3

echo
echo "== VTEP state on each leaf (want: master br0, local <loopback>, nolearning)"
for n in 2 3 4; do
    printf -- '-- routeur-%s-%s\n' "$LOGIN" "$n"
    docker exec "$(docker ps -qf "name=routeur-$LOGIN-$n")" ip -d link show vxlan10 | sed 's/^/   /'
done

echo
echo "== NOTE: hosts cannot reach each other yet, and that is correct."
echo "   The tunnels exist but no leaf knows where any other leaf is -"
echo "   there is no 'remote' and no 'group'. BGP EVPN supplies that in"
echo "   the next layer. A ping between hosts now SHOULD fail."
