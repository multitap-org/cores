#!/bin/sh
# Builds Beetle PSX with its libretro Makefile; scripts/libretro-make.sh has the
# common part (platform, compilers, cross-compiling fixes).
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
if [ "$PLATFORM" = web ]; then
    # Its emscripten platform sets NEED_THREADING=0, yet mc_async.c (always
    # built) uses libretro-common's threads: with 1 they're built and on.
    # HAVE_OPENGL=0: its GL renderer calls glUnmapBuffer, which WebGL lacks;
    # the software renderer stays.
    libretro_make_web mednafen_psx Makefile NEED_THREADING=1 HAVE_OPENGL=0
    exit 0
fi
libretro_make mednafen_psx
