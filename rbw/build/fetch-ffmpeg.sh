#!/usr/bin/env bash
# Fetch the pinned fully-static ffmpeg/ffprobe armhf build (7.0.2) from
# johnvansickle.com/ffmpeg. Jellyfin needs ffmpeg/ffprobe for media probing
# (ffprobe) and remuxing/playback; the official Jellyfin armhf archive does
# NOT bundle them.
#
# Statically linked (no NEEDED libs, no GLIBC_ symbols), "for GNU/Linux 3.2.0":
# runs on the NAS kernel 3.10.72 and inside the trusty chroot as-is.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_DIR="${FFMPEG_CACHE_DIR:-$ROOT/build/work/ffmpeg}"
FILE="ffmpeg-release-armhf-static.tar.xz"
URL="https://johnvansickle.com/ffmpeg/releases/${FILE}"
EXPECTED_SHA256="7d41f558cb1f3395b313f8ceabed78b3731c79a0962abf405ebb5cd393e93991"
OUT="$CACHE_DIR/$FILE"

if [[ -f "$OUT" ]] && sha256sum "$OUT" | grep -qi "^${EXPECTED_SHA256}"; then
  echo "ffmpeg cached: $OUT"
  exit 0
fi

mkdir -p "$CACHE_DIR"
echo "==> Downloading $URL"
if command -v curl >/dev/null 2>&1; then
  curl -fL --retry 3 -o "$OUT" "$URL"
else
  wget -q -O "$OUT" "$URL"
fi

ACTUAL="$(sha256sum "$OUT" | awk '{print $1}')"
if [[ "$ACTUAL" != "$EXPECTED_SHA256" ]]; then
  echo "SHA256 mismatch for $FILE (expected $EXPECTED_SHA256, got $ACTUAL)" >&2
  exit 1
fi

echo "Verified SHA256: $ACTUAL"
echo "ffmpeg ready: $OUT"
