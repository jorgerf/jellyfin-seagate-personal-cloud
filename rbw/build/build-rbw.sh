#!/usr/bin/env bash
set -euo pipefail

# Builds a Seagate Personal Cloud .rbw package for Jellyfin 10.8.13.
# Bundles the official linux-armhf portable archive (self-contained .NET 6
# runtime + web UI), fully static ffmpeg/ffprobe (armhf) and armhf libssl 1.1
# (required by .NET 6 on the trusty chroot).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RBW_DIR="$ROOT/rbw"
# By default, write the final .rbw to the repository root (same directory as
# this repo), not to build/out. Override with: OUT_DIR=/some/path bash rbw/build/build-rbw.sh
OUT_DIR="${OUT_DIR:-$ROOT}"

# Build staging on a native Linux filesystem (not a Windows drive mount such
# as /mnt/c) so file permissions and ownership are real.
STAGE_BASE="${STAGE_BASE:-$HOME/.cache/jellyfin-seagate-personal-cloud-build}"
STAGE_DIR="$STAGE_BASE/rbw-stage"
CONTENT_TMP="$STAGE_BASE/content"
FETCH_TMP="$STAGE_BASE/fetch"

VERSION="$(python3 -c "import json; print(json.load(open('$RBW_DIR/package.json'))['version'])")"
ARCH="$(python3 -c "import json; print(json.load(open('$RBW_DIR/package.json'))['architecture'])")"
NAME="jellyfin-seagate-personal-cloud-${VERSION}-${ARCH}.rbw"

# Version scheme: <Jellyfin upstream>.<port revision>, e.g. 10.8.13.1.
# The builder refuses to run if the package version does not match the pinned
# Jellyfin version, so the two can never drift apart.
JELLYFIN_VERSION="${JELLYFIN_VERSION:-10.8.13}"
if ! echo "$VERSION" | grep -qE "^${JELLYFIN_VERSION//./\\.}\.[0-9]+$"; then
  echo "Version mismatch: rbw/package.json version '$VERSION' must be '${JELLYFIN_VERSION}.<port-revision>' (Jellyfin pin: ${JELLYFIN_VERSION})." >&2
  echo "Bump the port revision in rbw/package.json, not the Jellyfin version." >&2
  exit 1
fi

# Fetch/cached pinned upstream artifacts (SHA256-verified)
bash "$RBW_DIR/build/fetch-jellyfin.sh"
bash "$RBW_DIR/build/fetch-ffmpeg.sh"
bash "$RBW_DIR/build/fetch-ssl.sh"

rm -rf "$STAGE_BASE"
mkdir -p "$STAGE_DIR" "$OUT_DIR" "$CONTENT_TMP" "$FETCH_TMP"

JELLYFIN_CACHE="${JELLYFIN_CACHE_DIR:-$ROOT/build/work/jellyfin}"
FFMPEG_CACHE="${FFMPEG_CACHE_DIR:-$ROOT/build/work/ffmpeg}"
SSL_CACHE="${SSL_CACHE_DIR:-$ROOT/build/work/ssl}"

# --- Extract upstream artifacts -------------------------------------------------
# Jellyfin portable archive: extracts to jellyfin_<version>/
tar -xzf "$JELLYFIN_CACHE/jellyfin_10.8.13_armhf.tar.gz" -C "$FETCH_TMP"
JF_DIR="$FETCH_TMP/jellyfin_10.8.13"
[ -d "$JF_DIR" ] || { echo "Unexpected Jellyfin archive layout" >&2; exit 1; }

# ffmpeg static archive: extracts to ffmpeg-<ver>-armhf-static/
tar -xJf "$FFMPEG_CACHE/ffmpeg-release-armhf-static.tar.xz" -C "$FETCH_TMP"
FF_DIR="$(find "$FETCH_TMP" -mindepth 1 -maxdepth 1 -type d -name 'ffmpeg-*-armhf-static' | head -1)"
[ -n "$FF_DIR" ] || { echo "Unexpected ffmpeg archive layout" >&2; exit 1; }

# libssl1.1 deb: extracts to usr/lib/arm-linux-gnueabihf/
dpkg-deb -x "$SSL_CACHE/libssl1.1_1.1.0l-1~deb9u6_armhf.deb" "$FETCH_TMP/ssl"
SSL_DIR="$FETCH_TMP/ssl/usr/lib/arm-linux-gnueabihf"
[ -f "$SSL_DIR/libssl.so.1.1" ] || { echo "Unexpected libssl1.1 layout" >&2; exit 1; }

# --- Assemble content.tar.gz ----------------------------------------------------
cp -a "$RBW_DIR/content/." "$CONTENT_TMP/"

# App installation: /opt/jellyfin/{bin,share}
mkdir -p "$CONTENT_TMP/opt/jellyfin/bin" "$CONTENT_TMP/opt/jellyfin/lib" "$CONTENT_TMP/opt/jellyfin/share"

# Jellyfin portable build (server DLLs, self-contained .NET runtime, web UI)
cp -a "$JF_DIR" "$CONTENT_TMP/opt/jellyfin/bin/jellyfin"
chmod 755 "$CONTENT_TMP/opt/jellyfin/bin/jellyfin/jellyfin"

# ffmpeg/ffprobe (fully static): Jellyfin expects them next to the server
cp "$FF_DIR/ffmpeg" "$FF_DIR/ffprobe" "$CONTENT_TMP/opt/jellyfin/bin/jellyfin/"

# libssl/libcrypto 1.1 for .NET 6 (dlopened at runtime; not on the trusty rootfs)
cp "$SSL_DIR/libssl.so.1.1" "$SSL_DIR/libcrypto.so.1.1" "$CONTENT_TMP/opt/jellyfin/lib/"

# Default network.xml (web UI on 8097) seeded by post-install/rc.local
cp "$RBW_DIR/content/opt/jellyfin/share/network.xml" "$CONTENT_TMP/opt/jellyfin/share/network.xml"

# Normalize permissions/ownership to match the Plex RBW layout (root/root, 755 dirs, 644 files)
find "$CONTENT_TMP" -type d -exec chmod 755 {} +
find "$CONTENT_TMP" -type f -exec chmod 644 {} +
chmod 755 "$CONTENT_TMP/etc/rc.local" \
          "$CONTENT_TMP/opt/jellyfin/bin/jellyfin/jellyfin" \
          "$CONTENT_TMP/opt/jellyfin/bin/jellyfin/ffmpeg" \
          "$CONTENT_TMP/opt/jellyfin/bin/jellyfin/ffprobe" \
          "$CONTENT_TMP/opt/jellyfin/bin/jellyfin/createdump"

tar --owner=0 --group=0 --numeric-owner -C "$CONTENT_TMP" -czf "$STAGE_DIR/content.tar.gz" .

# --- Package metadata ------------------------------------------------------------
cp "$RBW_DIR/package-extra.json" "$STAGE_DIR/package-extra.json"
cp "$RBW_DIR/version" "$STAGE_DIR/version"
cp -a "$RBW_DIR/resources" "$STAGE_DIR/resources"
cp -a "$RBW_DIR/scripts" "$STAGE_DIR/scripts"

find "$STAGE_DIR/resources" "$STAGE_DIR/scripts" -type d -exec chmod 755 {} +
find "$STAGE_DIR/scripts" -type f -exec chmod 755 {} +
chmod 644 "$STAGE_DIR/package-extra.json" "$STAGE_DIR/version"

# Compute sha1 for content.tar.gz and render package.json
SHA1=$(sha1sum "$STAGE_DIR/content.tar.gz" | awk '{print $1}')
sed "s/__CONTENT_SHA1__/${SHA1}/g" "$RBW_DIR/package.json" > "$STAGE_DIR/package.json"
chmod 644 "$STAGE_DIR/package.json"

# Build rbw (outer tar), force root/root ownership
tar --owner=0 --group=0 --numeric-owner -C "$STAGE_DIR" -cf "$OUT_DIR/$NAME" \
  content.tar.gz package-extra.json package.json resources scripts version

echo "Built: $OUT_DIR/$NAME"
echo "SHA1(content.tar.gz)=$SHA1"
