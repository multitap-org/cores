#!/bin/sh
# Builds LotusGBA with its own Makefile (src/gba_libretro), as libretro's buildbot
# does (its .gitlab-ci.yml: build_dir=. ). The top-level Makefile only
# knows its author's hosts, so it is skipped. Every platform gets the Makefile's
# default target, lotusgba_libretro.so, renamed to our file name ($OUT). The
# version is a netplay compatibility key: both consoles must report the same
# one, so it comes from the pinned tag rather than from git. The Makefile
# links with core_flags and never reads LDFLAGS, so ours go there (Windows:
# libgcc and libstdc++ static; Android: 16 KB pages, lld, compiler-rt).
set -eu

# The web: the same Makefile and rule, but the core is linked into one
# relocatable object (-r) instead of a shared library, and put in a static
# archive that piccolo links into its wasm. The Makefile has no emscripten
# platform and never reads CXXFLAGS, so -pthread (piccolo's wasm is threaded)
# goes with the compiler. Its -flto is kept: -r does the link-time
# optimization across the core's files, as the native build gets it.
if [ "$PLATFORM" = web ]; then
    make -C src/gba_libretro build_dir=. CXX="$CXX $CXXFLAGS" LOTUS_CORE_VERSION=0.3.0 \
        core_flags="-r" \
        lotusgba_libretro.so -j"$JOBS"
    # The rule's file name says .so; in the archive it is the object it is.
    cp src/gba_libretro/lotusgba_libretro.so lotusgba_libretro.o
    rm -f "$OUT"
    "$AR" rcs "$OUT" lotusgba_libretro.o
    exit 0
fi

make -C src/gba_libretro build_dir=. CXX="${CXX:-c++}" LOTUS_CORE_VERSION=0.3.0 \
    core_flags="-shared ${LDFLAGS:-}" \
    lotusgba_libretro.so -j"$JOBS"
cp src/gba_libretro/lotusgba_libretro.so "$OUT"
