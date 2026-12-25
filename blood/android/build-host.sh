#!/bin/sh
set -eu

# Compile the ui.android C23 NativeActivity host for one Android ABI.
# Usage: ANDROID_NDK_HOME=/path/to/ndk ./blood/android/build-host.sh [arm64|x86_64]

ARCH=${1:-arm64}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BLOOD_ROOT="$ROOT/blood"

if [ -n "${ANDROID_NDK_HOME:-}" ]; then
    NDK_REF="$ANDROID_NDK_HOME"
else
    SDK_ROOT=${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}
    if [ -z "$SDK_ROOT" ] || [ ! -d "$SDK_ROOT/ndk" ]; then
        echo "Set ANDROID_NDK_HOME to an Android NDK (API 28+)." >&2
        exit 1
    fi
    NDK_REF=$(ls -d "$SDK_ROOT"/ndk/* | sort -V | tail -1)
fi

case "$(uname -s)" in
    Darwin) HOST_TAG=darwin-x86_64 ;;
    Linux) HOST_TAG=linux-x86_64 ;;
    *) echo "Unsupported host OS" >&2; exit 1 ;;
esac

case "$ARCH" in
    arm64|aarch64)
        ABI=arm64-v8a
        CC="$NDK_REF/toolchains/llvm/prebuilt/$HOST_TAG/bin/aarch64-linux-android28-clang"
        ;;
    x86_64|amd64)
        ABI=x86_64
        CC="$NDK_REF/toolchains/llvm/prebuilt/$HOST_TAG/bin/x86_64-linux-android28-clang"
        ;;
    *) echo "Unsupported ARCH '$ARCH' (use arm64 or x86_64)" >&2; exit 1 ;;
esac

if [ ! -x "$CC" ]; then
    echo "NDK compiler not found: $CC" >&2
    exit 1
fi

OUT="$BLOOD_ROOT/android/build/$ABI"
STAGE="$OUT/stage/ui"
rm -rf "$STAGE"
mkdir -p "$OUT" "$STAGE/android"

UI_PKG=$(find "$BLOOD_ROOT/.blood/pkgs" -name ui_host_abi.h -print -quit 2>/dev/null | xargs dirname 2>/dev/null || true)
if [ -z "$UI_PKG" ] || [ ! -f "$UI_PKG/ui_host_abi.h" ]; then
    echo "ui package not found. Run 'blood pkg fetch' in blood/ first." >&2
    exit 1
fi
cp -r "$UI_PKG"/. "$STAGE"/
chmod -R u+w "$STAGE"
rm -rf "$STAGE/android"
mkdir -p "$STAGE/android/host"
cp "$BLOOD_ROOT/android/AndroidApp.h" "$STAGE/android/AndroidApp.h"
cp "$BLOOD_ROOT/android/host"/*.c "$BLOOD_ROOT/android/host"/*.h "$STAGE/android/host/"

for src in native_activity vulkan_android vulkan_text_android text_android text_atlas_android bootstrap_android; do
    "$CC" -std=c23 -Wall -Wextra -Werror -fPIC -fvisibility=hidden -c \
        -I "$STAGE/android/host" \
        "$STAGE/android/host/${src}.c" -o "$OUT/${src}.o"
done

echo "Compiled ui.android host objects into $OUT."
echo
echo "Next: build the Blood app cdylib that exports the AndroidApp.h ABI"
echo "with the same NDK target and link these objects into libtdrive.so, e.g.:"
echo "  $CC -shared -o $OUT/libtdrive.so <your blood cdylib> $OUT/*.o -landroid -llog -lm -ldl"
echo "Then package with blood/android/AndroidManifest.xml using aapt2, zipalign and apksigner."
