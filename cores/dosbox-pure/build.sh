#!/bin/sh
# Builds DOSBox Pure with its own Makefile (not libretro's usual one).
#
# The Makefile sets LDFLAGS itself (`:=`: the environment's are dropped), so
# the toolchain's link flags (toolchain.sh: Windows' static libgcc /
# libstdc++ / winpthread, Android's lld, 16 KB pages and -lpthread stub)
# go in through LDLIBS, which only the link uses (the Makefile's own is
# -lpthread, kept).
# On arm64 Linux and every Android ABI the dynarec aligns its code cache to
# PAGESIZE, which the Makefile would take from the build machine's getconf:
# 16 KB fits 4 KB and 16 KB kernels alike (Android's new devices, and
# emulators, are 16 KB).
# Android's target flags live in CXX (toolchain.sh). STRIPCMD=true: the
# Makefile's strip is the build machine's (x86_64 can't strip arm64);
# build-core.sh strips with the target's afterwards.
set -eu

# The web: a static archive piccolo links into its wasm (the Makefile has
# no emscripten platform; its static linking with our name for the
# archive). No dynarec: there's no code generator for wasm.
if [ "$PLATFORM" = web ]; then
    make STATIC_LINKING=1 OUTNAME=dosbox_pure_libretro_emscripten.a CXX="$CXX" AR="$AR" \
        MAKE_CPUFLAGS="-DDISABLE_DYNAREC=1" STRIPCMD=true -j"$JOBS"
    cp dosbox_pure_libretro_emscripten.a "$OUT"
    exit 0
fi

cpuflags=""
case "$PLATFORM" in
    windows)
        set -- platform=windows
        ;;
    android)
        set --
        cpuflags="-DPAGESIZE=16384"
        ;;
    *)
        set --
        if [ "$(uname -m)" = aarch64 ]; then
            cpuflags="-DPAGESIZE=16384"
        fi
        ;;
esac
make "$@" CXX="${CXX:-c++}" MAKE_CPUFLAGS="$cpuflags" LDLIBS="${LDFLAGS:-} -lpthread" STRIPCMD=true -j"$JOBS"

cp "dosbox_pure_libretro.$LIB_EXT" "$OUT"
