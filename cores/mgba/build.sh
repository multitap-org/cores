#!/bin/sh
# Builds mGBA's libretro core with its CMake build. Run by scripts/build-core.sh
# inside the source folder, with the toolchain in the environment (for Android
# also CMAKE_TOOLCHAIN_FILE, see scripts/toolchain.sh).
set -eu

# Only the libretro core, and none of the optional libraries (zip, PNG,
# SQLite, Lua, FFmpeg ...): the core needs only libc and libm, the same on
# every platform. CMAKE_POLICY_VERSION_MINIMUM: mGBA asks for an old CMake minimum,
# which CMake 4 refuses without it.
# With a toolchain file (Android) the flags are in it; CMake would also add the
# environment's a second time.
if [ -n "${CMAKE_TOOLCHAIN_FILE:-}" ]; then
    unset CFLAGS CXXFLAGS LDFLAGS
fi
# The web: the same configure through emcmake (Emscripten's toolchain), with
# mgba_libretro as a static archive, the kind piccolo links into its wasm;
# -pthread from toolchain.sh, as the other web cores.
cmake=cmake
if [ "$PLATFORM" = web ]; then
    cmake="emcmake cmake"
    # mGBA builds as C99, and Emscripten's libc then hides strdup and
    # strlcpy, which mGBA's CMake found: _GNU_SOURCE declares them.
    export CFLAGS="$CFLAGS -D_GNU_SOURCE"
    # Emscripten does make shared libraries (wasm side modules); piccolo
    # links static archives, so CMake is told there are none and
    # mgba_libretro's SHARED becomes STATIC.
    mkdir -p build-libretro
    echo 'set_property(GLOBAL PROPERTY TARGET_SUPPORTS_SHARED_LIBS FALSE)' > build-libretro/no-shared.cmake
    cmake="$cmake -DCMAKE_PROJECT_INCLUDE=$PWD/build-libretro/no-shared.cmake"
fi
# Android: mGBA leaves out its own strtof_l when it knows the NDK's version,
# which our toolchain file doesn't say. In Android's headers strtof_l is another
# name for strtof, so mGBA's (which calls strtof) called itself until the stack
# ran out, on every game.
if [ "$PLATFORM" = android ]; then
    cmake="$cmake -DANDROID_NDK_MAJOR=30"
fi
$cmake -S . -B build-libretro -G Ninja \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_LIBRETRO=ON -DBUILD_QT=OFF -DBUILD_SDL=OFF -DBUILD_SHARED=OFF -DBUILD_STATIC=OFF \
    -DSKIP_LIBRARY=ON -DBUILD_GL=OFF -DBUILD_GLES2=OFF -DBUILD_GLES3=OFF -DUSE_EPOXY=OFF \
    -DUSE_DEBUGGERS=OFF -DUSE_GDB_STUB=OFF -DUSE_EDITLINE=OFF -DUSE_FFMPEG=OFF -DUSE_ZLIB=OFF \
    -DUSE_MINIZIP=OFF -DUSE_PNG=OFF -DUSE_LIBZIP=OFF -DUSE_SQLITE3=OFF -DUSE_ELF=OFF -DUSE_LUA=OFF \
    -DUSE_JSON_C=OFF -DUSE_LZMA=OFF -DUSE_DISCORD_RPC=OFF -DENABLE_SCRIPTING=OFF \
    -DBUILD_SUITE=OFF -DBUILD_CINEMA=OFF -DBUILD_EXAMPLE=OFF -DBUILD_UPDATER=OFF
cmake --build build-libretro --target mgba_libretro -j "$JOBS"

if [ "$PLATFORM" = web ]; then
    cp build-libretro/mgba_libretro.a "$OUT"
else
    cp "build-libretro/mgba_libretro.$LIB_EXT" "$OUT"
fi
