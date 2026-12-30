#!/bin/sh
# Builds Beetle Saturn with its libretro Makefile; scripts/libretro-make.sh has the
# common part (platform, compilers, cross-compiling fixes).
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
if [ "$PLATFORM" = web ]; then
    # M68K_SPLIT_SWITCH=0: its emscripten platform splits the 68000's
    # instruction switch into two more files, which define the same bus
    # functions as m68k.c, and the link finds them twice. Unsplit, it is
    # the same code every other platform builds.
    libretro_make_web mednafen_saturn Makefile M68K_SPLIT_SWITCH=0
    web_add_retro_sleep
    exit 0
fi
libretro_make mednafen_saturn
