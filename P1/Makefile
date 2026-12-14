# P1 - build the two Docker images the GNS3 project references
#
# This Makefile is the implementation. build.sh is a thin wrapper
# that calls `make build`, so either entry point works and the tags
# are defined in exactly one place.
#
# The tags below have to match what P1.gns3project references, because
# a portable project stores image NAMES, not images. `make verify`
# compares the two and fails if they disagree.
#
# Override the login if you are reusing this elsewhere:
#     make build LOGIN=someone
#
# NOTE the underscore in the image names and the hyphen in the node
# names. Docker tags allow underscores; GNS3 node names must be
# RFC 1123 hostnames (letters, digits, hyphens), so they differ on
# purpose and both are correct.

LOGIN      ?= hel-magh
HOST_IMG   := host_$(LOGIN):latest
ROUTER_IMG := routeur_$(LOGIN):latest
CONFIGS    := host-$(LOGIN)-1 routeur-$(LOGIN)-1
PROJECT    := P1.gns3project

# 42 convention: a bare `make` does the main thing. Here that is a build.
.DEFAULT_GOAL := all
.PHONY: all help build verify check test files restart save load clean re

# `all` is what a bare `make` runs. It is an alias for `build`, which is
# the only thing P1 produces.
all: build

help:
	@echo "P1 - Docker images for the BADASS GNS3 topology"
	@echo
	@echo "  make           same as 'make all', which is 'make build'"
	@echo "  make build     build both images with the tags the project needs"
	@echo "  make verify    check those tags against $(PROJECT)"
	@echo "  make check     verify, the deliverables, then look inside both images"
	@echo "  make files     just the deliverables - no Docker, no GNS3 needed"
	@echo "  make restart   what to re-apply after a node restart (nothing, here)"
	@echo "  make save      pack both images into images.tar.gz (offline import)"
	@echo "  make load      load images.tar.gz back into Docker"
	@echo "  make clean     remove both images from Docker"
	@echo "  make re        clean, then build"
	@echo
	@echo "  images: $(HOST_IMG)  $(ROUTER_IMG)"

build:
	docker build -t $(HOST_IMG)   host
	docker build -t $(ROUTER_IMG) router
	@$(MAKE) --no-print-directory verify

# Fails loudly if the images Docker holds are not the ones the
# exported topology asks for. This is the single most common reason
# an imported project refuses to start, and the error GNS3 shows
# never mentions images.
verify:
	@want=$$(mktemp); have=$$(mktemp); \
	unzip -p $(PROJECT) project.gns3 \
		| grep -o '"image": "[^"]*"' \
		| sed 's/.*: "//; s/"$$//' | sort -u > $$want; \
	docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null \
		| grep -E "^(host|routeur)_$(LOGIN):" | sort -u > $$have || true; \
	if diff -q $$want $$have >/dev/null 2>&1; then \
		echo "OK - Docker matches $(PROJECT):"; \
		sed 's/^/   /' $$want; rm -f $$want $$have; \
	else \
		echo "MISMATCH between $(PROJECT) and your Docker images"; \
		echo "  < wanted by the project   > present in Docker"; \
		diff $$want $$have | sed 's/^/   /'; \
		rm -f $$want $$have; \
		exit 1; \
	fi

# A fast, offline check of everything that does not need GNS3: the files
# the subject asks for, the image tags, and what is actually inside the
# two images. It does not replace the clean-slate import rehearsal in
# README.md, which is the only test that proves an evaluator can run this.
# The graded deliverables. Needs neither Docker nor GNS3, so it is the
# cheapest thing to run before handing in. Same target name in P2 and P3.
files:
	@echo "== files the subject asks for"
	@for f in host/Dockerfile router/Dockerfile router/daemons \
	          router/docker-start Makefile README.md $(PROJECT); do \
		if [ -e "$$f" ]; then echo "   ok       $$f"; \
		else echo "   MISSING  $$f"; exit 1; fi; \
	done
	@for f in $(CONFIGS); do \
		if [ -s "$$f" ]; then echo "   ok       $$f"; \
		else echo "   MISSING  $$f (one commented config per equipment)"; exit 1; fi; \
	done

# 'check' is the verb P2 and P3 use for "verify this part", so P1 uses it too.
check: verify files
	@echo
	@echo "== inside $(HOST_IMG)"
	@docker run --rm $(HOST_IMG) busybox 2>&1 | head -1 | sed 's/^/   /'
	@docker run --rm $(HOST_IMG) sh -c 'command -v ip; command -v ping; command -v tcpdump' | sed 's/^/   /'
	@echo "   -- addresses (only lo = no IP configured by default):"
	@docker run --rm $(HOST_IMG) ip -br addr | sed 's/^/      /'
	@echo
	@echo "== inside $(ROUTER_IMG)"
	@echo "   -- daemons the subject requires:"
	@docker run --rm $(ROUTER_IMG) grep -E '^(bgpd|ospfd|isisd)=' /etc/frr/daemons | sed 's/^/      /'
	@docker run --rm $(ROUTER_IMG) sh -c 'command -v vtysh; command -v ip; command -v brctl; command -v tcpdump' | sed 's/^/   /'
	@echo "   -- addresses (only lo = no IP configured by default):"
	@docker run --rm $(ROUTER_IMG) ip -br addr | sed 's/^/      /'
	@echo
	@echo "Images are sound. Now the real test: the clean-slate import in README.md."

# The name this target had before the three parts were lined up.
test: check

# Every part answers "what do I re-apply after a restart?". The answers get
# shorter as the project gets better, and that progression is worth knowing.
restart:
	@echo "Nothing to do. Part 1 configures no networking at all - the subject"
	@echo "requires that no IP address be set by default - so a node restart"
	@echo "loses nothing."
	@echo
	@echo "  make -C P2 restart   re-applies everything (all of it is kernel state)"
	@echo "  make -C P3 restart   re-applies layer 3 only (FRR persists the rest)"

# Optional. Only needed for an import on a machine with no network.
# Do not commit the result: a rebuilt image is a new 60 MB object and
# git keeps every version forever. See README.md.
save:
	docker save $(HOST_IMG) $(ROUTER_IMG) | gzip > images.tar.gz
	@du -h images.tar.gz

load:
	docker load -i images.tar.gz

# Docker refuses to delete an image while any container references it,
# running or merely stopped. GNS3 nodes are containers, and stopping a
# node is not enough - the container survives until the project is
# closed. So check first and say that, rather than letting Docker
# print two lines about "conflict" and image IDs nobody can read.
clean:
	@if docker ps -a --format '{{.Names}}' | grep -q '^GNS3\.'; then \
		echo "Cannot remove the images: GNS3 containers still reference them."; \
		echo; \
		docker ps -a --format '   {{.Names}}  [{{.Status}}]' | grep '^   GNS3\.'; \
		echo; \
		echo "Close the project in GNS3 (File > Close project). Stopping the"; \
		echo "nodes is not enough - a stopped container still holds its image."; \
		exit 1; \
	fi
	-docker rmi $(HOST_IMG) $(ROUTER_IMG)

re: clean build
