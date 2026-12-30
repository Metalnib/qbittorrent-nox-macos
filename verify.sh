#!/bin/bash
# Checks what the build is made from. Nothing is compiled unless this passes.
#   ./verify.sh                sources and downloads, in a git checkout or an unpacked source archive
#   ./verify.sh release TAG    the owner's signature on a release tag and on its commit
set -euo pipefail
cd "$(dirname "$0")"
. ./versions.env
# Nothing inherited (GIT_DIR, GIT_INDEX_FILE, GIT_CONFIG_COUNT, ...) may point git elsewhere or configure it.
# shellcheck disable=SC2046 # a list of variable names
[ ! -e .git ] || unset $(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_NO_REPLACE_OBJECTS=1

die() { echo "verify: $*" >&2; exit 1; }

# The commit recorded for a submodule: repository, path.
gitlink() { git -C "$1" ls-files -s -- "$2" | awk '{ print $2 }'; }

# A checkout of exactly the given commit, with nothing changed or added.
pinned() {
    local changes
    [ "$(git -C "$1" rev-parse HEAD)" = "$2" ] || die "$1 is not at commit $2"
    changes=$(git -C "$1" status --porcelain --ignored --untracked-files=all) || die "cannot read the state of $1"
    [ -z "$changes" ] || die "$1 has changed or extra files:
$changes"
}

# A tag as its repository has it today: path, tag, pinned commit.
tag_points_at() {
    git -C "$1" fetch -q --force origin "refs/tags/$2:refs/tags/$2" || die "cannot fetch tag $2 for $1"
    [ "$(git -C "$1" rev-parse "refs/tags/$2^{commit}")" = "$3" ] || die "$1: tag $2 does not point at commit $3"
}

qbittorrent_signature() {
    local gpg status home
    gpg=$(command -v gpg) || die "gpg is needed to check qBittorrent's signature"
    home=$(mktemp -d /tmp/nox-gpg.XXXXXX) # an empty keyring, with a path short enough for gpg's sockets
    # shellcheck disable=SC2064 # expanded now: the variable is out of scope when the trap runs
    trap "GNUPGHOME='$home' gpgconf --kill all >/dev/null 2>&1 || true; rm -rf '$home'" EXIT
    GNUPGHOME=$home "$gpg" --batch --quiet --import keys/qbittorrent.asc
    status=$(GNUPGHOME=$home git -C src/qbittorrent -c gpg.openpgp.program="$gpg" verify-tag --raw "refs/tags/$QBT_TAG" 2>&1) ||
        die "qBittorrent tag $QBT_TAG has a bad or missing signature:
$status"
    grep -q '^\[GNUPG:\] GOODSIG ' <<<"$status" && grep -q "^\[GNUPG:\] VALIDSIG $QBT_KEY " <<<"$status" ||
        die "qBittorrent tag $QBT_TAG is not signed by key $QBT_KEY:
$status"
}

git_sources() {
    local dir
    for dir in src/qbittorrent src/libtorrent; do
        [ -e "$dir/.git" ] || git submodule update -q --init --depth 1 -- "$dir"
    done
    [ -e src/libtorrent/deps/try_signal/.git ] || git -C src/libtorrent submodule update -q --init --depth 1 -- deps/try_signal

    [ "$(gitlink . src/qbittorrent)" = "$QBT_COMMIT" ] || die "the src/qbittorrent submodule is not recorded at $QBT_COMMIT"
    [ "$(gitlink . src/libtorrent)" = "$LIBTORRENT_COMMIT" ] || die "the src/libtorrent submodule is not recorded at $LIBTORRENT_COMMIT"
    pinned src/qbittorrent "$QBT_COMMIT"
    pinned src/libtorrent "$LIBTORRENT_COMMIT"
    pinned src/libtorrent/deps/try_signal "$(gitlink src/libtorrent deps/try_signal)"

    tag_points_at src/qbittorrent "$QBT_TAG" "$QBT_COMMIT"
    qbittorrent_signature
    tag_points_at src/libtorrent "$LIBTORRENT_TAG" "$LIBTORRENT_COMMIT"
}

# A source archive has no git data: every file must match the list made when the archive was packed.
archive_sources() {
    local extra
    export LC_ALL=C
    [ -f SOURCE-FILES.sha256 ] || die "neither a git checkout nor a source archive"
    shasum -a 256 -c --quiet SOURCE-FILES.sha256 || die "a file differs from SOURCE-FILES.sha256"
    extra=$(comm -13 <(sed 's/^[0-9a-f]*  //' SOURCE-FILES.sha256 | sort) \
        <(find . ! -type d ! -path './out/*' ! -path ./SOURCE-FILES.sha256 ! -path ./.DS_Store | sort))
    [ -z "$extra" ] || die "files that SOURCE-FILES.sha256 does not list:
$extra"
    [ -z "$(find . -type l ! -path './out/*')" ] || die "the archive must not hold symbolic links"
}

# A pinned download, fetched only when it is not here yet: URL, SHA-256.
download() {
    local file=downloads/${1##*/}
    if [ ! -f "$file" ]; then
        mkdir -p downloads
        echo "verify: downloading $1"
        curl -fsSL --proto '=https' --tlsv1.2 --retry 3 -o "$file.part" "$1" || die "cannot download $1"
        mv "$file.part" "$file"
    fi
    echo "$2  $file" | shasum -a 256 -c --status ||
        die "checksum of $file does not match versions.env; delete that file to download it again"
}

# ssh-keygen checks neither touch (flag 1) nor PIN (flag 4); the key signs a record of both, so check it here.
touched_with_pin() { # tag|commit NAME
    git cat-file "$1" "$2" | perl -MMIME::Base64 -e '
        my ($kind, $text) = (shift, do { local $/; <STDIN> });
        # Read the block that git verifies: the one in the header of a commit, the last one in a tag.
        if ($kind eq "commit") {
            # Exactly one gpgsig header: git joins several, and lines between them could pose as the signature.
            $text =~ s/\n\n.*//s;
            $text .= "\n";
            my @sig = $text =~ /^gpgsig (.*\n(?: .*\n)*)/mg;
            exit 1 unless @sig == 1;
            ($text = $sig[0]) =~ s/^ //mg;
        } else {
            $text =~ s/.*^(?=-----BEGIN )//ms;
        }
        $text =~ m{\A-----BEGIN SSH SIGNATURE-----\n([A-Za-z0-9+/=\n]+)\n-----END SSH SIGNATURE-----} or exit 1;
        my $signature = (unpack "x10 N/a N/a N/a N/a N/a", decode_base64($1))[4];
        my ($type, undef, $flags) = unpack "N/a N/a C", $signature;
        exit !($type eq "sk-ssh-ed25519\@openssh.com" && ($flags & 5) == 5)' "$1"
}

# Only the owner's hardware key may release: the tag and its commit both need its signature.
release() {
    local tag=$1 commit
    local ssh_only=(-c gpg.openpgp.program=false -c gpg.x509.program=false -c gpg.ssh.program=ssh-keygen
        -c gpg.ssh.allowedSignersFile="$PWD/keys/allowed_signers")

    [[ $tag =~ ^v${QBT_VERSION//./\\.}-[1-9][0-9]*$ ]] || die "release tag '$tag' is not v$QBT_VERSION-N"
    grep -qv -e '^#' -e '^[[:space:]]*$' keys/allowed_signers ||
        die "owner's signature: keys/allowed_signers holds no key"
    [ "$(git cat-file -t "refs/tags/$tag" 2>/dev/null)" = tag ] || die "owner's signature: tag $tag is missing or unsigned"
    [ "$(git cat-file tag "refs/tags/$tag" | sed -n '1,/^$/s/^tag //p')" = "$tag" ] ||
        die "owner's signature: tag $tag carries the signature of a differently named tag"
    commit=$(git rev-parse "refs/tags/$tag^{commit}")
    [ "$commit" = "$(git rev-parse HEAD)" ] || die "tag $tag is not the checked-out commit"
    git merge-base --is-ancestor "$commit" refs/remotes/origin/main || die "tag $tag is not on main"
    git "${ssh_only[@]}" verify-tag "refs/tags/$tag" || die "owner's signature: tag $tag is unsigned or signed by another key"
    git "${ssh_only[@]}" verify-commit "$commit" || die "owner's signature: commit $commit is unsigned or signed by another key"
    touched_with_pin tag "refs/tags/$tag" || die "owner's signature: tag $tag was not signed with the key's PIN and touch"
    touched_with_pin commit "$commit" || die "owner's signature: commit $commit was not signed with the key's PIN and touch"
    echo "verify: tag $tag and commit $commit carry the owner's signature, made with PIN and touch"
}

case "${1:-}" in
    "")
        if [ -e .git ]; then
            git_sources
            checked="sources and downloads match versions.env"
        else
            # Without git data the sources can only be compared with the list that came with them.
            archive_sources
            checked="files match the archive's own list (SOURCE-FILES.sha256), downloads match versions.env"
        fi
        download "$OPENSSL_URL" "$OPENSSL_SHA256"
        download "$BOOST_URL" "$BOOST_SHA256"
        download "$QTBASE_URL" "$QTBASE_SHA256"
        download "$QTTOOLS_URL" "$QTTOOLS_SHA256"
        echo "verify: $checked"
        ;;
    release) release "${2:?usage: ./verify.sh release TAG}" ;;
    *) die "usage: ./verify.sh [release TAG]" ;;
esac
