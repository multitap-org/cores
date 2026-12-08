#!/bin/sh
# Builds Gearsystem with its libretro Makefile (platforms/libretro);
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes). The license stays at the source's root.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
cd platforms/libretro
libretro_make gearsystem
