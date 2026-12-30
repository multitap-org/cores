#!/bin/sh
# Builds Gambatte Link like Gambatte, with its libretro Makefile;
# scripts/libretro-make.sh has the common part (platform, compilers,
# cross-compiling fixes). The link drivers are under HAVE_NETWORK, which the
# Makefile sets for unix (Linux, Android) and win.
set -eu
. "$REPO_ROOT/scripts/libretro-make.sh"
if [ "$PLATFORM" = web ]; then
    # Its emscripten platform leaves the link drivers out: asked for here.
    libretro_make_web gambatte Makefile HAVE_NETWORK=1
    exit 0
fi
libretro_make gambatte
