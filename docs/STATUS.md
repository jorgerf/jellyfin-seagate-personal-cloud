# Status / next work

## What is done

- Confirmed target: Seagate Personal Cloud, ARMv7 (Marvell Armada 370), kernel
  3.10.72, host glibc 2.15, initng. Rainbow chroot over `trusty-lamp`
  (glibc 2.19), known-good `depends` from the Plex/Pi-hole packages.
- Viability spike completed (all ELF requirements verified with readelf):
  - **Jellyfin 10.8.13 linux-armhf** (official portable, self-contained .NET 6
    + web UI): launcher needs kernel >= 3.2 (NAS: 3.10.72 OK); `libcoreclr.so`
    max GLIBC 2.12, `libSkiaSharp.so` max GLIBC 2.17 — all fit the chroot
    glibc 2.19. Jellyfin dropped armhf builds after 10.8.13, so this is the
    newest usable official server.
  - **ffmpeg/ffprobe 7.0.2 fully static armhf** (johnvansickle): no dynamic
    deps at all; required because the Jellyfin armhf archive bundles no
    ffmpeg.
  - **libssl/libcrypto 1.1 armhf** (Debian stretch, OpenSSL 1.1.0l): max
    GLIBC 2.17; required because .NET 6 dlopens OpenSSL 1.1 and trusty only
    ships 1.0.
- RBW skeleton complete (`com.jorgerf.jellyfin`, v10.8.13.1 — version scheme
  `<upstream Jellyfin>.<port revision>`): `rc.local`
  start/stop with `--datadir/--configdir/--cachedir` under `/data/jellyfin`,
  GC capped for the 256 MB budget, `LD_LIBRARY_PATH` for the bundled OpenSSL,
  web UI on port 8097, `user_data_access: true`, `pre-remove` full cleanup,
  SHA256-pinned fetchers, icon generator from official artwork,
  `test-pre-remove.sh`.

## Next work

- Build the `.rbw` and **install on the NAS** (192.168.1.12) via App Manager
  sideload.
- On-device verification checklist (docs/RBW-PACKAGE.md Phase 2/3):
  - `jellyfin` process alive after `rc.local start` (allow 1-2 min startup).
  - `netstat -lnptu | grep :8097` listening.
  - Wizard reachable at `http://192.168.1.12:8097/`.
  - Watch `jellyfin-stdout.log` for OpenSSL/SkiaSharp/libfontconfig errors.
- Confirm `libfontconfig.so.1` resolves inside the chroot (trusty-lamp should
  ship it; if not, bundle it in `/opt/jellyfin/lib` too).
- Test playback in direct play from a real client (TV/desktop) with existing
  Plex media folders added as libraries.
- Watch memory during a library scan; adjust `DOTNET_GCHeapHardLimit` if OOM.

## Known risks

- 256 MB RAM is the hard constraint: big libraries and image-heavy metadata
  can exhaust memory during scans. Mitigations shipped: GC hard limit,
  workstation GC, no transcoding (direct play only).
- First startup is slow on this CPU; Rainbow might consider the app failed if
  the port is not up quickly — if that happens, restart the app once (the
  process keeps running regardless).
- Subtitle burn-in and any transcode will fail by design; use direct-play
  compatible media and SRT subtitles.
