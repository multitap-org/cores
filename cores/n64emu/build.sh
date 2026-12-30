#!/bin/sh
# Builds n64emu with its own Makefile (platform unix or win; no Android
# platform of its own: unix with the NDK's clang from toolchain.sh). The
# architecture is given: the Makefile would take it from the compiler's
# -dumpmachine, which it doesn't know for the NDK's ARMv7 triple, and Windows
# requires it.
set -eu
case "$PLATFORM" in
    windows) set -- platform=win ARCH=x86_64 ;;
    android)
        case "$ANDROID_ABI" in
            arm64-v8a)   arch=aarch64 ;;
            armeabi-v7a) arch=arm ;;
            x86_64)      arch=x86_64 ;;
        esac
        set -- platform=unix ARCH="$arch" AR="$AR"
        ;;
    *)       set -- platform=unix ;;
esac
make "$@" CC="${CC:-cc}" CXX="${CXX:-c++}" -j"$JOBS"
cp "n64emu_libretro.$LIB_EXT" "$OUT"
