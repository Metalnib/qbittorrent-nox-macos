# qbittorrent-nox for the Mac

[qBittorrent](https://www.qbittorrent.org) comes in two forms. One is the desktop app. The other, `qbittorrent-nox`, has
no window of its own: it runs in the background, and you control it from your web browser or from another app.

The qBittorrent team doesn't offer the second one for the Mac. This repository does. It takes their source code, changes
nothing in it, and builds one file for Macs with Apple silicon and macOS 14 or newer.

I make it for Vipera, the qBittorrent client I'm working on, but you can use it without Vipera.

**This is not an official qBittorrent build.** If something is wrong with it, please report it here and not to the
qBittorrent team.

## Use it

Download `qbittorrent-nox` from the [releases page](https://github.com/Metalnib/qbittorrent-nox-macos/releases) and
[check it](#check-your-download). Then open Terminal, type `cd ~/Downloads` (or the folder it's in), and run:

```sh
chmod +x qbittorrent-nox
xattr -d com.apple.quarantine qbittorrent-nox
./qbittorrent-nox
```

The second line is there because Apple hasn't approved this file, so macOS blocks it when you download it with a browser.
That line removes the block. If it says "No such xattr", there was no block, and that's fine.

The first time, qBittorrent shows a legal notice and waits for you to press Enter. Then it prints a web address, a user
name and a temporary password:

1. Open the address in your browser. It's normally <http://localhost:8080>.
2. Log in as `admin` with that password.
3. Choose your own password under Tools → Options → WebUI. Until you do, you get a new temporary one at every start.

Other devices on your network can open that page too. If you want only this Mac to reach it, set the IP address in those
WebUI options to `127.0.0.1`.

It runs as long as that Terminal window is open. To stop it, press Control-C there.

If you also have the qBittorrent desktop app, quit it first. The two share their settings and torrents, and only one can
run at a time.

## Check your download

You're about to run a program made by a stranger, so don't just take my word for it. You can check two things yourself:
that the release comes from me, and that the file was built from the code you see here.

You need git and [GitHub's command line tool](https://cli.github.com). Sign in once with `gh auth login`; a free GitHub
account is enough.

### Does it come from me?

I sign every release with a hardware key: a small USB device that only signs after I enter its PIN and touch it. This
checks the signature, here for release `v5.3.2-1`:

```sh
TAG=v5.3.2-1
git clone https://github.com/Metalnib/qbittorrent-nox-macos
cd qbittorrent-nox-macos
git -c gpg.ssh.allowedSignersFile="$PWD/keys/allowed_signers" verify-tag "$TAG"
git -c gpg.ssh.allowedSignersFile="$PWD/keys/allowed_signers" verify-commit "$TAG^{commit}"
```

You should see this line twice, exactly like this:

```
Good "git" signature for owner with ED25519-SK key SHA256:TqPexBWee1k0e5sK0+Dx1N2sV3Q1RjP7wI4eVp+HwkE
```

If you see anything else, don't run the file.

The long code at the end identifies my key. The key and this page are both in this repository, so someone who took over
my account could change them together. Save the code the first time, and compare it every time after.

### Was it built from this code?

GitHub builds the file on its own machines and keeps a record of which code it used. This compares your file with that
record. Stay in the same Terminal window and put in the path to your download:

```sh
gh attestation verify ~/Downloads/qbittorrent-nox --repo Metalnib/qbittorrent-nox-macos \
  --signer-workflow Metalnib/qbittorrent-nox-macos/.github/workflows/build.yml \
  --source-ref "refs/tags/$TAG" --source-digest "$(git rev-parse "$TAG^{commit}")" \
  --deny-self-hosted-runners
```

It should say "Verification succeeded!".

Please do both checks. Someone who broke into my GitHub account could publish a file that passes the second one, but they
couldn't sign it with my key.

### What you still have to trust

These checks can't tell you whether GitHub's machines, Apple's compiler or qBittorrent itself are free of problems. The
source code that goes into the build is fixed, though, and [`versions.env`](versions.env) lists it:

- **qBittorrent:** the release its team signed. That signature is checked before a release is built.
- **libtorrent**, which does the downloading: one exact version of its code, because its releases aren't signed.
- **OpenSSL, Qt and Boost:** the official downloads, compared with the checksums those projects publish.

GitHub builds every release twice, on two machines, and nothing is released unless both files are identical.

## Build it yourself

You need Xcode, CMake, Ninja and GnuPG. Then:

```sh
git clone https://github.com/Metalnib/qbittorrent-nox-macos
cd qbittorrent-nox-macos
LOCAL_BUILD=1 BUILD_DIR="$HOME/nox-build" ./build.sh
./smoke-test.sh
```

The script downloads the sources, checks them and builds. The last line starts the new file once to see whether it works.
You'll find it at `out/qbittorrent-nox`.

Your file will differ a little from the released one, because the name of the build folder ends up inside it.
[BUILDING.md](BUILDING.md) explains how to get exactly the same file, and how releases are made.

## Licence

qBittorrent is free software under the GPL, and so is the file built here. Every release includes the complete source code.
[`LICENSES`](LICENSES/README.md) lists the licence of each part. The build scripts in this repository are under the
[MIT licence](LICENSE).

Found a security problem? [SECURITY.md](SECURITY.md) says how to report it privately.
