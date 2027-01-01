# qbittorrent-nox for the Mac

`qbittorrent-nox` is [qBittorrent](https://www.qbittorrent.org) without a window. It runs in the background, and you control
it from your web browser or from another app. The qBittorrent team doesn't offer it for the Mac, so this repository builds it
from their source code: one file, for Apple silicon Macs with macOS 14 or newer.

**This is not an official qBittorrent build, but it is their code, unchanged.** You don't have to believe me. You can check
it.

## It's qBittorrent's own code

There is no copy of qBittorrent here that I could have changed. Open [`src`](src) and click `qbittorrent`: you land in
qBittorrent's own repository, at the exact release this file is built from, now 5.3.2.

This is how that release becomes the file you download:

1. **The release must be qBittorrent's.** The build checks their team's signature with the key from
   [their download page](https://www.qbittorrent.org/download). If the signature is wrong, or a single file is different, it
   stops.
2. **GitHub builds it, not me.** It happens in public, on GitHub's machines, twice, and both files must be identical.
3. **GitHub records what it built.** The record ties the file to the exact code it was made from.
4. **I sign the code of each release** with a hardware key. Together with GitHub's record, that lets you tell a real file
   from a fake.

My [build script](build.sh) only chooses settings, such as leaving out the window. It doesn't patch anything, and you can
read it. **[Check all of this yourself](CHECKING.md)**: it takes a few minutes.

## Use it

Download `qbittorrent-nox` from the [releases page](https://github.com/Metalnib/qbittorrent-nox-macos/releases) and
[check it](CHECKING.md). Then open Terminal, go to the folder it's in (usually `cd ~/Downloads`), and run:

```sh
chmod +x qbittorrent-nox
xattr -c qbittorrent-nox
./qbittorrent-nox
```

The first two lines tell your Mac that this is a program and that you trust it.

Press Enter to get past the legal notice. qBittorrent then shows a web address, normally <http://localhost:8080>, and a
temporary password. Open the address, log in as `admin`, and choose your own password under Tools → Options → WebUI. Until you
do, you get a new temporary one at every start.

It runs until you press Control-C or close that Terminal window. Two more things are good to know:

- Other devices on your network can open that page too. To keep it to this Mac, set the IP address in the same options to
  `127.0.0.1`.
- If you also have the qBittorrent desktop app, quit it first. The two share their settings and torrents.

## More

- I make this for Vipera, the qBittorrent client I'm working on, but you can use it without Vipera.
- Is something wrong with this build? Please tell me here, not the qBittorrent team. For a security problem, see
  [SECURITY.md](SECURITY.md).
- You can also [build it yourself](BUILDING.md).
- qBittorrent is free software under the GPL, and so is this file. Every release includes the complete source code and the
  [licence of each part](LICENSES/README.md). My build scripts are under the [MIT licence](LICENSE).
