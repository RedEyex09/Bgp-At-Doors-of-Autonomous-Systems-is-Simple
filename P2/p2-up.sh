#!/bin/bash
# Re-apply the Part 2 configuration after a node restart. Every command
# below is explained in the config files next to this script.
#
#   bash p2-up.sh          static mode (default)
#   bash p2-up.sh group    multicast mode
#
# vxlan10 is deleted before being recreated, so switching modes needs no
# `make down` first. "File exists" from `ip addr add` on a re-run is
# harmless.

MODE="${1:-static}"

# GNS3 names its containers GNS3.<node-name>.<uuid>, so filtering on the
# node name reaches all four without opening a console.
R1=$(docker ps -qf name=routeur-hel-magh-1)
R2=$(docker ps -qf name=routeur-hel-magh-2)
H1=$(docker ps -qf name=host-hel-magh-1)
H2=$(docker ps -qf name=host-hel-magh-2)

for v in R1 R2 H1 H2; do
    if [ -z "${!v}" ]; then
        echo "ERROR: $v not found. Is the project started in GNS3?" >&2
        exit 1
    fi
done

# The only line that differs between the modes.
if [ "$MODE" = "group" ]; then
    VX1="ip link add vxlan10 type vxlan id 10 group 239.1.1.1 dstport 4789 dev eth0"
    VX2="$VX1"                      # identical on both: that is the point
else
    VX1="ip link add vxlan10 type vxlan id 10 remote 10.1.1.2 dstport 4789 dev eth0"
    VX2="ip link add vxlan10 type vxlan id 10 remote 10.1.1.1 dstport 4789 dev eth0"
fi

echo "--- routeur-hel-magh-1  ($MODE)"
docker exec "$R1" sh -c "
ip addr add 10.1.1.1/24 dev eth0
ip link set eth0 up
ip link set eth1 up
ip link add br0 type bridge
ip link set br0 up
ip link set eth1 master br0
ip link del vxlan10 2>/dev/null
$VX1
ip link set vxlan10 up
ip link set vxlan10 master br0
"

echo "--- routeur-hel-magh-2  ($MODE)"
docker exec "$R2" sh -c "
ip addr add 10.1.1.2/24 dev eth0
ip link set eth0 up
ip link set eth1 up
ip link add br0 type bridge
ip link set br0 up
ip link set eth1 master br0
ip link del vxlan10 2>/dev/null
$VX2
ip link set vxlan10 up
ip link set vxlan10 master br0
"

echo "--- hosts"
docker exec "$H1" sh -c 'ip addr add 30.1.1.1/24 dev eth1; ip link set eth1 up; ip link set eth0 down'
docker exec "$H2" sh -c 'ip addr add 30.1.1.2/24 dev eth1; ip link set eth1 up; ip link set eth0 down'

# A stale ARP entry makes the ping fail silently - the host thinks it
# already knows the answer.
docker exec "$H1" ip neigh flush all
docker exec "$H2" ip neigh flush all

echo "--- test: host-hel-magh-1 -> host-hel-magh-2"
docker exec "$H1" ping -c3 30.1.1.2
