# =============================================================
# BADASS - Bgp At Doors of Autonomous Systems is Simple
# =============================================================
# Convenience entry points. Each part has its own Makefile with the
# full set of targets; run `make -C P1 help` or `make -C P2 help`.
# -------------------------------------------------------------

.DEFAULT_GOAL := help
.PHONY: all help build verify up group down check capture

# At the root `all` means "build the images", because that is the one thing
# every part depends on. It does not touch a running lab.
all: build

help:
	@echo "BADASS - Bgp At Doors of Autonomous Systems is Simple"
	@echo
	@echo "  make           same as 'make all' = 'make build'"
	@echo "  make build     build the Docker images  (P1 - also used by P2 and P3)"
	@echo "  make verify    check the image tags against the P1 project file"
	@echo
	@echo "  make up        apply the P2 configuration, static mode"
	@echo "  make group     apply the P2 configuration, multicast mode"
	@echo "  make down      tear the P2 configuration back down"
	@echo "  make check     run the P2 verification sequence"
	@echo "  make capture   produce the mandatory P2 packet capture"
	@echo
	@echo "  make -C P1 help     every P1 target"
	@echo "  make -C P2 help     every P2 target"

build verify:
	@$(MAKE) --no-print-directory -C P1 $@

up group down check capture:
	@$(MAKE) --no-print-directory -C P2 $@
