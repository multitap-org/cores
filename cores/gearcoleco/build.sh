#!/bin/sh
# Builds Gearcoleco with its libretro Makefile (platforms/libretro);
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes). The license stays at the source's root.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
cd platforms/libretro
if [ "$PLATFORM" = web ]; then
    make platform=emscripten CC="$CC" CXX="$CXX" AR="$AR" -j"$JOBS"
    cp gearcoleco_libretro_emscripten.bc "$OUT"
    exit 0
fi
libretro_make gearcoleco
