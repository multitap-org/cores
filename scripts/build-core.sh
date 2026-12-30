#!/bin/sh
# Builds one core for one platform:
#   scripts/build-core.sh <core> <platform>
#   platform: linux (this machine's arch), windows (from MSYS2 UCRT64),
#             android-arm64-v8a, android-armeabi-v7a, android-x86_64
#             ("android" alone: arm64-v8a), web (Emscripten: a static archive
#             for piccolo's browser build)
# Output: dist/<dir>/<file>_libretro.<ext> (+ .sha256), <dir> being the
# platform, or android-<abi> for Android; the core's license as
# dist/<dir>/<file>-LICENSE (core.cfg license_file, default LICENSE),
# and the exact source as dist/source/<file>-<commit>.tar.gz (the source offer
# for GPL cores).
#
# The core's source is fetched at the commit in cores/<core>/core.cfg, our
# patches applied (cores/<core>/*.patch), and built by cores/<core>/build.sh, which gets in its environment:
#   PLATFORM (linux, windows, android, web), ANDROID_ABI and ANDROID_TARGET
#   (android only: the ABI, and clang's target with the API level), LIB_EXT,
#   OUT (file to write), TOOLS_DIR, HOST_CC, JOBS, REPO_ROOT, and
#   CC/CXX/AR/CFLAGS/CXXFLAGS/LDFLAGS for the target (see toolchain.sh).
set -eu
. "$(dirname "$0")/common.sh"

[ $# -eq 2 ] || die "usage: build-core.sh <core> <platform>"
core=$1
platform_parse "$2"
cfg="$repo_root/cores/$core/core.cfg"
[ -f "$cfg" ] || die "no $cfg"

file=$(cfg_get "$cfg" file)
repo=$(cfg_get "$cfg" repo)
commit=$(cfg_get "$cfg" commit)
tools=$(cfg_get "$cfg" tools)

"$repo_root/scripts/tools.sh" $tools

# Source at the pinned commit (a fresh copy every time: no leftovers from an
# earlier build or another platform).
src="$repo_root/build/src/$core-$DIST_NAME"
rm -rf "$src"
mkdir -p "$src"
git -C "$src" init -q
# core.cfg mirror=: the same repository on another server, for when the first
# one doesn't answer. The commit is the same, so what gets built is too.
mirror=$(cfg_get "$cfg" mirror)
fetched=""
for wait in 0 20 60; do
    sleep "$wait"
    for from in "$repo" $mirror; do
        if [ -z "$fetched" ] && git -C "$src" fetch -q --depth 1 "$from" "$commit"; then
            fetched=$from
        fi
    done
    [ -z "$fetched" ] || break
done
[ -n "$fetched" ] || die "can't fetch $repo $commit"
git -C "$src" checkout -q FETCH_HEAD

# The libraries a core's own build would download (cores/<core>/deps.cfg:
# "<folder> <repository> <commit>" per line), fetched at their pinned commits
# into multitap-deps/<folder> and committed, so the source archive below holds
# everything that gets built and build.sh never goes to the network. Before
# the patches, which may change them too.
deps_cfg="$repo_root/cores/$core/deps.cfg"
if [ -f "$deps_cfg" ]; then
    grep -v '^#' "$deps_cfg" | while read -r dep_dir dep_repo dep_commit; do
        [ -n "$dep_dir" ] || continue
        dep="$src/multitap-deps/$dep_dir"
        mkdir -p "$dep"
        git -C "$dep" init -q
        git -C "$dep" fetch -q --depth 1 "$dep_repo" "$dep_commit" || die "can't fetch $dep_repo $dep_commit"
        git -C "$dep" checkout -q FETCH_HEAD
        rm -rf "$dep/.git"
    done
    git -C "$src" add -f multitap-deps
    git -C "$src" -c user.name=multitap -c user.email=cores@multitap.invalid \
        commit -q -m "Multitap: the libraries of deps.cfg"
fi

# Our patches (cores/<core>/*.patch, in name order), committed so the source
# archive below is exactly what gets built.
patches=$(ls "$repo_root/cores/$core/"*.patch 2>/dev/null || true)
if [ -n "$patches" ]; then
    for patch in $patches; do
        git -C "$src" apply --index "$patch" || die "$patch doesn't apply"
    done
    git -C "$src" -c user.name=multitap -c user.email=cores@multitap.invalid \
        commit -q -m "Multitap patches: $(cd "$repo_root/cores/$core" && ls *.patch | tr '\n' ' ')"
fi

mkdir -p "$repo_root/dist/source"
git -C "$src" archive --format=tar.gz --prefix="$file-$commit/" \
    -o "$repo_root/dist/source/$file-$commit.tar.gz" HEAD

. "$repo_root/scripts/toolchain.sh"
export PLATFORM ANDROID_ABI
toolchain_setup "$PLATFORM"

out_dir="$repo_root/dist/$DIST_NAME"
mkdir -p "$out_dir"
export REPO_ROOT="$repo_root"
export LIB_EXT=$(lib_ext "$PLATFORM")
export OUT="$out_dir/${file}_libretro.$LIB_EXT"
export TOOLS_DIR="$repo_root/build/host-tools"
export JOBS=$(jobs_count)

(cd "$src" && sh "$repo_root/cores/$core/build.sh")

[ -f "$OUT" ] || die "$core didn't produce $OUT"
# The license text, for what ships the core (piccolo's web zip carries it).
license_file=$(cfg_get "$cfg" license_file)
if [ -f "$src/${license_file:-LICENSE}" ]; then
    cp "$src/${license_file:-LICENSE}" "$out_dir/$file-LICENSE"
fi
toolchain_strip "$OUT"
(cd "$out_dir" && sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256")
echo "built $OUT"
