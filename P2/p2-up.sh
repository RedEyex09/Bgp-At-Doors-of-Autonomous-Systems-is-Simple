#!/bin/bash
# Restore the Part 2 runtime configuration after a GNS3 stop/start.
#
# Why this exists
#   Nothing configured with `ip` is written to a file. It lives in the
#   kernel's network namespace for that running container. Stopping a node
#   destroys the namespace, and the container comes back from the image
#   knowing nothing about 30.1.1.2, br0 or vxlan10.
#
#   And it is not only you pressing Stop: changing a link, editing node
#   settings, or closing and reopening the project all restart nodes -
#   silently. The canvas looks identical afterwards.
#
# What this is not
#   A substitute for knowing the commands. Every line below is explained
#   in the config files beside this script, and at the defense you will be
#   asked to type and narrate them by hand. Use this to get back to a
#   working state quickly, not to avoid understanding it.
#
# USAGE
#   Run on the machine where GNS3 runs, with the project started:
#       bash p2-up.sh            # static mode  (default)
#       bash p2-up.sh group      # multicast mode
#
#   vxlan10 is deleted before it is recreated, so switching between the two
#   modes works without a `make down` first. That matters: `ip link add` on an
#   interface that already exists fails with "File exists", and because this
#   script does not stop on errors, an older version of it would carry on and
#   bridge the OLD tunnel - leaving you in static mode, with a passing ping,
#   believing you were in multicast.
#
#   Running it twice still prints "File exists" from `ip addr add`. That one is
#   harmless: the address was already there and is unchanged.

MODE="${1:-static}"

# GNS3 runs each node as an ordinary Docker container named
# GNS3.<node-name>.<project-uuid>, so the local Docker daemon can reach
# all four without opening a single console - which also removes the most
# common mistake in this project: typing into the wrong console tab.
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

# The one line that differs between the two modes.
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

# A stale ARP entry pointing at an interface that has since changed will
# make ping fail silently, with no "Destination Host Unreachable" to warn
# you, because the host thinks it already knows the answer.
docker exec "$H1" ip neigh flush all
docker exec "$H2" ip neigh flush all

echo "--- test: host-hel-magh-1 -> host-hel-magh-2"
docker exec "$H1" ping -c3 30.1.1.2
