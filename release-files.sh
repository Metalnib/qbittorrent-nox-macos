#!/bin/bash
# Gathers a release's files from the artifacts of the run, after checking that the binary is the file that both
# builds produced and the rest is what the source job made. It reads the artifacts and runs nothing from them.
#   SHA_CHECKOUT=... SHA_ARCHIVE=... SHA_SOURCE=... SHA_LICENSES=... ./release-files.sh ARTIFACTS-DIR TAG
set -euo pipefail
cd "$(dirname "$0")"

die() { echo "release-files: $*" >&2; exit 1; }
from=$1 tag=$2

[[ ${SHA_CHECKOUT:-} =~ ^[0-9a-f]{64}$ ]] && [ "$SHA_CHECKOUT" = "${SHA_ARCHIVE:-}" ] ||
    die "the two builds did not report one and the same hash"
for build in checkout archive; do
    [ "$(shasum -a 256 "$from/build-$build/qbittorrent-nox" | cut -d' ' -f1)" = "$SHA_CHECKOUT" ] ||
        die "the file of the $build build is not the one that build reported"
done

archive=qbittorrent-nox-${tag#v}-source.tar.gz
# A build job runs upstream code and could replace the source job's artifact, so compare with what that job reported.
same() { [[ $2 =~ ^[0-9a-f]{64}$ ]] && [ "$(shasum -a 256 "$1" | cut -d' ' -f1)" = "$2" ]; }
same "$from/source/$archive" "${SHA_SOURCE:-}" || die "$archive is not the file the source job made"
same "$from/source/licenses.tar.gz" "${SHA_LICENSES:-}" || die "licenses.tar.gz is not the file the source job made"
rm -rf out/release && mkdir -p out/release
cp "$from/build-checkout/qbittorrent-nox" "$from/build-checkout/build-info.txt" \
    "$from/source/licenses.tar.gz" "$from/source/$archive" out/release/
cd out/release
shasum -a 256 qbittorrent-nox build-info.txt licenses.tar.gz "$archive" >SHA256SUMS
cat SHA256SUMS
