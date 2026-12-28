#!/bin/sh
# Builds LotusGBA with its own Makefile (src/gba_libretro), as libretro's buildbot
# does (its .gitlab-ci.yml: build_dir=. ). The top-level Makefile only
# knows its author's hosts, so it is skipped. Every platform gets the Makefile's
# default target, lotusgba_libretro.so, renamed to our file name ($OUT). The
# version is a netplay compatibility key: both consoles must report the same
# one, so it comes from the pinned tag rather than from git.
set -eu
make -C src/gba_libretro build_dir=. CXX="${CXX:-c++}" LOTUS_CORE_VERSION=0.3.0 \
    lotusgba_libretro.so -j"$JOBS"
cp src/gba_libretro/lotusgba_libretro.so "$OUT"
