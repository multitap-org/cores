#!/bin/sh
# Builds Gambatte with its libretro Makefile; scripts/libretro-make.sh has the
# common part (platform, compilers, cross-compiling fixes).
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
if [ "$PLATFORM" = web ]; then
    libretro_make_web gambatte
    exit 0
fi
libretro_make gambatte
