#!/bin/sh
# Builds Gearsystem with its libretro Makefile (platforms/libretro);
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes). The license stays at the source's root.
set -eu

# The web: the Makefile's emscripten platform, a static archive (named .bc
# by the Makefile; an archive all the same) that piccolo links into its wasm.
if [ "$PLATFORM" = web ]; then
    make -C platforms/libretro platform=emscripten CC="$CC" CXX="$CXX" AR="$AR" -j"$JOBS"
    cp platforms/libretro/gearsystem_libretro_emscripten.bc "$OUT"
    exit 0
fi

. "$REPO_ROOT/scripts/libretro-make.sh"
cd platforms/libretro
libretro_make gearsystem
