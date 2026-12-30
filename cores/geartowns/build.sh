#!/bin/sh
# Builds Geartowns with its libretro Makefile (platforms/libretro);
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes). The license stays at the source's root.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
# Android: the bundled FluidSynth logs with __android_log_print (liblog).
if [ "$PLATFORM" = web ]; then
    cd platforms/libretro
    make platform=emscripten CC="$CC" CXX="$CXX" AR="$AR" -j"$JOBS"
    cp geartowns_libretro_emscripten.bc "$OUT"
    exit 0
fi
if [ "$PLATFORM" = android ]; then
    export LDFLAGS="${LDFLAGS:-} -llog"
fi
cd platforms/libretro
libretro_make geartowns
