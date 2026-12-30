#!/bin/sh
# Builds Nestopia with its libretro Makefile (libretro/);
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes). The license stays at the source's root.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
cd libretro
if [ "$PLATFORM" = web ]; then
    libretro_make_web nestopia
    exit 0
fi
libretro_make nestopia
