# Sourced by a core's build.sh: libretro_make <file> builds a core with its
# libretro Makefile (libretro's usual one: platform=unix / win, TARGET
# <file>_libretro.<ext> in the source folder) and copies it to $OUT.
# libretro_make <file> <makefile>: the same with another Makefile's name
# (Makefile.libretro, ...).
#
# Our toolchain comes in through CC / CXX (Android's target flags live there,
# toolchain.sh), LDFLAGS from the environment (these Makefiles append to it).
# The Makefiles look at `uname` for the architecture; when cross compiling
# for Android that's the build machine's, so IS_X86 comes from the ABI.

libretro_make() {
    file=$1
    makefile=${2:-Makefile}
    case "$PLATFORM" in
        windows) make_platform=win ;;
        *)       make_platform=unix ;;
    esac
    set -- platform="$make_platform" CC="${CC:-cc}" CXX="${CXX:-c++}"
    if [ "$PLATFORM" = android ]; then
        is_x86=0
        if [ "$ANDROID_ABI" = x86_64 ]; then
            is_x86=1
        fi
        set -- "$@" IS_X86="$is_x86" AR="$AR"
    fi
    make -f "$makefile" "$@" -j"$JOBS"
    cp "${file}_libretro.$LIB_EXT" "$OUT"
}

# libretro_make_web <file> [<makefile> [<make arguments>...]]: the web build of a core with
# libretro's usual Makefile: its emscripten platform, as a static archive
# (<file>_libretro_emscripten.bc, an archive all the same) piccolo links
# into its wasm. STATIC_LINKING=0 on make's command line: with 1 these
# Makefiles leave libretro-common's file streams and VFS out, for
# RetroArch's own copy, and piccolo has none (as Snes9x's recipe). The
# "link" is then an archive all the same: LD is the archiver, with no
# link flags. Any further arguments go to make as they are (a core's own
# switches, NEED_THREADING=1 say).
libretro_make_web() {
    file=$1
    makefile=${2:-Makefile}
    shift
    [ $# -gt 0 ] && shift
    make -f "$makefile" platform=emscripten STATIC_LINKING=0 fpic= \
        CC="$CC" CXX="$CXX" AR="$AR" LD="$AR rcs" LINKOUT= LDFLAGS= LIBS= -j"$JOBS" "$@"
    cp "${file}_libretro_emscripten.bc" "$OUT"
}

# web_add_retro_sleep: puts scripts/web/retro_sleep.c (a weak retro_sleep)
# into "$OUT", the web archive. libretro-common's retro_timers.h only
# declares it on Emscripten, for the frontend to define, and piccolo
# doesn't; the cores that call it need this.
web_add_retro_sleep() {
    $CC $CFLAGS -O2 -c "$REPO_ROOT/scripts/web/retro_sleep.c" -o retro_sleep_web.o
    $AR q "$OUT" retro_sleep_web.o
}
