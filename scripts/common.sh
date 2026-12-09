# Shared by the scripts in this folder (sourced, not run).

repo_root=$(cd "$(dirname "$0")/.." && pwd)

# cfg_get FILE KEY: the value of KEY=value in a core's core.cfg ("" if absent).
cfg_get() {
    sed -n "s/^$2=//p" "$1" | head -n 1
}

# How many compile jobs to run.
jobs_count() {
    nproc 2>/dev/null || echo 4
}

# The Android ABIs the cores are built for, as piccolo's APK carries them
# (frontends-common's MULTITAP_BUILD_TARGET names them android-<abi>).
android_abis="arm64-v8a armeabi-v7a x86_64"

# platform_parse ARG: build-core.sh's and smoke.sh's <platform> argument.
# Sets PLATFORM (linux, windows, android, web: what a core's build.sh
# looks at), ANDROID_ABI (android only) and DIST_NAME (the folder under
# dist/: the platform, or android-<abi>). "android" alone is arm64-v8a.
platform_parse() {
    ANDROID_ABI=""
    case "$1" in
        linux|windows|web)
            PLATFORM=$1
            ;;
        android)
            PLATFORM=android
            ANDROID_ABI=arm64-v8a
            ;;
        android-*)
            PLATFORM=android
            ANDROID_ABI=${1#android-}
            case " $android_abis " in
                *" $ANDROID_ABI "*) ;;
                *) die "unknown Android ABI: $ANDROID_ABI (one of: $android_abis)" ;;
            esac
            ;;
        *)
            die "unknown platform: $1"
            ;;
    esac
    DIST_NAME=$PLATFORM
    if [ -n "$ANDROID_ABI" ]; then
        DIST_NAME="android-$ANDROID_ABI"
    fi
}

# The file extension of a core on PLATFORM.
lib_ext() {
    case "$1" in
        windows) echo dll ;;
        web)     echo a ;;
        *)       echo so ;;
    esac
}

die() {
    echo "error: $*" >&2
    exit 1
}
