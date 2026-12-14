# BADASS - Bgp At Doors of Autonomous Systems is Simple
# Convenience entry points only. Each part has its own Makefile holding the
# real targets and the explanations:
#
#     make -C P1 help     make -C P2 help     make -C P3 help
#
# P2 and P3 both define up / down / check / capture, so those names are not
# repeated here - a bare `make check` would be ambiguous about which part it
# meant. Use `make p2` and `make p3`, or go into the part's own Makefile.

.DEFAULT_GOAL := help
.PHONY: all help build verify files p1 p2 p3

# At the root `all` means "build the images", because that is the one thing
# every part depends on. It does not touch a running lab.
all: build

help:
	@echo "BADASS - Bgp At Doors of Autonomous Systems is Simple"
	@echo
	@echo "  make           same as 'make all' = 'make build'"
	@echo "  make build     build the Docker images  (P1 - P2 and P3 reuse them)"
	@echo "  make verify    check those tags against the P1 project file"
	@echo "  make files     every deliverable, all three parts - nothing has to run"
	@echo
	@echo "  make p1        P1: build the images and verify the tags"
	@echo "                 (make -C P1 check also inspects what is inside them)"
	@echo "  make p2        P2: bring the VXLAN overlay up, then verify it"
	@echo "  make p3        P3: apply all five EVPN layers, then verify them"
	@echo
	@echo "  make -C P1 help     every P1 target"
	@echo "  make -C P2 help     every P2 target  (up, group, down, restart, check)"
	@echo "  make -C P3 help     every P3 target  (the five layers and their gates)"

build verify:
	@$(MAKE) --no-print-directory -C P1 $@

# Every graded deliverable, all three parts, without Docker or GNS3 running.
# The last thing to run before handing in.
files:
	@for d in P1 P2 P3; do \
		echo "===== $$d"; \
		$(MAKE) --no-print-directory -C $$d files || true; \
		echo; \
	done

p1:
	@$(MAKE) --no-print-directory -C P1 all
p2:
	@$(MAKE) --no-print-directory -C P2 all
p3:
	@$(MAKE) --no-print-directory -C P3 all
