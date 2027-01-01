# Check your download

Three questions, three checks. Please do all of them: each one covers something the others can't.

You need git, GnuPG and [GitHub's command line tool](https://cli.github.com). Sign in to the last one with `gh auth login`; a
free GitHub account is enough. Then get this repository as it was for the release, here `v5.3.2-1`:

```sh
TAG=v5.3.2-1
git clone -q --branch "$TAG" https://github.com/Metalnib/qbittorrent-nox-macos
cd qbittorrent-nox-macos
```

Stay in this Terminal window for all three.

## 1. Is it qBittorrent's code?

For a quick look, open [`src` as it was for this release](https://github.com/Metalnib/qbittorrent-nox-macos/tree/v5.3.2-1/src)
and click `qbittorrent`. The address should end in `63f379494f2a95a49a977b235e5f48f06e883877`. That's the commit of
qBittorrent's own [5.3.2 release](https://github.com/qbittorrent/qBittorrent/releases/tag/release-5.3.2), whose signature
GitHub marks as verified. Compare the whole number, because GitHub can show other people's commits under qBittorrent's
address too.

These commands are the real proof:

```sh
git submodule update --init --depth 1 src/qbittorrent
git -C src/qbittorrent fetch --depth 1 origin tag release-5.3.2
git -C src/qbittorrent describe --tags --exact-match
gpg --import keys/qbittorrent.asc
git -C src/qbittorrent verify-tag release-5.3.2
```

The third command should answer `release-5.3.2`: the code is exactly that release. The last one should say "Good signature"
and name this key:

```
D8F3DA77AAC6741053599C136E4A2D025B7CC9A2
```

Compare it with the fingerprint on [qBittorrent's download page](https://www.qbittorrent.org/download). GnuPG also warns that
it can't tell whose key this is. That's what the comparison is for. If the answer, the signature or the key is different,
don't run the file.

## 2. Was the file built from it?

GitHub keeps a record of the code it built the file from. This compares your file with that record. Put in the path to your
download:

```sh
gh attestation verify ~/Downloads/qbittorrent-nox --repo Metalnib/qbittorrent-nox-macos \
  --signer-workflow Metalnib/qbittorrent-nox-macos/.github/workflows/build.yml \
  --source-ref "refs/tags/$TAG" --source-digest "$(git rev-parse "$TAG^{commit}")" \
  --deny-self-hosted-runners
```

It should say "Verification succeeded!". If it doesn't, don't run the file.

## 3. Does the release come from me?

Someone who broke into my GitHub account could publish a file that passes the second check. They couldn't sign it with my key:
a small USB device that only signs after I enter its PIN and touch it.

```sh
git -c gpg.ssh.allowedSignersFile="$PWD/keys/allowed_signers" verify-tag "$TAG"
git -c gpg.ssh.allowedSignersFile="$PWD/keys/allowed_signers" verify-commit "$TAG^{commit}"
```

You should see this line twice, exactly like this. If you see anything else, don't run the file.

```
Good "git" signature for owner with ED25519-SK key SHA256:TqPexBWee1k0e5sK0+Dx1N2sV3Q1RjP7wI4eVp+HwkE
```

The long code at the end identifies my key. The key and this page are both in this repository, so someone who took over my
account could change them together. Save the code the first time, and compare it every time after.

## What you still have to trust

These checks show which code and which scripts made the file. That my scripts change nothing in qBittorrent's code, you can
read in [`build.sh`](build.sh): it copies the code and builds it, and no step edits it.

Nobody can promise you that qBittorrent itself, GitHub's machines or the compiler are free of problems.

qBittorrent also needs a few other parts, and [`versions.env`](versions.env) lists the exact version of each:

- **libtorrent** does the downloading. Its releases aren't signed, so the build uses one exact version of its code.
- **OpenSSL, Qt and Boost** are the official downloads, compared with the checksums those projects publish.
