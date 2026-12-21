#!/bin/bash
# ci-packs.sh <dir> <apk url>: what scripts/android/build.sh packs besides
# the engine, for a build on GitHub's runners:
# - LLVM's pack, taken from the official APK and checked against
#   Builder.java's LLVM_SHA256, rather than hours of kit/build-llvm.sh;
# - Turnip's zip, packed again from the driver the official APK carries, as
#   kit/build-turnip.sh packs it. A Turnip built here doesn't come out byte
#   for byte the official one, so this fork's Drivers.java has the hash of
#   this zip, and build.sh still checks it: another driver stops the build;
# - libadrenotools, built by kit/build-turnip.sh at its pinned commit.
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
grep -q "\"driverVersion\": \"$turnip\"" <(unzip -p "$dir/official.apk" assets/drivers/turnip/meta.json) || {
    echo "::error::the official APK doesn't carry the Turnip $turnip Drivers.java names" >&2; exit 1; }
rm -rf "$dir/official-turnip" && mkdir -p "$dir/official-turnip"
unzip -q -j "$dir/official.apk" assets/drivers/turnip/meta.json assets/drivers/turnip/libvulkan_freedreno.so -d "$dir/official-turnip"
chmod 644 "$dir/official-turnip"/* && touch -d @315619200 "$dir/official-turnip"/*
zip="$dir/pocket-native-turnip-$turnip.zip"
rm -f "$zip" && (cd "$dir/official-turnip" && TZ=UTC zip -q -X -9 "$zip" meta.json libvulkan_freedreno.so)

# an earlier run's, kept by the workflow's cache, is built again only when
# missing
[ -f "$dir/turnip/out/pocket-native-turnip-$turnip.zip" ] && [ -f "$dir/turnip/out/libadrenotools/lib/libadrenotools.a" ] ||
    bash "$repo/kit/build-turnip.sh" "$dir/turnip" >&2

echo "LLVM_PACK=$dir/llvm-$llvm-android.tar.zst"
echo "TURNIP_PACK=$zip"
echo "ADRENOTOOLS=$dir/turnip/out/libadrenotools"
