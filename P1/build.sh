#!/bin/sh
# Thin wrapper so `sh build.sh` keeps working. The real recipe, and
# the image tags, live in P1/Makefile - one source of truth.
exec make -C "$(dirname "$0")" build
