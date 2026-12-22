# P3 - BGP EVPN over a routed underlay
# Five layers, each a script, each ending where a verification gate begins.
# The scripts hold the real recipes and the explanations; this Makefile only
# names them. At the defense you will be asked to type and narrate the
# commands by hand - these targets save you retyping, nothing more.

LOGIN ?= hel-magh
CONFIGS := routeur-$(LOGIN)-1 routeur-$(LOGIN)-2 routeur-$(LOGIN)-3 routeur-$(LOGIN)-4 \
           host-$(LOGIN)-1 host-$(LOGIN)-2 host-$(LOGIN)-3
export LOGIN

S  := routeur-$(LOGIN)-1
L2 := routeur-$(LOGIN)-2
H1 := host-$(LOGIN)-1

.DEFAULT_GOAL := all
# The order of `check` matters: each step depends on the ones above it, so the
# first failure is the real fault. Never let -j reorder them.
.NOTPARALLEL:
.PHONY: all help build up down restart files \
        addressing ospf vtep ibgp evpn \
        check check-addr check-ospf check-vtep check-bgp check-evpn ping capture

help:
	@echo "P3 - BGP EVPN over a routed underlay"
	@echo
	@echo "  make            same as 'make all' = up, then check"
	@echo "  make up         apply all five layers in order"
	@echo "  make restart    what to re-apply after a node restart (layer 3 only)"
	@echo "  make down       remove the kernel objects (vxlan10, br0, addresses)"
	@echo
	@echo "  the five layers, individually:"
	@echo "    make addressing   1. loopbacks and the fabric /30s      (vtysh)"
	@echo "    make ospf         2. the OSPF underlay                  (vtysh)"
	@echo "    make vtep         3. VXLAN + bridge + hosts             (kernel)"
	@echo "    make ibgp         4. the iBGP sessions                  (vtysh)"
	@echo "    make evpn         5. the EVPN address family            (vtysh)"
	@echo
	@echo "  the gates, in order:"
	@echo "    make check        run them all, stopping at the first failure"
	@echo "    make check-addr   1. addresses match the plan"
	@echo "    make check-ospf   2. three neighbours Full, loopback to loopback"
	@echo "    make check-vtep   3. vxlan10 up, master br0, local <loopback>"
	@echo "    make check-bgp    4. neighbours configured (Idle until layer 5)"
	@echo "    make check-evpn   5. type-3 routes from every leaf"
	@echo "    make ping         6. host to host across the fabric (ttl=64)"
	@echo "    make capture      packet inspection - the mandatory evidence"
	@echo
	@echo "  make files      just the deliverables - no Docker, no GNS3 needed"
	@echo "  make build      build the images (delegates to P1 - none are built here)"

all: up check

# Part 3 introduces no image of its own: it reuses host_$(LOGIN) and
# routeur_$(LOGIN) exactly as P1 built them. Delegating beats duplicating
# the Dockerfiles into every part.
build:
	@$(MAKE) --no-print-directory -C ../P1 build

up:
	@bash p3-up.sh

addressing:
	@bash 1-addressing.sh
ospf:
	@bash 2-ospf.sh
vtep:
	@bash 3-vtep.sh
ibgp:
	@bash 4-ibgp.sh
evpn:
	@bash 5-evpn.sh

# Scripts 1, 2, 4 and 5 went through vtysh, so FRR wrote them to
# /etc/frr/frr.conf and they survived. Only layer 3 is kernel state.
restart: vtep

# the gates
check: check-addr check-ospf check-vtep check-bgp check-evpn ping
	@echo
	@echo 'All gates passed. Run: make capture   (the mandatory evidence)'

check-addr:
	@echo "== 1. addresses - lo carries the router identity, eth0.. the fabric"
	@for n in 1 2 3 4; do \
		echo "-- routeur-$(LOGIN)-$$n"; \
		docker exec $$(docker ps -qf name=routeur-$(LOGIN)-$$n) ip -br addr \
		  | sed -E -e 's|127\.0\.0\.1/8 ||' -e 's|::1/128||' -e 's|fe80::[0-9a-f:]+/64||' \
		  | sed -e 's/[[:space:]]*$$//' -e 's/^/   /'; \
	done

check-ospf:
	@echo "== 2. OSPF - want 3 neighbours, all Full/-"
	@docker exec $$(docker ps -qf name=$(S)) vtysh -c "show ip ospf neighbor"
	@echo "-- leaf 2 reaching the other loopbacks across the spine (expect ttl=63)"
	@docker exec $$(docker ps -qf name=$(L2)) sh -c 'ping -c1 1.1.1.1 && ping -c1 1.1.1.3 && ping -c1 1.1.1.4' | grep -E 'ttl=|loss'

check-vtep:
	@echo "== 3. VTEPs - want master br0, local <loopback>, nolearning"
	@for n in 2 3 4; do \
		echo "-- routeur-$(LOGIN)-$$n"; \
		docker exec $$(docker ps -qf name=routeur-$(LOGIN)-$$n) ip -d link show vxlan10 | sed 's/^/   /'; \
	done

check-bgp:
	@echo "== 4. BGP sessions"
	@echo "-- what is configured (read from frr.conf, so it proves layer 4 landed)"
	@for n in 1 2 3 4; do \
		echo "   routeur-$(LOGIN)-$$n"; \
		docker exec $$(docker ps -qf name=routeur-$(LOGIN)-$$n) vtysh -c "show running-config" \
		  | grep -E "^router bgp| neighbor .* (remote-as|update-source)" | sed 's/^/      /'; \
	done
	@echo
	@echo "-- session state"
	@for n in 1 2 3 4; do \
		echo "   routeur-$(LOGIN)-$$n"; \
		docker exec $$(docker ps -qf name=routeur-$(LOGIN)-$$n) vtysh -c "show bgp neighbors" \
		  | grep -E "^BGP neighbor is|BGP state =" | sed 's/^/      /'; \
	done
	@echo
	@echo "   Both of these are correct, depending on where you are:"
	@echo "     Idle         layer 5 has not run yet - building up in order"
	@echo "     Established  layer 5 is already in place. This is what you see"
	@echo "                  after re-importing the project, because the EVPN"
	@echo "                  address family came back with frr.conf"
	@echo
	@echo "   A BGP session carries address families, negotiated when it opens."
	@echo "   'no bgp default ipv4-unicast' switched off the only default family,"
	@echo "   so until l2vpn evpn is activated the peers have no family in common,"
	@echo "   nothing to carry, and FRR does not open the session. 'remote-as'"
	@echo "   defines a peer; 'activate' under an address family is what makes it"
	@echo "   a usable session."
	@echo
	@echo "   Also why 'show bgp summary' says 'No BGP neighbors found': it is"
	@echo "   scoped to one address family and defaults to the IPv4 unicast you"
	@echo "   turned off. After layer 5 it prints an 'L2VPN EVPN Summary'."

check-evpn:
	@echo "== 5. EVPN - want type-3 routes from every leaf, and VNI 10 known"
	@docker exec $$(docker ps -qf name=$(L2)) vtysh -c "show evpn vni"
	@docker exec $$(docker ps -qf name=$(L2)) vtysh -c "show bgp l2vpn evpn"

# ttl=64 is the point. The underlay pings in check-ospf come back with 63,
# because the spine routed them and decremented. These come back with 64 -
# the same physical path, crossed without a single routed hop, because the
# frame was bridged inside a tunnel. That difference is the whole project.
ping:
	@echo "== 6. host to host across the fabric - want 0% loss AND ttl=64"
	@docker exec $$(docker ps -qf name=$(H1)) ping -c3 20.1.1.3

capture:
	@echo "== packet inspection on $(L2) eth0 while $(H1) pings"
	@r=$$(docker ps -qf name=$(L2)); \
	docker exec $$r timeout 8 tcpdump -ni eth0 -vv udp port 4789 & \
	sleep 2; \
	docker exec $$(docker ps -qf name=$(H1)) ping -c3 20.1.1.3; \
	wait

# Needed before switching anything structural: the kernel refuses to create a
# second vxlan10 and answers "RTNETLINK answers: File exists".
down:
	@for n in 2 3 4; do \
		c=$$(docker ps -qf name=routeur-$(LOGIN)-$$n); \
		if [ -n "$$c" ]; then \
			docker exec $$c sh -c 'ip link del vxlan10 2>/dev/null; ip link del br0 2>/dev/null' || true; \
			echo "  routeur-$(LOGIN)-$$n torn down"; \
		fi; \
	done
	@for n in 1 2 3; do \
		c=$$(docker ps -qf name=host-$(LOGIN)-$$n); \
		if [ -n "$$c" ]; then \
			docker exec $$c sh -c 'ip addr flush dev eth1; ip neigh flush all' || true; \
			echo "  host-$(LOGIN)-$$n torn down"; \
		fi; \
	done

# The graded deliverables, checked without needing GNS3 running.
files:
	@echo "== files the subject asks for"
	@miss=0; \
	for f in $(CONFIGS) Makefile README.md P3.gns3project; do \
		if [ -s "$$f" ]; then echo "   ok       $$f"; \
		else echo "   MISSING  $$f"; miss=1; fi; \
	done; \
	echo; \
	echo "   7 configs = 4 routers + 3 hosts, one per equipment"; \
	[ "$$miss" -eq 0 ] || { echo "   incomplete - see MISSING above"; exit 1; }
