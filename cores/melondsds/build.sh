#!/bin/sh
# Builds melonDS DS with its CMake build. The libraries it would fetch are
# already in multitap-deps/ (deps.cfg, put there by scripts/build-core.sh):
# FETCHCONTENT_SOURCE_DIR_<NAME> points CMake at each one, and
# FETCHCONTENT_FULLY_DISCONNECTED keeps it off the network.
#
# Renderers: Linux and Windows get the software renderer plus OpenGL and the
# compute renderer (GL 4.3). Android: software only (melonDS DS turns OpenGL
# off there; melonDS has no OpenGL ES renderer). JIT on (arm64 and x86_64).
set -eu

if [ -n "${CMAKE_TOOLCHAIN_FILE:-}" ]; then
    unset CFLAGS CXXFLAGS LDFLAGS
fi
deps="$PWD/multitap-deps"
sources=""
for name in melonDS libretro-common embed-binaries glm libslirp pntr fmt yamc span-lite date zlib; do
    upper=$(echo "$name" | tr '[:lower:]' '[:upper:]')
    sources="$sources -DFETCHCONTENT_SOURCE_DIR_$upper=$deps/$name"
done
# FetchDependencies.cmake looks for melonDS's and embed-binaries' CMake
# modules under FETCHCONTENT_BASE_DIR; they are in multitap-deps/ instead.
# shellcheck disable=SC2086
cmake -S . -B build-libretro -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DFETCHCONTENT_FULLY_DISCONNECTED=ON $sources \
    "-DCMAKE_MODULE_PATH=$deps/melonDS/cmake;$deps/embed-binaries/cmake" \
    -DBUILD_TESTING=OFF -DTRACY_ENABLE=OFF
cmake --build build-libretro --target melondsds_libretro -j "$JOBS"

# melonDS DS names its Android library melondsds_libretro_android.so.
built=$(ls build-libretro/src/libretro/melondsds_libretro*."$LIB_EXT" | head -n 1)
cp "$built" "$OUT"
