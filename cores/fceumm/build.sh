#!/bin/sh
# Builds FCEUmm with its libretro Makefile (Makefile.libretro);
# scripts/libretro-make.sh has the common part.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
if [ "$PLATFORM" = web ]; then
    libretro_make_web fceumm Makefile.libretro
    exit 0
fi
libretro_make fceumm Makefile.libretro
