#!/bin/bash
# Runs a built server on a throwaway profile and checks what Vipera relies on. Needs to reach github.com.
#   ./smoke-test.sh [FILE]        default: out/qbittorrent-nox
set -euo pipefail
[ $# = 0 ] || set -- "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")" # a relative FILE is the caller's, not ours
cd "$(dirname "$0")"
. ./versions.env

die() {
    echo "smoke-test: $*" >&2
    [ ! -f "$tmp/log" ] || sed 's/^/  server: /' "$tmp/log" >&2
    exit 1
}
binary=${1:-out/qbittorrent-nox}
tmp=$(mktemp -d /tmp/nox-smoke.XXXXXX)
server=
stop() {
    [ -z "$server" ] || { kill "$server" 2>/dev/null && wait "$server" 2>/dev/null; } || true
    rm -rf "$tmp"
}
trap stop EXIT

free_port() {
    local port
    for port in $(jot -r 20 20000 60000); do
        nc -z 127.0.0.1 "$port" 2>/dev/null || { echo "$port"; return; }
    done
    die "no free port"
}
web=$(free_port)
# Assigned here, where a failure stops the script, and never the Web UI's own port.
torrents=$web
while [ "$torrents" = "$web" ]; do torrents=$(free_port); done
url=http://127.0.0.1:$web/api/v2
key=qbt_$(openssl rand -hex 14)

mkdir -p "$tmp/qBittorrent/config"
# On macOS the settings file is .ini. Nothing but the RSS request below should leave the machine.
cat >"$tmp/qBittorrent/config/qBittorrent.ini" <<EOF
[BitTorrent]
Session\DHTEnabled=false
Session\PeXEnabled=false
Session\LSDEnabled=false
Session\Port=$torrents

[Meta]
MigrationVersion=9999

[Network]
PortForwardingEnabled=false

[WebUI]
Address=127.0.0.1
APIKey=$key
EOF

"$binary" --profile="$tmp" --webui-port="$web" --confirm-legal-notice >"$tmp/log" 2>&1 &
server=$!

status() { curl -s -o /dev/null --max-time 10 -w '%{http_code}' "$@" || true; }
api() { curl -sS --fail --max-time 30 -H "Authorization: Bearer $key" "${@:2}" "$url/$1"; }

for attempt in $(seq 60); do
    [ "$(status "$url/app/version")" = 000 ] || break
    kill -0 "$server" 2>/dev/null || die "the server stopped while starting"
    [ "$attempt" != 60 ] || die "the server did not answer in 30 s"
    sleep 0.5
done

[ "$(status "$url/app/version")" = 403 ] || die "a request without a key was not refused with 403"
version=$(api app/version) || die "a request with the key failed"
[ "$version" = "v$QBT_VERSION" ] || die "version is '$version', not v$QBT_VERSION"

build=$(api app/buildInfo) || die "cannot read app/buildInfo"
for part in "qt\":\"$QT_VERSION" "libtorrent\":\"$LIBTORRENT_VERSION.0" "boost\":\"$BOOST_VERSION" "openssl\":\"$OPENSSL_VERSION"; do
    grep -qF "\"$part\"" <<<"$build" || die "app/buildInfo does not report \"$part\": $build"
done

address=$(ifconfig | awk '$1 == "inet" && $2 !~ /^127\./ { print $2; exit }')
[ -n "$address" ] || die "this machine has no network address to test against"
refused=0
curl -s -o /dev/null --max-time 5 "http://$address:$web/" || refused=$?
[ "$refused" = 7 ] || die "the Web API should refuse connections on $address (curl exit $refused)"

# An HTTPS download by the server itself, with its own TLS and macOS's certificates.
api rss/addFeed --data-urlencode "url=https://github.com/qbittorrent/qBittorrent/releases.atom" -d path=smoke >/dev/null ||
    die "cannot add the test feed"
api rss/refreshItem -d itemPath=smoke >/dev/null || die "cannot refresh the test feed"
for attempt in $(seq 60); do
    feed=$(api "rss/items?withData=true") || die "cannot read the test feed"
    if grep -qF '"articles":[{' <<<"$feed" && grep -qF '"hasError":false' <<<"$feed"; then break; fi
    [ "$attempt" != 60 ] || die "no HTTPS download from github.com: $(head -c 300 <<<"$feed")"
    sleep 1
done

echo "smoke-test: passed (qBittorrent $version, loopback only, key required, HTTPS download works)"
