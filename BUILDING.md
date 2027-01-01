# Building and releasing

For people who want to build the file themselves or reproduce a release, and for me when I make one. The
[README](README.md) covers everyday use.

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

Your file will differ a little from the released one, because the name of the build folder ends up inside it. The next part
explains how to get exactly the same file.

## Get exactly the released file

Each release has a source archive with everything the build needs: these scripts, all the source code and all the
downloads. It builds without a network connection.

You need CMake, Ninja and the same Xcode as the release. `build-info.txt` in the release lists the versions. Building runs
scripts from the archive, so check it first [like the program itself](CHECKING.md), with the archive's
path in the second check.

OpenSSL and Qt store the folder they are built in, so the folder must be the same as on GitHub's machines. It takes an
administrator to create it:

```sh
tar -xzf qbittorrent-nox-5.3.2-1-source.tar.gz
cd qbittorrent-nox-5.3.2-1-source
sudo mkdir -p /Users/runner/work && sudo chown "$(id -un)" /Users/runner/work
./build.sh
shasum -a 256 out/qbittorrent-nox
sudo rmdir /Users/runner/work /Users/runner
```

The checksum should be the one in the release's `SHA256SUMS`.

## Build in a fork

Start the `build` workflow by hand under Actions. It builds twice, tests both files and compares them, and it publishes
nothing.

## Making a release

1. Update [`versions.env`](versions.env) and the two submodules. The place each checksum comes from is written above it.
   Then change the version, the release tag and the commit in `README.md` and `CHECKING.md`.
2. Try it on a Mac:
   `./verify.sh && ./licenses.sh && LOCAL_BUILD=1 BUILD_DIR="$HOME/nox-build" ./build.sh && ./smoke-test.sh`
3. Commit with the hardware key, push, and start the workflow by hand.
4. If that run is good, sign the tag on the same commit with `git tag -s v<version>-<number>` and push it. The key must ask
   for its PIN and a touch, so it has to be made with `ssh-keygen -t ed25519-sk -O verify-required`.
5. Approve the `release` job. It makes a draft. Download the draft's files, do the checks from
   [CHECKING.md](CHECKING.md), the second one on each file, and compare the program's checksum with the one in the workflow's
   log. A draft can still be changed, so do this right before publishing.
6. Publish it. The checksum for Vipera comes from the file checked in step 5, not from the release page.

If a release turns out bad, delete it and make a new one with the next number, such as `-2`. Never move or reuse a tag.

## Details for reviewers

- `build-info.txt` and the checksums that the two builds report come from jobs that also run the build scripts of Qt, Boost
  and the others. They are only as trustworthy as that code.
- `SHA256SUMS` shows whether a download was damaged. It proves nothing about where the file comes from.
- The signature check in [CHECKING.md](CHECKING.md) reads the key from this repository. Someone who controls the account
  could replace the key together with the signatures, so compare its fingerprint with one you got earlier or from somewhere
  else. Vipera's source will carry both the fingerprint and the checksum of the file it uses.
- qBittorrent itself puts `/opt/homebrew/bin` and `/usr/local/bin` first in its own `PATH` on a Mac, to find Python for
  search plugins, and it runs Lua plugins placed in the `plugins` folder of its profile.
