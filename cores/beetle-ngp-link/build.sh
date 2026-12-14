#!/bin/sh
# Builds Beetle NeoPop Link like Beetle NeoPop, with its libretro Makefile;
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes; it copies the library to its mednafen_ngp_link name).
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
libretro_make mednafen_ngp
