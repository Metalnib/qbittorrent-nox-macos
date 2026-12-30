#!/bin/bash
# Refreshes the licence texts under LICENSES/ from the pinned sources. Run ./verify.sh first.
set -euo pipefail
cd "$(dirname "$0")"
. ./versions.env
export LC_ALL=C

rm -rf LICENSES/qBittorrent LICENSES/libtorrent LICENSES/OpenSSL LICENSES/Boost LICENSES/Qt
mkdir -p LICENSES/qBittorrent LICENSES/libtorrent LICENSES/OpenSSL LICENSES/Boost LICENSES/Qt
qt=downloads/qtbase-everywhere-src-$QT_VERSION.tar.xz
boost=boost_${BOOST_VERSION//./_}

cp src/qbittorrent/COPYING src/qbittorrent/COPYING.GPLv2 src/qbittorrent/COPYING.GPLv3 LICENSES/qBittorrent/
cp src/libtorrent/LICENSE LICENSES/libtorrent/LICENSE
cp src/libtorrent/src/ed25519/LICENSE LICENSES/libtorrent/LICENSE.ed25519
cp src/libtorrent/deps/try_signal/LICENSE LICENSES/libtorrent/LICENSE.try_signal
tar -xf "downloads/openssl-$OPENSSL_VERSION.tar.gz" --strip-components 1 -C LICENSES/OpenSSL "openssl-$OPENSSL_VERSION/LICENSE.txt"
tar -xf "downloads/$boost.tar.gz" --strip-components 1 -C LICENSES/Boost "$boost/LICENSE_1_0.txt"
# Qt and the code Qt bundles: every licence text and attribution file of qtbase.
tar -tf "$qt" | grep -E '(/LICENSES/[^/]+|/qt_attribution\.json|/(LICENSE|LICENCE|COPYING|COPYRIGHT|NOTICE)[^/]*)$' |
    grep -vE '/(tests|examples)/' | tar -xf "$qt" --strip-components 1 -C LICENSES/Qt -T /dev/stdin

# Code bundled inside qBittorrent, whose notices sit at the top of its files.
third=src/qbittorrent/src/base/3rdparty
sed -n '/^\* Copyright (C) .*Lua\.org/,/^\*\*\*\*\*\*\*\*/p' "$third/lua/include/lua/lua.h" >LICENSES/qBittorrent/Lua.txt
{ sed -n '/^#pragma once/q;p' "$third/luabridge/LuaBridge/LuaBridge.h"; cat LICENSES/Qt/LICENSES/MIT.txt; } \
    >LICENSES/qBittorrent/LuaBridge.txt
sed -n '/^\/\//!q;p' "$third/expected.hpp" >LICENSES/qBittorrent/expected.txt
for script in src/qbittorrent/src/webui/www/private/scripts/lib/*.js; do
    echo "== ${script##*/}"
    perl -0777 -ne 'print "$1\n\n" if m{\A\s*(/\*.*?\*/)}s' "$script"
done >LICENSES/qBittorrent/WebUI-libraries.txt

empty=$(find LICENSES -type f -empty)
[ -z "$empty" ] || { printf 'licenses: empty notice, has an upstream file changed?\n%s\n' "$empty" >&2; exit 1; }
