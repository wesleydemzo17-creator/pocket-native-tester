#!/bin/bash
# ci-packs.sh <dir> <apk url>: what scripts/android/build.sh packs besides
# the engine, for a build on GitHub's runners:
# - LLVM's pack, taken from the official APK and checked against
#   Builder.java's LLVM_SHA256, rather than hours of kit/build-llvm.sh;
# - Turnip's zip and libadrenotools, built by kit/build-turnip.sh at its
#   pinned commits. build.sh still checks the zip against Drivers.java's
#   TURNIP_SHA256, so a driver that doesn't come out the same stops the
#   build rather than going in.
# Prints LLVM_PACK, TURNIP_PACK and ADRENOTOOLS lines for $GITHUB_ENV.
set -euo pipefail
dir="$(realpath -m "${1:?usage: ci-packs.sh <dir> <apk url>}")" url="${2:?}"
repo="$(cd "$(dirname "$0")/../.." && pwd)"
java="$repo/android/app/java/io/github/pocketnative"
mkdir -p "$dir"

curl -sSfL -o "$dir/official.apk" "$url"
llvm=$(sed -n 's/.*String LLVM = "\(.*\)";/\1/p' "$java/Builder.java")
sum=$(sed -n 's/.*LLVM_SHA256 = "\(.*\)";/\1/p' "$java/Builder.java")
unzip -p "$dir/official.apk" "assets/llvm-$llvm-android.tar.zst" > "$dir/llvm-$llvm-android.tar.zst"
echo "$sum  $dir/llvm-$llvm-android.tar.zst" | sha256sum -c --quiet - || {
    echo "::error::the official APK doesn't hold the LLVM $llvm Builder.java expects" >&2; exit 1; }

turnip=$(sed -n 's/.*String TURNIP = "\(.*\)";/\1/p' "$java/Drivers.java")
# an earlier run's, kept by the workflow's cache, is built again only when
# missing
[ -f "$dir/turnip/out/pocket-native-turnip-$turnip.zip" ] && [ -f "$dir/turnip/out/libadrenotools/lib/libadrenotools.a" ] ||
    bash "$repo/kit/build-turnip.sh" "$dir/turnip" >&2

echo "LLVM_PACK=$dir/llvm-$llvm-android.tar.zst"
echo "TURNIP_PACK=$dir/turnip/out/pocket-native-turnip-$turnip.zip"
echo "ADRENOTOOLS=$dir/turnip/out/libadrenotools"
