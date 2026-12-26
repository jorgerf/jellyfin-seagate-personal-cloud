# AGENTS.md

Guidance for coding agents working in this repository.

## Project

Unofficial, experimental port of Jellyfin 10.8.13 to the Seagate Personal
Cloud (Marvell Armada 370, ARMv7). The deliverable is a Rainbow `.rbw` app
package (`com.jorgerf.jellyfin`) bundling the official `linux-armhf` portable
Jellyfin build (self-contained .NET 6 runtime + web UI), a fully static
ffmpeg/ffprobe build and armhf libssl/libcrypto 1.1.

This is a packaging/adaptation layer, not a fork of Jellyfin. Upstream pins are
documented in `docs/UPSTREAM.md`.

## Target device

- Seagate Personal Cloud, Marvell Armada 370, `armv7l` (ARMv7 hard-float).
- Kernel 3.10.72; host userspace glibc 2.15, BusyBox, initng (no systemd).
- Rainbow runs the app in a chroot over the `trusty-lamp` rootfs (glibc 2.19).
- Available on the device: `bash`, `lighttpd`, `sqlite3`, `curl`, `wget`,
  `cron`, `netstat`, `nslookup` (no `dig`).
- Test device access (e.g. NAS root shell) is environment-specific and not
  part of this repository. On the NAS, app data lives under
  `/media/internal_1/rainbow/` (`jellyfin-<hash>` and `jellyfin-<hash>.data`).
- Single-bay unit: 256 MB RAM, one CPU core. No hardware transcoding. The port
  is **direct-play only**; keep the .NET GC capped (`rc.local` sets
  `DOTNET_GCHeapHardLimit` and workstation GC).

Do not assume a standard Debian/Jellyfin layout: the device is EOL and runs
proprietary embedded Linux. If Rainbow behavior is not verified, say so
instead of inventing it.

## Why Jellyfin 10.8.13

Jellyfin dropped official `linux-armhf` binaries after 10.8.13 (10.9+ publish
only amd64/arm64). The 10.8.13 armhf archive is self-contained (bundles .NET 6,
so no system dotnet needed) and its ELF requirements (GLIBC <= 2.17, kernel
>= 3.2) fit the trusty chroot (glibc 2.19) and the NAS kernel (3.10.72). Do
not "upgrade" to a newer Jellyfin unless official armhf builds reappear.

## Repository layout

- `rbw/content/` - files extracted into the chroot (`/etc/rc.local`,
  `/opt/jellyfin/share/network.xml`).
- `rbw/scripts/` - RBW lifecycle scripts (`post-install`, `pre-remove`).
- `rbw/build/` - `.rbw` builder, SHA256-pinned upstream fetchers and the
  official icon generator.
- `rbw/test/` - local tests (run on Linux).
- `docs/` - device, packaging and upstream notes.
- `build/work/` - cached upstream artifacts (gitignored).

Packaged files map to the chroot root: `rbw/content/etc/...` -> `/etc/...`.
Inside the chroot: `/data/jellyfin` is persistent app data (config, database,
cache, logs), `/opt/jellyfin/bin/jellyfin` is the app installation and
`/opt/jellyfin/lib` holds the bundled libssl/libcrypto 1.1.

## Build and test

Build on Linux (e.g. WSL2 Ubuntu or any Linux box):

```bash
bash rbw/build/build-rbw.sh
```

Output: `jellyfin-seagate-personal-cloud-<version>-armv7.rbw` in the repo root.
Override with `OUT_DIR=/path bash rbw/build/build-rbw.sh`. `.rbw` files are
artifacts: never commit them.

Local test:

```bash
bash rbw/test/test-pre-remove.sh
```

It runs the real `pre-remove` in a minimal busybox chroot and asserts that no
data/config is left behind (needs Linux user namespaces and busybox).

On-device verification after installing through "My Apps":

```sh
netstat -lnptu 2>/dev/null | grep ':8097 '
ps | grep jellyfin | grep -v grep
curl -s http://127.0.0.1:8097/web/ | head
```

Web UI: `http://<NAS_IP>:8097/` (initial setup wizard on first launch).

## Commit conventions

Use [Conventional Commits](https://www.conventionalcommits.org/): `type`,
optional scope, short imperative subject. Use the body for *why* and relevant
details.

Types: `feat`, `fix`, `docs`, `build`, `chore`, `refactor`, `test`, `ci`.
Scopes used here: `rbw`, `install`, `server`, `web`, `ffmpeg`, `ssl`,
`uninstall`, `icons`, `docs`, `repo`.

Examples:

```
feat(rbw): make installer self-contained
fix(ssl): pin libssl1.1 deb and copy engines dir
docs: add AGENTS.md with project conventions
```

Mark breaking changes with `!` (`feat(rbw)!: ...`) and a
`BREAKING CHANGE:` footer.

## Branches, releases and versioning

- `main` is the trunk; use short-lived branches for risky work.
- Version scheme: `<upstream Jellyfin>.<port revision>` (e.g. `10.8.13.1`) in
  `rbw/package.json`. Bump only the last number for packaging changes; bump
  the prefix only together with the Jellyfin pin in
  `rbw/build/fetch-jellyfin.sh` (the builder refuses mismatches).
- Tag tested releases `v<version>` and attach the `.rbw` to the GitHub release
  instead of committing it.

## Invariants

- Web UI listens on port 8097 (`network_ports.WEB_UI` in `rbw/package.json`,
  `network.xml` seeded to `/data/jellyfin/config`).
- Jellyfin must be started with `--datadir/--configdir/--cachedir` under
  `/data/jellyfin` so nothing persistent lands in the `.rw` layer.
- `LD_LIBRARY_PATH` must include `/opt/jellyfin/lib` (bundled libssl 1.1 for
  .NET 6); the trusty rootfs only ships OpenSSL 1.0.
- ffmpeg/ffprobe must stay fully static builds (kernel 3.10 + glibc 2.19
  constraints); do not swap in a dynamically linked armhf build.
- `pre-remove` must stop jellyfin and remove everything persistent
  (`/data/jellyfin`, `/etc/jellyfin`).
- Do not commit `.rbw`, upstream tarballs, build caches, secrets, keys or
  private NAS configuration.
- Uninstalling deletes the media database, metadata, cache and config: back up
  before testing.

## Agent workflow

- Analyze before changing. For destructive or history-rewriting operations,
  explain the plan and ask first.
- Update code, docs, changelog and version together.
- Keep the repo path exactly `jellyfin-seagate-personal-cloud`; a typo creates
  a spurious directory.
- Build and test on a Linux environment (e.g. WSL2 Ubuntu or any Linux box);
  the builder uses bash, curl, tar and python3. On Windows, drive everything
  through WSL: nested quoting in `wsl.exe -e bash -lc "..."` breaks, so write
  `.sh`/`.py` files and run them instead.
- Never include environment-specific details (private IPs, local paths, NAS
  credentials) in the repository; keep those in your private notes.
