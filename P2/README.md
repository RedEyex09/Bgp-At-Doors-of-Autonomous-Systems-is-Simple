# P2 — VXLAN over a switched underlay

Two hosts in `30.1.1.0/24` that believe they share a cable, while two
routers and a switch sit between them. The routers wrap the hosts'
Ethernet frames in UDP (VXLAN, VNI 10, port 4789) and carry them across
a separate `10.1.1.0/24` network.

Delivered in both modes the subject asks for: **static** (`_s`, a
hand-typed peer) and **group** (`_g`, multicast flooding).

## Topology

Read it as the path one ping takes:

```
OVERLAY   30.1.1.0/24   one broadcast domain, stretched across the tunnel

    host-hel-magh-1          eth1  30.1.1.1/24
          |                        no gateway: it thinks host 2 is a neighbour
          |  plain Ethernet frame
          v
    routeur-hel-magh-1
          br0 = eth1 + vxlan10     the bridge joins the host side to the tunnel
          eth0  10.1.1.1/24        VNI 10, UDP 4789, remote 10.1.1.2
          |
          |  the same frame, now wrapped in UDP  (+50 bytes)
          v
    switch-hel-magh                plain layer 2; knows nothing about VXLAN,
          |                        and only ever sees the outer header
          v
    routeur-hel-magh-2
          eth0  10.1.1.2/24        VNI 10, UDP 4789, remote 10.1.1.1
          br0 = eth1 + vxlan10     unwraps, then floods onto the host side
          |
          |  the original frame again, byte for byte
          v
    host-hel-magh-2          eth1  30.1.1.2/24

UNDERLAY  10.1.1.0/24   the real network the wrapped packets travel on
```

| Node | Interface | Address | Purpose |
|---|---|---|---|
| `host-hel-magh-1` | eth1 | `30.1.1.1/24` | overlay |
| `host-hel-magh-2` | eth1 | `30.1.1.2/24` | overlay |
| `routeur-hel-magh-1` | eth0 | `10.1.1.1/24` | underlay |
| `routeur-hel-magh-1` | eth1 | none | bridge port, faces host 1 |
| `routeur-hel-magh-2` | eth0 | `10.1.1.2/24` | underlay |
| `routeur-hel-magh-2` | eth1 | none | bridge port, faces host 2 |

## Reproduce, in this order

**1. Images — Part 2 adds none.**

It reuses `host_hel-magh:latest` and `routeur_hel-magh:latest` exactly as
Part 1 built them. Everything new here is configuration applied to
already-running containers. If you have not produced them yet:

```sh
make build        # from inside P2/ — delegates to P1
```

There is deliberately no `host/` or `router/` folder here. The Dockerfiles
live once, in `P1/`, because **Part 2 builds no image of its own**: every
command in the config files runs inside a container that is already
running. Copying them into each part would mean three copies drifting
apart the first time one of them changes.

**2. Import the topology.**

*File → Import portable project → `P2/P2.gns3project`*

**3. Start all five nodes, then apply the configuration.**

Either type the commands from the config files into each console — which
is what you must be able to do at the defense — or restore a working
state in one command:

```sh
make up       # static mode
make group    # multicast mode
make down     # tear it back down
make mode     # which mode is loaded right now
```

Switching between the two needs nothing in between &mdash; `p2-up.sh` deletes
`vxlan10` before recreating it. Use `make mode` to confirm which one is live,
because a passing ping cannot tell you: both modes ping fine.

`make` with no target lists every available target.

## Verify, in this order

Each step depends on the ones above it, so the **first failure is the real
fault** — stop there rather than running the rest. `make check` runs all of
them in order and stops at the first one that fails:

```sh
make check
```

Or one at a time, with the raw command each wraps:

| Target | Checks | Command it runs |
|---|---|---|
| `make cabling` | 0a. the links are where you think | reads `P2.gns3` from the GNS3 project folder |
| `make state` | 0b. all four nodes configured *now* | `docker exec … 'hostname; ip -br addr; bridge link show'` |
| `make underlay` | 1. the underlay carries traffic | `ping -c3 10.1.1.2` from router 1 |
| `make ping` | 2. the overlay carries traffic | `ping -c3 30.1.1.2` from host 1 |
| `make macs` | 3. the MAC address tables | `brctl showmacs br0` on both routers |
| `make capture` | 4. packet inspection (mandatory) | `tcpdump -ni eth0 -vv udp port 4789` while host 1 pings |

Every one of those is a command you must be able to type and explain by
hand; the targets only save you retyping them.

**What `ttl=64` proves.** Linux sends 64, and every IP router decrements it
by one. Getting 64 back after crossing two routers and a switch means the
packet made zero routed hops — it was bridged inside a tunnel. That single
number is the strongest evidence in Part 2, stronger than the ping itself.

## Two things that will cost you an afternoon

**Nothing survives a node restart.** `ip` writes to a kernel namespace, not
to a file. Stopping a node — or changing a link, or reopening the project —
wipes every address, bridge and tunnel, silently, leaving a canvas that
looks untouched. Run check 0b before debugging anything.

**`LOWER_UP` does not mean a cable is attached.** On a GNS3 Docker node each
adapter is one end of a veth pair, which is up as soon as it exists whether
or not GNS3 wired the far end. A host with one cable shows `LOWER_UP` on
both interfaces. Use check 0a, which reads the project file and cannot lie.

## What is in this folder

```
routeur-hel-magh-1_s        static mode, fully commented
routeur-hel-magh-2_s        static mode, the mirror
routeur-hel-magh-1_g        multicast (group) mode
routeur-hel-magh-2_g        multicast (group) mode
host-hel-magh-1             overlay host
host-hel-magh-2             overlay host
Makefile                    up / group / down / check / capture (run: make)
p2-up.sh                    restore a working state after a restart
P2.gns3project              the exported topology (Zip)
```
