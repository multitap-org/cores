#!/bin/sh
# Builds melonDS DS with its CMake build. The libraries it would fetch are
# already in multitap-deps/ (deps.cfg, put there by scripts/build-core.sh):
# FETCHCONTENT_SOURCE_DIR_<NAME> points CMake at each one, and
# FETCHCONTENT_FULLY_DISCONNECTED keeps it off the network.
#
# Renderers: Linux and Windows get the software renderer plus OpenGL and the
# compute renderer (GL 4.3). Android: software only (melonDS DS turns OpenGL
# off there; melonDS has no OpenGL ES renderer). JIT on where melonDS has
# one (arm64, x86_64); off on Android armeabi-v7a.
set -eu

if [ -n "${CMAKE_TOOLCHAIN_FILE:-}" ]; then
    unset CFLAGS CXXFLAGS LDFLAGS
fi
deps="$PWD/multitap-deps"
# MSYS2 turns a /d/... path into D:/... for CMake, but not inside a
# ;-separated list (CMAKE_MODULE_PATH below): give CMake its own form.
if command -v cygpath >/dev/null 2>&1; then
    deps=$(cygpath -m "$deps")
fi
jit=""
if [ "${ANDROID_ABI:-}" = armeabi-v7a ]; then
    jit="-DENABLE_JIT=OFF"
fi
sources=""
for name in melonDS libretro-common embed-binaries glm libslirp pntr fmt yamc span-lite date zlib; do
    upper=$(echo "$name" | tr '[:lower:]' '[:upper:]')
    sources="$sources -DFETCHCONTENT_SOURCE_DIR_$upper=$deps/$name"
done
# FetchDependencies.cmake looks for melonDS's and embed-binaries' CMake
# modules under FETCHCONTENT_BASE_DIR; they are in multitap-deps/ instead.
# shellcheck disable=SC2086
# The web: emcmake, software renderer only (no JIT, no OpenGL), every
# library static (CMake is told there are no shared ones), and then one
# archive with all of them in it, which is what piccolo links per core.
cmake=cmake
if [ "$PLATFORM" = web ]; then
    mkdir -p build-libretro
    echo 'set_property(GLOBAL PROPERTY TARGET_SUPPORTS_SHARED_LIBS FALSE)' > build-libretro/no-shared.cmake
    cmake="emcmake cmake -DCMAKE_PROJECT_INCLUDE=$PWD/build-libretro/no-shared.cmake"
    # HAVE_MMAP / HAVE_MMAN off: CMake finds mmap in Emscripten, but
    # libretro-common (memmap.h) brings its own there, and the two clash.
    jit="-DENABLE_JIT=OFF -DENABLE_OPENGL=OFF -DENABLE_COMPUTE_RENDERER=OFF -DHAVE_MMAP=OFF -DHAVE_MMAN=OFF"
fi
$cmake -S . -B build-libretro -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DFETCHCONTENT_FULLY_DISCONNECTED=ON $sources \
    "-DCMAKE_MODULE_PATH=$deps/melonDS/cmake;$deps/embed-binaries/cmake" \
    -DBUILD_TESTING=OFF -DTRACY_ENABLE=OFF $jit
cmake --build build-libretro --target melondsds_libretro -j "$JOBS"
if [ "$PLATFORM" = web ]; then
    # melondsds_libretro (its suffix stays .so) and the static libraries it
    # links, members and all, in one archive.
    archives=$(find build-libretro -name 'melondsds_libretro*' -type f; find build-libretro -name '*.a' -type f ! -name 'melondsds_libretro*')
    # retro_sleep: libretro-common leaves it to the frontend on Emscripten.
    $CC $CFLAGS -O2 -c "$REPO_ROOT/scripts/web/retro_sleep.c" -o build-libretro/retro_sleep.o
    rm -f "$OUT"
    $AR qcL "$OUT" $archives build-libretro/retro_sleep.o
    emranlib "$OUT"
    exit 0
fi

# melonDS DS names its Android library melondsds_libretro_android.so.
built=$(ls build-libretro/src/libretro/melondsds_libretro*."$LIB_EXT" | head -n 1)
cp "$built" "$OUT"
