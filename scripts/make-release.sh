#!/bin/sh
# Turns the CI's build artifacts into the files of one GitHub Release:
#   scripts/make-release.sh <artifacts folder> <output folder> [<previous release folder>]
# The artifacts folder holds one folder per build, named <core>-<target>
# (target: linux-x86_64, linux-aarch64, windows-x86_64, android-arm64-v8a,
# android-armeabi-v7a, android-x86_64), each with that build's dist/
# (<platform>/<library>, android-<abi>/<library> for Android, and
# source/<tarball>).
#
# Output: per build a zip with the library inside
# (<file>_libretro-<target>-<commit7>.zip; never reused, the commit is in the
# name), the source tarballs, and manifest.cfg: one [<target>/<core>] block per
# build with what the downloader needs (name, version, license, free, size,
# SHA-256 ...). The server's publisher turns the manifest into signed indexes.
#
# build= tells two builds of a core apart when they must behave the same
# (netplay checks that host and guest run the same build): a hash of every
# file in cores/<core>/ (core.cfg with its commit, our patches, deps.cfg,
# build.sh), so a new patch changes it while the upstream commit stays.
#
# The CI builds only the cores that changed (scripts/changed-cores.sh). The
# previous release folder (the latest release's files, manifest.cfg
# included) brings the rest: each of its blocks this run didn't build is
# kept as it is, with its zip and source, so every release lists every core.
# A block of a core no longer in cores/ is dropped; one whose commit isn't
# core.cfg's any more, or whose zip doesn't match its SHA-256, stops the
# release.
set -eu
. "$(dirname "$0")/common.sh"

[ $# -eq 2 ] || [ $# -eq 3 ] || die "usage: make-release.sh <artifacts folder> <output folder> [<previous release folder>]"
artifacts=$1
out=$2
previous=${3:-}
mkdir -p "$out"
manifest="$out/manifest.cfg"
echo "# multitap cores: one CI run's builds plus the unchanged ones before them (scripts/make-release.sh)" > "$manifest"
# The [<target>/<core>] blocks this run built, one per line.
built=""

sha256_of() {
    sha256sum "$1" | cut -d ' ' -f 1
}

size_of() {
    wc -c < "$1" | tr -d ' '
}

# build_id CORE: 16 hex digits, the same for the same cores/<core>/ files.
build_id() {
    (cd "$repo_root/cores/$1" && find . -type f | LC_ALL=C sort | while read -r f; do
        printf '%s %s\n' "$f" "$(sha256_of "$f")"
    done) | sha256sum | cut -c 1-16
}

for dir in "$artifacts"/*/; do
    name=$(basename "$dir")
    # The web's archives aren't offered by the downloader: piccolo's browser
    # build makes its own (scripts/build-core.sh <core> web).
    case "$name" in
        *-web) continue ;;
    esac
    target=""
    for t in linux-x86_64 linux-aarch64 windows-x86_64 android-arm64-v8a android-armeabi-v7a android-x86_64; do
        case "$name" in
            *-"$t") target=$t ;;
        esac
    done
    [ -n "$target" ] || die "artifact $name has no known target"
    core=${name%-"$target"}
    cfg="$repo_root/cores/$core/core.cfg"
    [ -f "$cfg" ] || die "artifact $name: no $cfg"
    case "$(cfg_get "$cfg" type)" in
        main|legacy|experimental) ;;
        *) die "$cfg: type must be main, legacy or experimental" ;;
    esac

    file=$(cfg_get "$cfg" file)
    commit=$(cfg_get "$cfg" commit)
    short=$(echo "$commit" | cut -c 1-7)
    platform=${target%%-*}
    library_name="${file}_libretro.$(lib_ext "$platform")"
    # build-core.sh's folder: the platform, or android-<abi>.
    case "$target" in
        android-*) library_dir=$target ;;
        *)         library_dir=$platform ;;
    esac
    library="$dir$library_dir/$library_name"
    source_name="$file-$commit.tar.gz"
    [ -f "$library" ] || die "artifact $name has no $library_dir/$library_name"
    [ -f "$dir/source/$source_name" ] || die "artifact $name has no source/$source_name"

    # Same bytes for the same library: fixed timestamp, no extra attributes.
    asset="${file}_libretro-$target-$short.zip"
    stage="$out/.stage-$name"
    rm -rf "$stage"
    mkdir -p "$stage"
    cp "$library" "$stage/$library_name"
    touch -d '1980-01-02 00:00:00 UTC' "$stage/$library_name"
    (cd "$stage" && zip -q -X -9 "$asset" "$library_name")
    mv "$stage/$asset" "$out/$asset"
    rm -rf "$stage"
    # Every build of a core brings the same source; the first copy is kept so
    # every block names the same file (tar.gz bytes can differ between runners).
    if [ ! -f "$out/$source_name" ]; then
        cp "$dir/source/$source_name" "$out/$source_name"
    fi

    {
        echo ""
        echo "[$target/$core]"
        echo "name=$(cfg_get "$cfg" name)"
        echo "core=$core"
        echo "file=$library_name"
        echo "version=$(cfg_get "$cfg" tag)"
        echo "commit=$commit"
        echo "build=$(build_id "$core")"
        echo "license=$(cfg_get "$cfg" license)"
        echo "free=$(cfg_get "$cfg" free)"
        echo "type=$(cfg_get "$cfg" type)"
        echo "systems=$(cfg_get "$cfg" systems)"
        echo "asset=$asset"
        echo "size=$(size_of "$out/$asset")"
        echo "sha256=$(sha256_of "$out/$asset")"
        echo "library_size=$(size_of "$library")"
        echo "library_sha256=$(sha256_of "$library")"
        echo "source=$source_name"
        echo "source_sha256=$(sha256_of "$out/$source_name")"
    } >> "$manifest"
    built="$built
[$target/$core]"
    echo "release: $target/$core -> $asset"
done

[ -n "$previous" ] || exit 0
[ -f "$previous/manifest.cfg" ] || { echo "release: no previous manifest.cfg, nothing kept"; exit 0; }

# One file per block of the previous manifest (its header line first).
blocks="$out/.previous-blocks"
rm -rf "$blocks"
mkdir -p "$blocks"
awk -v dir="$blocks" '/^\[/ { n++; f = sprintf("%s/%05d", dir, n) } n { print > f }' "$previous/manifest.cfg"

for block in "$blocks"/*; do
    [ -f "$block" ] || continue
    header=$(head -n 1 "$block")
    case "$built" in
        *"$header"*) continue ;;
    esac
    core=$(cfg_get "$block" core)
    cfg="$repo_root/cores/$core/core.cfg"
    if [ ! -f "$cfg" ]; then
        echo "release: $header dropped (no cores/$core)"
        continue
    fi
    [ "$(cfg_get "$block" commit)" = "$(cfg_get "$cfg" commit)" ] ||
        die "$header: the previous release has commit $(cfg_get "$block" commit), core.cfg $(cfg_get "$cfg" commit), and this run didn't build it"
    asset=$(cfg_get "$block" asset)
    source_name=$(cfg_get "$block" source)
    [ -f "$previous/$asset" ] || die "$header: the previous release has no $asset"
    [ "$(sha256_of "$previous/$asset")" = "$(cfg_get "$block" sha256)" ] || die "$header: $asset doesn't match its SHA-256"
    [ -f "$previous/$source_name" ] || die "$header: the previous release has no $source_name"
    cp "$previous/$asset" "$out/$asset"
    if [ ! -f "$out/$source_name" ]; then
        cp "$previous/$source_name" "$out/$source_name"
    fi
    # The block as it was, blank lines between blocks as above. The CI rebuilds
    # a core whose folder changed, so a kept block's build= is the folder's
    # now; a block from before build= existed gets it after commit=.
    build=$(build_id "$core")
    if grep -q '^build=' "$block"; then
        [ "$(cfg_get "$block" build)" = "$build" ] ||
            die "$header: the previous release has build $(cfg_get "$block" build), cores/$core is $build, and this run didn't build it"
        { echo ""; grep -v '^$' "$block"; } >> "$manifest"
    else
        { echo ""; grep -v '^$' "$block" | sed "/^commit=/a build=$build"; } >> "$manifest"
    fi
    echo "release: $header kept from the previous release ($asset)"
done
rm -rf "$blocks"
