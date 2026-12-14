# P3 — BGP EVPN over a routed underlay

Part 2 built a tunnel and told each end where the other one was. That does
not scale: `n` VTEPs need `n-1` entries each, and every new router means
editing all the existing ones. Part 3 removes the typing. The VXLAN
interfaces here have no `remote` and no `group` at all — BGP EVPN
distributes the peer list instead, over a fabric that OSPF routes.

## Topology

```
                      routeur-hel-magh-1          spine, route reflector
                        lo 1.1.1.1/32              no VXLAN, no bridge
              eth0 ---------- eth1 ---------- eth2
          10.1.1.1/30     10.1.1.5/30      10.1.1.9/30
                |               |                |
          10.1.1.2/30     10.1.1.6/30      10.1.1.10/30
              eth0            eth0             eth0
      routeur-hel-magh-2  routeur-hel-magh-3  routeur-hel-magh-4
         lo 1.1.1.2/32      lo 1.1.1.3/32      lo 1.1.1.4/32
          vxlan10 + br0      vxlan10 + br0      vxlan10 + br0
              eth1            eth1             eth1
                |               |                |
              eth1            eth1             eth1
        host-hel-magh-1   host-hel-magh-2   host-hel-magh-3
           20.1.1.1/24       20.1.1.2/24      20.1.1.3/24
```

One AS (1), one area (0), one VNI (10), UDP 4789. The three hosts share
20.1.1.0/24 and have no gateway — as far as they can tell they are on one
cable.

## Reproduce, in this order

```sh
make up        # applies the five layers, stopping at the first failure
make check     # the six gates
```

Or one layer at a time, which is how it was built the first time:

```sh
make addressing && make check-addr
make ospf       && make check-ospf
make vtep       && make check-vtep
make ibgp       && make check-bgp
make evpn       && make check-evpn
make ping
```

`make help` lists the lot. Every layer has a script beside it
(`1-addressing.sh` … `5-evpn.sh`) if you would rather read than run.

## Two things that will cost you an afternoon

**Layer 3 is the only one that does not survive a restart.** Layers 1, 2, 4
and 5 go through vtysh, so FRR writes them to `/etc/frr/frr.conf` and they
come back. The VXLAN interface and the bridge are kernel objects that
nothing writes down. A restarted leaf returns with BGP Established and
advertising nothing at all, because `advertise-all-vni` advertises the VNIs
present in the kernel and there are none. `make restart` re-runs layer 3
alone, which is all that is needed.

**A healthy BGP session proves nothing about the data plane.** `check-bgp`
passing means the neighbours are configured and talking. It does not mean a
single MAC address has moved. Before layer 5 the sessions sit at `Idle`,
which is correct — `remote-as` defines a peer, but until an address family
is activated the two ends have nothing to agree on. And `show bgp summary`
reports "No BGP neighbors found" even when everything is fine, because it
defaults to IPv4 unicast and `no bgp default ipv4-unicast` turned that off.
Use `show bgp l2vpn evpn summary`.

## What is in this folder

```
routeur-hel-magh-1          spine / route reflector, fully commented
routeur-hel-magh-2          leaf, fully commented
routeur-hel-magh-3          leaf, the mirror
routeur-hel-magh-4          leaf, the mirror
host-hel-magh-1             overlay host
host-hel-magh-2             overlay host
host-hel-magh-3             overlay host
Makefile                    up / check / restart / ping / capture (run: make)
_lib.sh                     shared helpers, sourced by the layer scripts
1-addressing.sh             layer 1, loopbacks and the fabric /30s
2-ospf.sh                   layer 2, the OSPF underlay
3-vtep.sh                   layer 3, VXLAN and the bridge  (kernel state)
4-ibgp.sh                   layer 4, the iBGP sessions
5-evpn.sh                   layer 5, the EVPN address family
p3-up.sh                    run all five in order
P3.gns3project              the exported topology (Zip) - not exported yet
```

`P3.gns3project` is the one deliverable still missing: export it from
GNS3 with *File -> Export portable project* once the lab is in the state
`make check` passes, and confirm `/etc/frr` came with it:

```sh
unzip -l P3/P3.gns3project | grep frr
```

The images are the two P1 built — `host_hel-magh:latest` and
`routeur_hel-magh:latest`. Part 3 adds none of its own, so `make build`
here just delegates to P1.
