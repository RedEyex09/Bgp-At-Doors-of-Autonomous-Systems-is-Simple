# P1 — GNS3 configuration with Docker

Two Docker images (one end device, one router), registered as GNS3
templates and connected by a single link.

## Reproduce, in this order

**1. Produce the two Docker images.**

The exported project references images by *tag*, not by content, so the
images must exist in your local Docker daemon before the import. Either
route works — the first is cheap, the second needs no network:

```sh
cd P1 && make build             # build from the Dockerfiles
# or
make load                       # load the pre-built images.tar.gz
```

Then confirm the tags Docker holds are the ones the project asks for.
`make verify` compares the two and **exits non-zero if they differ**, so
you find out now rather than when a node refuses to start:

```sh
make verify
# OK - Docker matches p1.gns3project:
#    host_hel-magh:latest
#    routeur_hel-magh:latest
```

`sh build.sh` still works; it is a wrapper around `make build`.
`make` with no target lists everything.

**2. Register the two GNS3 templates.**

An image is not enough — GNS3 needs a template before anything can be
dragged onto a canvas. *Edit → Preferences → Docker containers → New*,
choose the existing image, and set:

| Template | Image | Adapters | Console |
|---|---|---|---|
| `host_hel-magh` | `host_hel-magh:latest` | 2 | telnet |
| `routeur_hel-magh` | `routeur_hel-magh:latest` | 4 | telnet |

**3. Import the topology.**

*File → Import portable project → `P1/p1.gns3project`*. Not "Open" — a
`.gns3project` must be imported.

**4. Start both nodes and open each console.**

## Expected result

```
host-hel-magh-1    hostname      -> host-hel-magh-1
                   busybox       -> BusyBox v1.36.x
                   ip -br link   -> eth0/eth1 up, MACs, NO addresses

routeur-hel-magh-1 hostname                -> routeur-hel-magh-1
                   vtysh -c "show version" -> FRRouting 10.7.1
                   vtysh -c "show daemons" -> mgmtd zebra ospfd bgpd
                                              isisd staticd
```

No IP address is configured on any node. That is deliberate and required:
addressing belongs to the topology, not to the image. Part 3 depends on it
— the type-2 route test needs a host that has a MAC and no IP.

## What is in this folder

```
Makefile              build / verify / save / load / clean  (run: make)
host/Dockerfile       end-device image (Alpine + iproute2 + iputils + tcpdump)
router/Dockerfile     routing image (Debian + FRRouting)
router/daemons        which FRR daemons start: bgpd, ospfd, isisd
router/docker-start   container entry point; starts FRR, keeps PID 1 alive
build.sh              wrapper around `make build`, kept for convenience
images.tar.gz         the same two images, pre-built, for offline import
p1.gns3project        the exported topology (Zip)
*.conf                commented configuration, one file per equipment
```

### A note on `images.tar.gz`

It is kept because it is already in this repository's git history, so
deleting it would not make a clone any smaller — the only thing it still
buys is an import that needs no network.

**If you rebuild the images, do not commit a new tarball.** `build.sh`
covers that case, and a second 60 MB blob would be added to history
permanently.
