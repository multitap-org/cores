#!/bin/sh
# Builds Genesis Plus GX with its libretro Makefile (Makefile.libretro);
# scripts/libretro-make.sh has the common part.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
if [ "$PLATFORM" = web ]; then
    libretro_make_web genesis_plus_gx Makefile.libretro
    exit 0
fi
libretro_make genesis_plus_gx Makefile.libretro
