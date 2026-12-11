#!/bin/sh
# Checks a built core:
#   scripts/smoke.sh <core> <platform>
# linux / windows: loads it with host-libretro's libretro_core_info (the same
# host piccolo uses) and runs 300 frames of our own test content for its
# system (smoke/<smoke>.asm or .py); every frame must produce video. smoke=none:
# a core that runs without content (SET_SUPPORT_NO_GAME), 300 frames of it alone. smoke=load:
# no content of ours (a BIOS is needed, ...), the core is only loaded and inited.
# android-<abi> ("android" alone: arm64-v8a): can't run here; checks it's an
# ELF for that ABI with 16 KB aligned segments.
set -eu
. "$(dirname "$0")/common.sh"

[ $# -eq 2 ] || die "usage: smoke.sh <core> <platform>"
core=$1
platform_parse "$2"
platform=$PLATFORM
cfg="$repo_root/cores/$core/core.cfg"
file=$(cfg_get "$cfg" file)
smoke=$(cfg_get "$cfg" smoke)
lib="$repo_root/dist/$DIST_NAME/${file}_libretro.$(lib_ext "$platform")"
[ -f "$lib" ] || die "no $lib (build it first)"

if [ "$platform" = android ]; then
    readelf=$(command -v llvm-readelf || command -v readelf) || die "no readelf"
    # readelf's name for the ABI's machine (llvm-readelf and binutils' agree).
    case "$ANDROID_ABI" in
        arm64-v8a)   machine='AArch64' ;;
        armeabi-v7a) machine='ARM$' ;;
        x86_64)      machine='X86-64' ;;
    esac
    "$readelf" -h "$lib" | grep 'Machine:' | grep -q "$machine" || die "$lib isn't $ANDROID_ABI"
    # Every LOAD segment aligned to 16 KB (0x4000) or more (Align is the last column).
    for align in $("$readelf" -lW "$lib" | awk '$1 == "LOAD" { print $NF }'); do
        [ "$(printf '%d' "$align")" -ge 16384 ] || die "$lib has a LOAD segment aligned to $align (< 16 KB)"
    done
    echo "ok: $lib is $ANDROID_ABI with 16 KB aligned segments"
    exit 0
fi

# libretro_core_info, built from deps/ (cached in build/tools).
tools_build="$repo_root/build/tools"
if [ ! -f "$tools_build/build.ninja" ]; then
    cmake -S "$repo_root" -B "$tools_build" -G Ninja -DCMAKE_BUILD_TYPE=Release >/dev/null
fi
cmake --build "$tools_build" --target libretro_core_info >/dev/null
core_info="$tools_build/deps/host-libretro/libretro_core_info"

# Test content.
content=""
case "$smoke" in
    gb)
        "$repo_root/scripts/tools.sh" rgbds
        rgbds="$repo_root/build/host-tools/rgbds"
        work="$repo_root/build/smoke"
        mkdir -p "$work"
        "$rgbds/rgbasm" -o "$work/gb.o" "$repo_root/smoke/gb.asm"
        "$rgbds/rgblink" -o "$work/gb.gb" "$work/gb.o"
        "$rgbds/rgbfix" -v -p 0xFF -t SMOKE "$work/gb.gb"
        content="$work/gb.gb"
        ;;
    snes)
        work="$repo_root/build/smoke"
        mkdir -p "$work"
        python3 "$repo_root/smoke/snes.py" "$work/snes.sfc"
        content="$work/snes.sfc"
        ;;
    pce)
        work="$repo_root/build/smoke"
        mkdir -p "$work"
        python3 "$repo_root/smoke/pce.py" "$work/pce.pce"
        content="$work/pce.pce"
        ;;
    md)
        work="$repo_root/build/smoke"
        mkdir -p "$work"
        python3 "$repo_root/smoke/md.py" "$work/md.md"
        content="$work/md.md"
        ;;
    nds)
        work="$repo_root/build/smoke"
        mkdir -p "$work"
        python3 "$repo_root/smoke/nds.py" "$work/nds.nds"
        content="$work/nds.nds"
        ;;
    dos)
        work="$repo_root/build/smoke"
        mkdir -p "$work"
        python3 "$repo_root/smoke/dos.py" "$work/dos.com"
        content="$work/dos.com"
        ;;
    none) ;;
    load) ;;
    *) die "unknown smoke content: $smoke" ;;
esac

run_dir="$repo_root/build/smoke/run-$core"
rm -rf "$run_dir"
mkdir -p "$run_dir/system" "$run_dir/save"
log="$run_dir/log.txt"
frames=300
# No test content of ours (systems that need a BIOS, or none written yet):
# load the core and retro_init it, no frames.
if [ "$smoke" = load ]; then
    frames=0
fi
status=0
"$core_info" --frames "$frames" --system "$run_dir/system" --save "$run_dir/save" \
    "$lib" $content > "$log" 2>&1 || status=$?
if [ "$frames" -eq 0 ]; then
    # Loaded and inited: either it wants content and got none, or it starts
    # without content (SET_SUPPORT_NO_GAME) but needs a BIOS for that
    # (Gearcoleco, Geartowns) and its retro_load_game fails.
    if [ "$status" -eq 0 ]; then
        grep -q 'No content given' "$log" || { cat "$log"; die "$lib: unexpected load result"; }
    else
        { grep -q 'Starting core without content' "$log" && grep -q 'retro_load_game failed' "$log"; } ||
            { cat "$log"; die "libretro_core_info failed for $lib"; }
    fi
    echo "ok: $lib (loaded, no test content)"
    exit 0
fi
if [ "$status" -ne 0 ]; then
    cat "$log"
    die "libretro_core_info failed for $lib"
fi
summary=$(grep 'Ran [0-9]* frames' "$log" || true)
echo "$summary"
case "$summary" in
    "Ran $frames frames: $frames video frames"*|*"Ran $frames frames: $frames video frames"*) ;;
    *) cat "$log"; die "$lib didn't produce a video frame for every frame" ;;
esac
grep -q ' 0 video errors' "$log" || { cat "$log"; die "video errors"; }
echo "ok: $lib"
