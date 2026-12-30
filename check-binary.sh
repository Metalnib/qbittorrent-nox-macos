#!/bin/bash
# What a released binary must be: arm64, for MACOS_TARGET, linked only to what macOS ships, no rpath,
# hardened and ad-hoc signed, and naming no path that another user of a Mac could create.
#   ./check-binary.sh FILE        LOCAL_BUILD=1 BUILD_DIR=path also allows that local build's own path
set -euo pipefail
file=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
cd "$(dirname "$0")"
. ./versions.env
export LC_ALL=C

failed=0
fail() { echo "check-binary: $*" >&2; failed=1; }

archs=$(lipo -archs "$file")
[ "$archs" = arm64 ] || fail "architectures are '$archs', not arm64"

minos=$(otool -l "$file" | awk '/LC_BUILD_VERSION/ { seen = 1 } seen && $1 == "minos" { print $2; exit }')
[ "$minos" = "$MACOS_TARGET" ] || fail "needs macOS '$minos', not $MACOS_TARGET"

libraries=$(otool -L "$file" | awk 'NR > 1 { print $1 }')
foreign=$(grep -Ev '^(/usr/lib|/System/Library)/' <<<"$libraries" || true)
[ -z "$foreign" ] || fail "links libraries that do not ship with macOS:
$foreign"

rpaths=$(otool -l "$file" | awk '$1 == "cmd" { rpath = $2 == "LC_RPATH" } rpath && $1 == "path" { print $2 }')
[ -z "$rpaths" ] || fail "has an rpath:
$rpaths"

codesign --verify --strict "$file" || fail "the signature does not verify"
signature=$(codesign -dv "$file" 2>&1) || true
grep -q 'flags=0x10002(adhoc,runtime)' <<<"$signature" || fail "is not ad-hoc signed with the hardened runtime"

# Text is read both as bytes and as UTF-16, which is how Qt stores many of its strings.
paths=$(perl -0777 -ne '
    my @text = split /[^\x20-\x7e]+/;
    push @text, map { tr/\0//dr } /(?:[\x20-\x7e]\0){2,}/g;
    my $top = qr{Applications|Library|System|Users|Volumes|bin|cores|dev|etc|home|opt|private|sbin|tmp|usr|var};
    for (@text) { print "$&\n" while m{/(?:$top)(?![\w.-])[^ \x22\x27:;,<>|*?]*}g }
' "$file" | sort -u)

# /Users/runner takes an administrator to create on a user's Mac; a local build's folder is allowed only when asked for.
build=$RELEASE_BUILD_DIR
[ "${LOCAL_BUILD:-0}" != 1 ] || build="$build|${BUILD_DIR:-$RELEASE_BUILD_DIR}"
# Folders that only macOS or an administrator can write to.
system='/System|/usr/lib|/usr/share|/usr/bin|/usr/sbin|/bin|/dev|/etc|/private/etc|/Library/Preferences'
# Named by upstream code and looked up there. Listed one by one, so that any new path fails.
upstream=(
    # temporary and system folders themselves
    /tmp /tmp/ /var/tmp /usr/tmp /private
    # added to PATH on macOS to find Python (qBittorrent src/app/main.cpp)
    /opt/homebrew/bin /usr/local/bin
    # Linux certificate folders, never read on macOS (Qt: QSslSocketPrivate::unixRootCertDirectories)
    /usr/local/ssl/ /usr/local/ssl/certs/ /opt/openssl/certs/ /var/ssl/certs/
    # Lua's defaults: the plugin engine opens neither the package nor the os library (src/base/plugins/plugin.cpp)
    /usr/local/share/lua/5.5/ /usr/local/lib/lua/5.5/ /usr/local/lib/lua/5.5/loadall.so /tmp/lua_XXXXXX
)

climbing=$(grep -E '/\.\.(/|$)' <<<"$paths" || true)
[ -z "$climbing" ] || fail "names paths that climb out of their folder with '..':
$climbing"

allowed="^(($build)([/=].*)?|($system)(/.*)?)\$"
foreign=$(grep -Ev "$allowed" <<<"$paths" | grep -Fxv -f <(printf '%s\n' "${upstream[@]}") || true)
[ -z "$foreign" ] || fail "names paths that are not allowed:
$foreign"

[ "$failed" = 0 ] || exit 1
echo "check-binary: $file passes"
