# Jellyfin for Seagate Personal Cloud (experimental port)

This repository is an **experimental, unofficial** packaging/porting effort to run **Jellyfin 10.8.13** on the **Seagate Personal Cloud** (Marvell Armada 370, ARMv7).

> Not supported by Jellyfin or Seagate. Use at your own risk. This NAS is EOL and its firmware is a proprietary embedded Linux.

## Target device (confirmed)

- Device: Seagate Personal Cloud (single-bay units ship 256 MB RAM; two-bay
  units usually 512 MB — the port is tuned for the smaller one)
- CPU: Marvell Armada 370, `armv7l` (ARMv7, 1 core)
- Kernel: `3.10.72` (2019 build)
- Userspace: host glibc `2.15`; Rainbow apps run in a chroot over `trusty-lamp` (Ubuntu 14.04, glibc 2.19)
- Init: `initng` (no systemd); Rainbow `.rbw` app packages (same as Plex)

## Key finding: Jellyfin 10.8.13 is the only usable official build

- Jellyfin **stopped publishing official `linux-armhf` server builds after 10.8.13** (Nov 2023). 10.9+ / 12.x publish only amd64/arm64.
- The official **10.8.13 linux-armhf portable archive** is self-contained: it bundles the **.NET 6 runtime** and the **web UI**, so nothing needs to be compiled for the device.
- ELF requirements verified: kernel >= 3.2 (NAS has 3.10.72), GLIBC <= 2.17 (chroot has 2.19). It fits.
- Two companions are bundled (SHA256-pinned, see `docs/UPSTREAM.md`):
  - **ffmpeg/ffprobe 7.0.2 fully static** (armhf) — the Jellyfin armhf archive ships no ffmpeg, and Jellyfin needs it for media probing.
  - **libssl/libcrypto 1.1** (armhf, OpenSSL 1.1.0l) — .NET 6 needs OpenSSL 1.1; the trusty rootfs only ships 1.0.

## What you get

- Web UI on **`http://<NAS_IP>:8097/`** (first-run wizard on first launch)
- Media libraries pointing at folders on the NAS user volumes (the package
  requests `user_data_access`)
- Persistent data under `/data/jellyfin` (survives restarts; removed on
  uninstall)

## Using existing media folders (e.g. from another media server)

Jellyfin can point its libraries at any existing media folder structure on
the NAS (Movies/, TV Shows/ with season/episode naming, Music/), including
folders already indexed by another media server such as Plex — both servers
can run side by side on the same folders. Watched state, resume points and
user profiles from other servers are **not** imported: Jellyfin builds its
own metadata from scratch (internet access is needed for artwork/metadata
providers).

## Performance: be realistic

- 256 MB RAM, one slow core: **startup ~1-2 minutes**, library scans are slow.
- **Direct play only.** The Armada 370 cannot transcode (no hardware encoder,
  CPU is far too weak). Clients must support the media format directly. Use
  text-based subtitles (SRT); burning-in subtitles requires transcoding and
  will fail.
- The .NET GC is capped (160 MB, workstation mode) to survive the memory
  budget; see `rbw/content/etc/rc.local`.

## Repository layout

- `docs/` packaging, upstream pins and status notes
- `rbw/` Seagate Personal Cloud `.rbw` app package skeleton + builder
- `build/work/` cached upstream artifacts (gitignored)

## Build the .rbw (Linux / WSL)

```bash
# on Linux (or WSL2 Ubuntu, or any Linux box) in this repo
bash rbw/build/build-rbw.sh
```

Output: `./jellyfin-seagate-personal-cloud-<version>-armv7.rbw`. Install via
the NAS App Manager (sideload, like any app). Detailed steps:
**`docs/RBW-PACKAGE.md`**.

Local cleanup test (no NAS needed): `bash rbw/test/test-pre-remove.sh`.

## Status

- Viability verified at ELF level (kernel/glibc/ABI) for all three bundled
  artifacts; RBW package v10.8.13.1 built.
- Pending: on-device install and playback verification (see `docs/STATUS.md`).

## Upstream source / why this is not a fork

This repo is an adaptation/packaging layer: it bundles official Jellyfin,
FFmpeg and OpenSSL artifacts without modifying them. See `docs/UPSTREAM.md`
for the exact pinned versions, checksums and licenses.

## Safety notes

- Back up before testing: uninstall removes the Jellyfin database/metadata.
- Your media files are never touched.
- Do not expose the Jellyfin UI to the internet.
- Prefer running Jellyfin on a supported device if you need transcoding; this
  port exists for users who specifically want it on this NAS.

## License

This project's original scripts/config/templates are MIT-licensed (see
`LICENSE`). Bundled upstream components keep their licenses (Jellyfin
GPL-2.0, FFmpeg GPLv3, OpenSSL Apache-2.0).
