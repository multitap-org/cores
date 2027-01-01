#!/bin/sh
# Builds mGBA's libretro core with its CMake build. Run by scripts/build-core.sh
# inside the source folder, with the toolchain in the environment (for Android
# also CMAKE_TOOLCHAIN_FILE, see scripts/toolchain.sh).
set -eu

# Only the libretro core, and none of the optional libraries (zip, PNG,
# SQLite, Lua, FFmpeg ...): the core needs only libc and libm, the same on
# every platform. Master renamed USE_DEBUGGERS / USE_GDB_STUB to ENABLE_*
# and added USE_FREETYPE (fonts for scripting) and BUILD_HEADLESS.
# With a toolchain file (Android) the flags are in it; CMake would also add the
# environment's a second time.
if [ -n "${CMAKE_TOOLCHAIN_FILE:-}" ]; then
    unset CFLAGS CXXFLAGS LDFLAGS
fi
# The web: the same configure through emcmake, with mgba_libretro as a
# static archive, as mGBA's own build.sh does (see there).
cmake=cmake
if [ "$PLATFORM" = web ]; then
    cmake="emcmake cmake"
    export CFLAGS="$CFLAGS -D_GNU_SOURCE"
    mkdir -p build-libretro
    echo 'set_property(GLOBAL PROPERTY TARGET_SUPPORTS_SHARED_LIBS FALSE)' > build-libretro/no-shared.cmake
    cmake="$cmake -DCMAKE_PROJECT_INCLUDE=$PWD/build-libretro/no-shared.cmake"
fi
# Android: the NDK's version, or its strtof_l calls itself (see mGBA's build.sh).
if [ "$PLATFORM" = android ]; then
    cmake="$cmake -DANDROID_NDK_MAJOR=30"
fi
$cmake -S . -B build-libretro -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_LIBRETRO=ON -DBUILD_QT=OFF -DBUILD_SDL=OFF -DBUILD_SHARED=OFF -DBUILD_STATIC=OFF \
    -DSKIP_LIBRARY=ON -DBUILD_GL=OFF -DBUILD_GLES2=OFF -DBUILD_GLES3=OFF -DUSE_EPOXY=OFF \
    -DENABLE_DEBUGGERS=OFF -DENABLE_GDB_STUB=OFF -DUSE_EDITLINE=OFF -DUSE_FFMPEG=OFF -DUSE_ZLIB=OFF \
    -DUSE_MINIZIP=OFF -DUSE_PNG=OFF -DUSE_LIBZIP=OFF -DUSE_SQLITE3=OFF -DUSE_ELF=OFF -DUSE_LUA=OFF \
    -DUSE_JSON_C=OFF -DUSE_FREETYPE=OFF -DUSE_LZMA=OFF -DUSE_DISCORD_RPC=OFF -DENABLE_SCRIPTING=OFF \
    -DBUILD_SUITE=OFF -DBUILD_CINEMA=OFF -DBUILD_EXAMPLE=OFF -DBUILD_UPDATER=OFF -DBUILD_HEADLESS=OFF
cmake --build build-libretro --target mgba_libretro -j "$JOBS"

if [ "$PLATFORM" = web ]; then
    cp build-libretro/mgba_libretro.a "$OUT"
else
    cp "build-libretro/mgba_libretro.$LIB_EXT" "$OUT"
fi
