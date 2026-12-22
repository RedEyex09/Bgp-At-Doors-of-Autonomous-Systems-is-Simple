# P2 - drive and verify the VXLAN overlay
#
# These targets are thin wrappers over commands documented in the
# config files beside this Makefile. They exist to make a restart
# cheap to recover from, not to replace knowing the commands: at the
# defense you will be asked to type and narrate them by hand.
#
# The configuration itself lives in p2-up.sh, because it needs real
# shell logic (mode switching, a check that the project is running)
# that would be unreadable as a make recipe.

LOGIN ?= hel-magh
R1    := routeur-$(LOGIN)-1
R2    := routeur-$(LOGIN)-2
H1    := host-$(LOGIN)-1
H2    := host-$(LOGIN)-2
CONFIGS := routeur-$(LOGIN)-1_s routeur-$(LOGIN)-1_g \
           routeur-$(LOGIN)-2_s routeur-$(LOGIN)-2_g \
           host-$(LOGIN)-1 host-$(LOGIN)-2

# 42 convention: a bare `make` does the main thing. Here that is: bring the
# overlay up, then prove it works. If the project is not started in GNS3,
# `up` stops with a clear message rather than failing obscurely.
.DEFAULT_GOAL := all
# The order of `check` matters: each step depends on the ones above it,
# so the first failure is the real fault. Never let -j reorder them.
.NOTPARALLEL:
.PHONY: all help build up group down restart check files mode cabling state underlay ping macs capture

# `all` is what a bare `make` runs: configure, then verify.
all: up check

help:
	@echo "P2 - VXLAN over a switched underlay"
	@echo
	@echo "  make           same as 'make all' = 'make up' then 'make check'"
	@echo "  make build     build the images (delegates to P1 - none are built here)"
	@echo "  make up        apply the static configuration to all four nodes"
	@echo "  make group     apply the multicast (group) configuration instead"
	@echo "  make down      remove vxlan10, br0 and the addresses"
	@echo "  make restart   what to re-apply after a node restart (all of it)"
	@echo
	@echo "  make check     run the whole verification sequence, in order"
	@echo "  make files     just the deliverables - no Docker, no GNS3 needed"
	@echo "  make mode      which mode is loaded right now, static or multicast"
	@echo "  make cabling   0a. read the links out of the project file"
	@echo "  make state     0b. show all four nodes as they are right now"
	@echo "  make underlay  1.  router 1 pings router 2"
	@echo "  make ping      2.  host 1 pings host 2   (expect ttl=64)"
	@echo "  make macs      3.  MAC address table on both routers"
	@echo "  make capture   4.  packet inspection (mandatory evidence)"

# Part 2 introduces no image of its own. It reuses host_$(LOGIN) and
# routeur_$(LOGIN) exactly as P1 built them - every command in the config
# files runs inside an already-running container, so nothing here changes
# an image. This target delegates rather than duplicating the Dockerfiles,
# which would mean three copies drifting apart the first time one changes.
build:
	@$(MAKE) --no-print-directory -C ../P1 build

up:
	@bash p2-up.sh static

group:
	@bash p2-up.sh group

# Every part answers "what do I re-apply after a restart?". Part 2's answer is
# the worst of the three, and saying so is the point: nothing here is written
# to a file. Addresses, the bridge and the tunnel are all kernel state, so a
# restart - or moving a cable, or reopening the project - loses the lot.
restart:
	@echo "Part 2 persists nothing. Every address, br0 and vxlan10 are kernel"
	@echo "state, so a node restart loses all of it. Re-applying everything is"
	@echo "the only option, which is what 'make up' does."
	@echo "In multicast mode run 'make group' instead."
	@echo
	@$(MAKE) --no-print-directory up

# The graded deliverables. Needs neither Docker nor GNS3. Same target name in
# P1 and P3.
files:
	@echo "== files the subject asks for"
	@miss=0; \
	for f in $(CONFIGS) Makefile README.md p2-up.sh P2.gns3project; do \
		if [ -s "$$f" ]; then echo "   ok       $$f"; \
		else echo "   MISSING  $$f"; miss=1; fi; \
	done; \
	echo; \
	echo "   6 configs = 2 routers x 2 modes + 2 hosts, one per equipment"; \
	[ "$$miss" -eq 0 ] || { echo "   incomplete - see MISSING above"; exit 1; }

# Not needed to switch modes any more - p2-up.sh deletes vxlan10 before it
# recreates it. Still the way to get back to a clean slate.
down:
	@for n in $(R1) $(R2); do \
		c=$$(docker ps -qf name=$$n); \
		if [ -n "$$c" ]; then \
			docker exec $$c sh -c 'ip link del vxlan10 2>/dev/null; ip link del br0 2>/dev/null; ip addr flush dev eth0' || true; \
			echo "  $$n torn down"; \
		fi; \
	done
	@for n in $(H1) $(H2); do \
		c=$$(docker ps -qf name=$$n); \
		if [ -n "$$c" ]; then \
			docker exec $$c sh -c 'ip addr flush dev eth1; ip neigh flush all' || true; \
			echo "  $$n torn down"; \
		fi; \
	done

# Each step depends on the ones above it, so the FIRST failure is
# the real fault. `set -e` inside each recipe stops there.
check: cabling state underlay ping macs
	@echo
	@echo 'All checks passed. Run: make capture   (the mandatory evidence)'

# Reads the topology from GNS3's own project file - the only source
# that cannot be misread. Both host links must say adapter1.
# LOWER_UP does not tell you this: on a Docker node every adapter is
# one end of a veth pair and is up whether or not GNS3 cabled it.
cabling:
	@echo "== 0a. cabling (both host links must read adapter1 <-> adapter1)"
	@for f in $$HOME/GNS3/projects/*/P2.gns3; do \
		[ -e "$$f" ] || continue; \
		python3 -c "import json,sys;d=json.load(open(sys.argv[1]));n={x['node_id']:x['name'] for x in d['topology']['nodes']};[print('  '+' <-> '.join(n[p['node_id']]+' adapter'+str(p['adapter_number']) for p in l['nodes'])) for l in d['topology']['links']]" "$$f"; \
	done

# Run this FIRST whenever something stops working. Stopping a node -
# or changing a link, or reopening the project - wipes every address,
# bridge and tunnel, silently, leaving the canvas looking untouched.
state:
	@echo "== 0b. live state of all four nodes"
	@for c in $$(docker ps --format '{{.Names}}'); do \
		echo "-- $$c"; \
		docker exec $$c sh -c 'hostname; ip -br addr; bridge link show 2>/dev/null' | sed 's/^/   /'; \
	done

underlay:
	@echo "== 1. underlay: $(R1) -> 10.1.1.2"
	@docker exec $$(docker ps -qf name=$(R1)) ping -c3 10.1.1.2

# ttl=64 is the point. Linux sends 64 and every IP router decrements
# it by one, so 64 arriving after two routers and a switch proves
# zero routed hops: the frame was bridged inside a tunnel.
ping:
	@echo "== 2. overlay: $(H1) -> 30.1.1.2   (expect 0% loss AND ttl=64)"
	@docker exec $$(docker ps -qf name=$(H1)) ping -c3 30.1.1.2

macs:
	@echo "== 3. MAC address tables"
	@for n in $(R1) $(R2); do \
		echo "-- $$n"; \
		docker exec $$(docker ps -qf name=$$n) brctl showmacs br0 | sed 's/^/   /'; \
	done

# The correction sheet makes this one non-optional. Every captured
# packet shows two IP headers: outer 10.1.1.1 > 10.1.1.2 on UDP 4789
# with vni 10, and inside it the original 30.1.1.1 > 30.1.1.2 ICMP.
capture:
	@echo "== 4. packet inspection on $(R1) eth0 while $(H1) pings"
	@r=$$(docker ps -qf name=$(R1)); h=$$(docker ps -qf name=$(H1)); \
	docker exec $$r timeout 8 tcpdump -ni eth0 -vv udp port 4789 & \
	sleep 2; \
	docker exec $$(docker ps -qf name=$(H1)) ping -c3 30.1.1.2; \
	wait

# Which mode is actually loaded. A passing ping cannot tell you: static and
# multicast both work, so the only honest answer is to read the interface.
mode:
	@command -v docker >/dev/null 2>&1 || { \
		echo "  docker not found - run this where GNS3 runs"; exit 1; }
	@for n in $(R1) $(R2); do \
		c=$$(docker ps -qf name=$$n 2>/dev/null); \
		if [ -z "$$c" ]; then echo "  $$n  not running"; continue; fi; \
		d=$$(docker exec $$c ip -d link show vxlan10 2>/dev/null \
		     | grep -oE 'group [0-9.]+|remote [0-9.]+' | head -1); \
		case "$$d" in \
		  group*)  echo "  $$n  multicast  ($$d)" ;; \
		  remote*) echo "  $$n  static     ($$d)" ;; \
		  *)       echo "  $$n  no vxlan10 - run make up or make group" ;; \
		esac; \
	done
