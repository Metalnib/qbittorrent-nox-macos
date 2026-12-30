# Licences of the parts inside the released binary

The binary is a combined work distributed under the GNU GPL (qBittorrent is GPL-2.0-or-later with an OpenSSL linking
exception; see `qBittorrent/COPYING`). `./licenses.sh` fills the folders below from the pinned sources.

| Part | Licence | Texts |
|---|---|---|
| qBittorrent | GPL-2.0-or-later, with an OpenSSL exception | `qBittorrent/COPYING*` |
| Lua and LuaBridge (inside qBittorrent) | MIT | `qBittorrent/Lua.txt`, `qBittorrent/LuaBridge.txt` |
| expected (inside qBittorrent) | BSL-1.0 | `qBittorrent/expected.txt`, `Boost/LICENSE_1_0.txt` |
| Web UI libraries (inside qBittorrent) | MIT | `qBittorrent/WebUI-libraries.txt` |
| libtorrent | BSD-3-Clause | `libtorrent/LICENSE` |
| ed25519 (inside libtorrent) | zlib | `libtorrent/LICENSE.ed25519` |
| try_signal | BSD-3-Clause | `libtorrent/LICENSE.try_signal` |
| OpenSSL | Apache-2.0 | `OpenSSL/LICENSE.txt` |
| Boost | BSL-1.0 | `Boost/LICENSE_1_0.txt` |
| Qt (qtbase) | used under the GPL | `Qt/LICENSES/` |
| Code bundled in Qt (PCRE2, SQLite, double-conversion, TinyCBOR and more) | various, permissive | `Qt/**/qt_attribution.json` and the licence files beside them |

The Qt folder holds every notice in the qtbase source, including some for parts this build leaves out.

The Qt Linguist tools (qttools) are used while building and are not part of the binary; their licences are inside their
source tarball in the source archive. The system zlib and Apple's frameworks come with macOS.
