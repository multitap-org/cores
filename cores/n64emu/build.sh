#!/bin/sh
# Builds n64emu with its own Makefile (platform unix or win; no Android
# platform of its own: unix with the NDK's clang from toolchain.sh). The
# architecture is given: Windows requires it, and for Android it is the ABI's
# (core.cfg builds arm64-v8a and x86_64 only).
set -eu
case "$PLATFORM" in
    windows) set -- platform=win ARCH=x86_64 ;;
    android)
        case "$ANDROID_ABI" in
            arm64-v8a)   arch=aarch64 ;;
            x86_64)      arch=x86_64 ;;
        esac
        set -- platform=unix ARCH="$arch" AR="$AR"
        ;;
    *)       set -- platform=unix ;;
esac
make "$@" CC="${CC:-cc}" CXX="${CXX:-c++}" -j"$JOBS"
cp "n64emu_libretro.$LIB_EXT" "$OUT"
