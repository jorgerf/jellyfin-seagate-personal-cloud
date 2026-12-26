#!/usr/bin/env bash
# Fetch the pinned official Jellyfin 10.8.13 linux-armhf portable archive.
# Upstream: https://repo.jellyfin.org/archive/server/linux/stable/10.8.13/armhf/
# (last Jellyfin release line with official linux-armhf binaries; 10.9+ dropped
# armhf. Self-contained .NET 6 runtime + web UI included.)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_DIR="${JELLYFIN_CACHE_DIR:-$ROOT/build/work/jellyfin}"
JELLYFIN_VERSION="${JELLYFIN_VERSION:-10.8.13}"
FILE="jellyfin_${JELLYFIN_VERSION}_armhf.tar.gz"
URL="https://repo.jellyfin.org/archive/server/linux/stable/${JELLYFIN_VERSION}/armhf/${FILE}"
EXPECTED_SHA256="e46a47a664117b9bdd610a9986d4997889c6963f5c579c4c686df0cfabcb320d"
OUT="$CACHE_DIR/$FILE"

if [[ -f "$OUT" ]] && sha256sum "$OUT" | grep -qi "^${EXPECTED_SHA256}"; then
  echo "Jellyfin cached: $OUT"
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
echo "Jellyfin ready: $OUT"
