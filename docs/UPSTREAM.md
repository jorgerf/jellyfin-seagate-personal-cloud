# Upstream sources (Jellyfin)

This project is **not a fork** of Jellyfin source code. It is a
packaging/adaptation layer (scripts, configs, build scaffolding) for running
the official Jellyfin server on Seagate Personal Cloud firmware.

## Why 10.8.13 and not newer?

- Jellyfin stopped publishing official `linux-armhf` server builds after
  **10.8.13** (Nov 2023). Releases 10.9+ and 12.x publish only `amd64`,
  `arm64` and `musl` variants.
- The 10.8.13 `linux-armhf` portable archive is **self-contained**: it bundles
  the .NET 6 runtime (`libcoreclr.so`, etc.), the web UI (`jellyfin-web`) and
  SkiaSharp for image processing, so nothing has to be compiled or installed
  on the target.
- ELF requirements verified with readelf against the Rainbow `trusty-lamp`
  chroot (glibc 2.19) and the NAS kernel (3.10.72):
  - `jellyfin` apphost: ELF32 ARM, interpreter `/lib/ld-linux-armhf.so.3`,
    "for GNU/Linux 3.2.0" -> OK on 3.10.72.
  - `libcoreclr.so`: max `GLIBC_2.12` -> OK on glibc 2.19.
  - `libSkiaSharp.so`: max `GLIBC_2.17` -> OK. Needs `libfontconfig.so.1`
    (present in the trusty-lamp rootfs; verify on first device test).
- Newer Jellyfin lines would require cross-compiling .NET 8/10 for ARMv7
  against glibc 2.19 — out of scope for this port. If Jellyfin ever resumes
  official armhf builds, bump the pin in `rbw/build/fetch-jellyfin.sh`.

## Upstream artifacts pinned by the current RBW (v10.8.13.1)

| Component | Upstream | Pinned version | SHA256 |
|---|---|---|---|
| Jellyfin server (linux-armhf portable, self-contained .NET 6 + web UI) | https://repo.jellyfin.org/archive/server/linux/stable/10.8.13/armhf/ | `10.8.13` (`jellyfin_10.8.13_armhf.tar.gz`) | `e46a47a664117b9bdd610a9986d4997889c6963f5c579c4c686df0cfabcb320d` |
| ffmpeg / ffprobe (fully static armhf) | https://johnvansickle.com/ffmpeg/releases/ffmpeg-release-armhf-static.tar.xz | ffmpeg `7.0.2` | `7d41f558cb1f3395b313f8ceabed78b3731c79a0962abf405ebb5cd393e93991` |
| libssl/libcrypto 1.1 (armhf, Debian stretch security) | https://archive.debian.org/debian-security/pool/updates/main/o/openssl/libssl1.1_1.1.0l-1~deb9u6_armhf.deb | OpenSSL `1.1.0l-1~deb9u6` | `14f5463a2944b2d4f98bcebd94bf64018cd657e783e4254532e063a5d1f1ce1a` |
| App icon | https://github.com/jellyfin/jellyfin-web/tree/v10.8.13 (`src/assets/img/icon-transparent.png`) | `v10.8.13` (SHA1 `c9d3c14ac402556986b87c1b3843bb5f82795a72`) | — |

### Why each extra artifact

- **ffmpeg/ffprobe**: Jellyfin 10.8.13 needs them for media probing and
  remux/playback; the official armhf archive does **not** bundle them. The
  johnvansickle build is fully static ("for GNU/Linux 3.2.0", no `NEEDED`
  libs, no `GLIBC_*` symbols), so it runs on kernel 3.10.72 / glibc 2.19 as-is.
  Jellyfin's optional `--ffdetect` is not used.
- **libssl 1.1**: .NET 6 `dlopen`s `libssl.so.1.1` / `libcrypto.so.1.1` at
  startup; the trusty rootfs (Ubuntu 14.04) only ships OpenSSL 1.0. The
  Debian stretch armhf build requires at most `GLIBC_2.17` (verified) and is
  copied to `/opt/jellyfin/lib`, exposed via `LD_LIBRARY_PATH` in
  `/etc/rc.local`.

## Licenses

- This repository's original scripts/templates: see `LICENSE` (MIT).
- Jellyfin upstream is GPL-2.0; the bundled portable archive keeps its
  license. Distributing the `.rbw` (which contains Jellyfin binaries) means
  distributing GPL-2.0 binaries: keep the upstream license notices, link the
  exact source pins (this file) and make corresponding source available via
  the upstream repositories/tags.
- FFmpeg (johnvansickle static builds) is GPLv3; OpenSSL is Apache-2.0.
  Corresponding sources: the pinned URLs above.
