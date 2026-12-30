#!/bin/bash
# Packs everything that builds the binary without network access: this recipe, both sources and the pinned downloads.
#   ./source-archive.sh [LABEL]   writes out/qbittorrent-nox-LABEL-source.tar.gz (in a git checkout)
set -euo pipefail
cd "$(dirname "$0")"
. ./versions.env
# Nothing inherited may point git at another repository, index or configuration.
# shellcheck disable=SC2046 # a list of variable names
[ ! -e .git ] || unset $(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null COPYFILE_DISABLE=1
name=qbittorrent-nox-${1:-$QBT_VERSION}-source

[ -e .git ] || { echo "source-archive: needs a git checkout" >&2; exit 1; }
./verify.sh

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/$name/downloads" out

# The recipe is what git tracks here; the sources are the submodules that verify.sh just found unchanged.
git ls-files -z -- . ':!src' | tar --null -T /dev/stdin -cf - | tar -xf - -C "$stage/$name"
for part in qbittorrent libtorrent; do
    mkdir -p "$stage/$name/src/$part"
    tar -C "src/$part" --exclude .git -cf - . | tar -C "$stage/$name/src/$part" -xf -
done
for url in "$OPENSSL_URL" "$BOOST_URL" "$QTBASE_URL" "$QTTOOLS_URL"; do
    cp "downloads/${url##*/}" "$stage/$name/downloads/"
done

# The list that verify.sh checks when there is no git data.
(cd "$stage/$name" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256 >../files.sha256)
mv "$stage/files.sha256" "$stage/$name/SOURCE-FILES.sha256"

tar --no-xattrs --no-mac-metadata -czf "out/$name.tar.gz" -C "$stage" "$name"
echo "source-archive: out/$name.tar.gz"
