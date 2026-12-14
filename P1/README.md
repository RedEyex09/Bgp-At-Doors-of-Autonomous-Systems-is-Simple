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
# OK - Docker matches P1.gns3project:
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

*File → Import portable project → `P1/P1.gns3project`*. Not "Open" — a
`.gns3project` must be imported.

**4. Start both nodes and open each console.**

## Expected result

```
host-hel-magh-1    hostname      -> host-hel-magh-1
                   busybox       -> BusyBox v1.36.x
                   ip -br link   -> eth0/eth1 up, MACs, no addresses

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
P1.gns3project        the exported topology (Zip)
host-hel-magh-1       commented configuration for that node
routeur-hel-magh-1    commented configuration for that node
```

### A note on `images.tar.gz`

It is not in this repository, and `.gitignore` keeps it that way. A
committed one costs about 60 MB of history forever, and the images are
reproducible from the two Dockerfiles anyway — that is the whole reason
`build.sh` and `make build` exist.

`make save` still writes it locally if you want an import that needs no
network, and `make load` reads it back. Just do not commit the result.
