# Security

## Reporting a problem

Report a problem with this recipe, its workflow or a released file privately: **Security → Report a vulnerability** on
this repository. Problems in qBittorrent, libtorrent, Qt, OpenSSL or Boost themselves belong to those projects. Only the
latest release is supported.

## How releases are protected

In the files of this repository:

- The workflow starts by hand or by a `v*` tag, never for a pull request.
- Jobs have no permissions by default. Only the `release` job may write and attest, and it runs only this repository's
  own scripts.
- The only actions used are GitHub's own `actions/*`, pinned by commit hash. There are no caches.
- A release needs a tag on `main` whose tag and commit carry the signature of the hardware key in
  `keys/allowed_signers`, made with the key's PIN and a touch.

The last check stops mistakes, not someone who controls the account: they could push a workflow without it. They cannot
make the key's signature, so the [README](README.md#check-your-download) checks the signature and the commit a file was built
from.

In the repository's settings, all of which must be in place before the first release, the first one before any run:

- The `release` environment requires the maintainer's approval, which administrators cannot bypass, and accepts only
  `v*` tags. A run that names a missing environment would create it without any protection.
- The default workflow token is read-only, only actions made by GitHub are allowed, and workflows from outside
  contributors wait for approval.
- `main` cannot be deleted or force-pushed and accepts only signed commits; `v*` tags cannot be moved or deleted. Nobody is
  exempt. GitHub accepts any signing key of the account here; only `verify.sh` asks for the hardware key.
- Releases are immutable once published.
- Private vulnerability reporting is on, so that the report button named above exists.

A bad release is withdrawn as described in [BUILDING.md](BUILDING.md#making-a-release).
