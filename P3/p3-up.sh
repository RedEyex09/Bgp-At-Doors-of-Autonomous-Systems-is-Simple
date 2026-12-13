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
