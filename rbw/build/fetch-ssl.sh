#!/usr/bin/env bash
# Fetch the pinned armhf libssl1.1 / libcrypto1.1 (OpenSSL 1.1.0l) from the
# Debian stretch security archive.
#
# .NET 6 dlopens libssl.so.1.1 / libcrypto.so.1.1 at startup; the Rainbow
# trusty-lamp chroot (Ubuntu 14.04) only ships OpenSSL 1.0. This Debian build
# requires at most GLIBC_2.17, so it runs on the chroot's glibc 2.19.
#
# Note: Debian stretch ships OpenSSL 1.1.0 while .NET 6 targets 1.1.1 on newer
# distros; .NET 6 only requires the 1.1 ABI (SONAME libssl.so.1.1) and works
# with 1.1.0 for the TLS features Jellyfin uses. Verified on-device.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_DIR="${SSL_CACHE_DIR:-$ROOT/build/work/ssl}"
FILE="libssl1.1_1.1.0l-1~deb9u6_armhf.deb"
URL="https://archive.debian.org/debian-security/pool/updates/main/o/openssl/${FILE}"
EXPECTED_SHA256="14f5463a2944b2d4f98bcebd94bf64018cd657e783e4254532e063a5d1f1ce1a"
OUT="$CACHE_DIR/$FILE"

if [[ -f "$OUT" ]] && sha256sum "$OUT" | grep -qi "^${EXPECTED_SHA256}"; then
  echo "libssl1.1 cached: $OUT"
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
echo "libssl1.1 ready: $OUT"
