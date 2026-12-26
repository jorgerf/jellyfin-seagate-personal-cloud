# Seagate Personal Cloud RBW package (Jellyfin)

This repo produces a `.rbw` app package for Seagate Personal Cloud (the same
package format used by apps like Plex for this device).

## What the package does

- Installs an app named **Jellyfin** (`com.jorgerf.jellyfin`).
- Provides a start/stop script at `/etc/rc.local` inside the app chroot.
- Runs the official **Jellyfin 10.8.13** linux-armhf portable build (bundles
  the .NET 6 runtime and the web UI — no system dotnet needed).
- Bundles a **fully static ffmpeg 7.0.2 / ffprobe** (armhf) for media probing,
  since the Jellyfin armhf archive does not include them.
- Bundles **armhf libssl/libcrypto 1.1** (OpenSSL 1.1.0l, Debian stretch) in
  `/opt/jellyfin/lib`; .NET 6 needs OpenSSL 1.1 and the trusty rootfs only
  ships 1.0. Exposed via `LD_LIBRARY_PATH` in `/etc/rc.local`.
- Uses `/data/jellyfin` for all persistent data (config, database, cache,
  logs) via `--datadir/--configdir/--cachedir`.
- Exposes the web UI port **8097** as `WEB_UI`.
- `user_data_access: true` so media folders on the NAS user volume can be
  added to libraries.

## Build the .rbw (Linux)

```bash
cd /path/to/jellyfin-seagate-personal-cloud
bash rbw/build/build-rbw.sh
```

## Version scheme

The port version embeds the upstream Jellyfin version:
`<Jellyfin upstream>.<port revision>` — e.g. `10.8.13.1` means Jellyfin
`10.8.13`, first revision of this port. Bump only the last number for
packaging fixes; bump the whole prefix only when the Jellyfin pin changes
(and update `rbw/build/fetch-jellyfin.sh` in the same commit). The builder
enforces this and fails on a mismatch.

Output: `./jellyfin-seagate-personal-cloud-<version>-armv7.rbw` (same folder
where the command runs). Use `OUT_DIR=/path bash rbw/build/build-rbw.sh` for
another destination.

The builder downloads and SHA256-verifies the three pinned upstream
artifacts (see `docs/UPSTREAM.md`) and generates the app icons from the
official Jellyfin artwork (`rbw/build/fetch-official-icons.py`, run once).

## Install on the NAS

1. Build the RBW on Linux (any Linux box or WSL2 Ubuntu).
2. Open the Seagate Personal Cloud web manager UI.
3. Go to **App Manager** -> install app manually / from file (sideload).
4. Upload `jellyfin-seagate-personal-cloud-<version>-armv7.rbw`.

### Phase 2 — Verify it is running (via chroot, from a root shell)

```sh
APP=/media/internal_1/rainbow/jellyfin-<hash>
DATA=/media/internal_1/rainbow/jellyfin-<hash>.data
chroot "$APP" /etc/rc.local start
chroot "$APP" /bin/bash -c 'ps | grep jellyfin | grep -v grep'
cat "$DATA/jellyfin/var/log/app.log"
tail -n 40 "$DATA/jellyfin/var/log/jellyfin-stdout.log"
netstat -lnptu 2>/dev/null | grep ':8097 '
```

### Phase 3 — Use it

From your PC: `http://<NAS_IP>:8097/` — the Jellyfin first-run wizard appears
(create admin user, add libraries). Library folders can point at the media on
the NAS volumes (e.g. folders already indexed by another media server such
as Plex).

### Rollback / uninstall

- In the NAS App Manager, stop/remove the Jellyfin app (like any other app).
- Uninstall removes the whole `/data/jellyfin` and `/etc/jellyfin` trees
  (media database, metadata, cache, config — see `scripts/pre-remove`). Your
  media files are untouched, but back up before testing anyway.
- Local cleanup logic can be verified without a NAS:
  `bash rbw/test/test-pre-remove.sh`.

## How Rainbow installs a package (important)

Rainbow does **not** run your app directly on the host root. It creates a
directory per app (e.g. `/media/internal_1/rainbow/jellyfin-<hash>`), mounts
`/proc`, `/sys`, `/dev/pts`, `/sys/fs/cgroup` and `<app>.data` on `/data`, and
extracts the **root filesystem of the dependencies listed in `depends`** into
the app's `.rw` layer. Then it runs inside a **chroot**:

1. `/bin/sh -e /scripts/pre-install`
2. `/etc/rc.local start` (or `stop`)
3. `/bin/sh -e /scripts/post-install`, etc.

Therefore `depends` **must include a base rootfs package** providing `/bin/sh`,
`/bin/bash`, libc, etc. The known-good combination on this NAS (from the Plex
and Pi-hole packages) is:

```json
"depends": [
  "com.ubuntu.trusty-lamp-1.0",
  "com.nasos.unicorn_api-7.0.0"
]
```

`com.ubuntu.trusty-lamp-1.0` provides `/bin/sh`, `/bin/bash`, glibc 2.19 and
libfontconfig; `com.nasos.unicorn_api-7.0.0` provides the NAS API. Without
them installation fails with `chroot: can't execute '/bin/sh': No such file or
directory` and `INSTALL_ERROR`.

## Performance expectations (be realistic)

- 256 MB RAM, 1 CPU core (Armada 370): startup takes ~1-2 minutes; library
  scans are slow; avoid huge libraries in one pass.
- **Direct play only**. No transcoding, ever: the CPU cannot do it. Clients
  (Smart TV, Android, desktop) must support the media codecs/formats
  directly. Subtitles that require burning-in also require transcoding: use
  external, text-based subtitles (SRT) instead.
- The GC is capped (`DOTNET_GCHeapHardLimit` 160 MB, workstation GC) in
  `/etc/rc.local` to survive the 256 MB budget. If scans OOM, lower the cap
  or split libraries.

## Package format

Observed structure (same as the Plex RBW):
- outer tar: `content.tar.gz`, `package.json`, `package-extra.json`,
  `resources/`, `scripts/`, `version`
- `content.tar.gz` contains the filesystem payload (`opt/`, `etc/rc.local`)
- `package.json` contains metadata, ports, `startup_mode`, and the SHA1
  checksum of `content.tar.gz`

This repo reproduces that structure for Jellyfin.
