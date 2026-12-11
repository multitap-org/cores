#!/bin/sh
# Which cores the CI builds: only those whose folder changed.
#   scripts/changed-cores.sh <base commit> <head commit>
#   scripts/changed-cores.sh all
# Prints four lines for $GITHUB_OUTPUT, JSON arrays:
#   cores=[...]   the cores to build for Linux
#   windows=[...] those of them that also build for Windows (all but
#                 core.cfg windows=no)
#   android=[...] the Android builds of them, {"core":...,"abi":...}: every
#                 ABI in common.sh's android_abis, or only core.cfg's
#                 android_abis= (a space-separated list) when it has one
#   web=[...]     those of them that also get a web build (core.cfg web=)
#
# A change under cores/<core>/ builds that core. A change anywhere else
# builds every core (scripts/, deps/, smoke/, the workflow ...), except the
# files listed in `ignored` below, which no build reads. A removed core also
# builds every core, so the next release no longer lists it. "all", a base
# that isn't a commit (a new branch's push, 000...) or one not in the
# history builds every core too.
set -eu
. "$(dirname "$0")/common.sh"

# Files no build reads: changing them builds nothing.
ignored="README.md LICENSE .gitignore keys/* tools/index_sign.cpp scripts/pin-check.sh .github/workflows/pin-check.yml"

all_cores() {
    for cfg in "$repo_root"/cores/*/core.cfg; do
        basename "$(dirname "$cfg")"
    done
}

# json_array WORD...: ["a","b"].
json_array() {
    printf '['
    sep=""
    for word in "$@"; do
        printf '%s"%s"' "$sep" "$word"
        sep=","
    done
    printf ']'
}

print_outputs() {
    windows=""
    web=""
    android=""
    for core in "$@"; do
        cfg="$repo_root/cores/$core/core.cfg"
        if ! grep -q '^windows=no$' "$cfg" 2>/dev/null; then
            windows="$windows $core"
        fi
        abis=$(cfg_get "$cfg" android_abis)
        for abi in ${abis:-$android_abis}; do
            case " $android_abis " in
                *" $abi "*) ;;
                *) die "$cfg: unknown Android ABI $abi" ;;
            esac
            android="$android${android:+,}{\"core\":\"$core\",\"abi\":\"$abi\"}"
        done
        if grep -q '^web=' "$cfg" 2>/dev/null; then
            web="$web $core"
        fi
    done
    # shellcheck disable=SC2086
    echo "cores=$(json_array "$@")"
    # shellcheck disable=SC2086
    echo "windows=$(json_array $windows)"
    echo "android=[$android]"
    # shellcheck disable=SC2086
    echo "web=$(json_array $web)"
}

print_all() {
    # shellcheck disable=SC2046
    print_outputs $(all_cores)
    exit 0
}

if [ $# -eq 1 ] && [ "$1" = all ]; then
    print_all
fi
[ $# -eq 2 ] || die "usage: changed-cores.sh <base commit> <head commit> | all"
base=$1
head=$2

git -C "$repo_root" cat-file -e "$base^{commit}" 2>/dev/null || print_all
git -C "$repo_root" cat-file -e "$head^{commit}" 2>/dev/null || die "$head is not a commit"

# The files the head changed since it left the base (three dots: what the
# base got meanwhile doesn't count).
changed=$(git -C "$repo_root" diff --name-only "$base...$head")

cores=""
for path in $changed; do
    case "$path" in
        cores/*/*)
            core=${path#cores/}
            core=${core%%/*}
            # A removed core: rebuild everything, see above.
            [ -f "$repo_root/cores/$core/core.cfg" ] || print_all
            case " $cores " in
                *" $core "*) ;;
                *) cores="$cores $core" ;;
            esac
            ;;
        *)
            skip=false
            set -f  # the patterns are matched by case, not expanded here
            for pattern in $ignored; do
                # shellcheck disable=SC2254
                case "$path" in
                    $pattern) skip=true ;;
                esac
            done
            set +f
            [ "$skip" = true ] || print_all
            ;;
    esac
done

# shellcheck disable=SC2086
print_outputs $cores
