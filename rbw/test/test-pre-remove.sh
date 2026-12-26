#!/usr/bin/env bash
# Verifies that rbw/scripts/pre-remove leaves no data/config behind.
# Builds a minimal busybox chroot and runs the real script inside it.
# Requirements: Linux with user namespaces (unshare), chroot and busybox.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BASE="$(mktemp -d /tmp/jellyfin-pre-remove-test.XXXXXX)"
ROOT="$BASE/root"
trap 'rm -rf "$BASE"' EXIT

for cmd in busybox unshare chroot; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "missing required command: $cmd" >&2; exit 1; }
done

mkdir -p "$ROOT"/bin "$ROOT"/lib "$ROOT"/lib64 "$ROOT"/proc "$ROOT"/dev "$ROOT"/run \
         "$ROOT"/etc/jellyfin \
         "$ROOT"/data/jellyfin/config \
         "$ROOT"/data/jellyfin/data \
         "$ROOT"/data/jellyfin/cache \
         "$ROOT"/data/jellyfin/var/log \
         "$ROOT"/data/jellyfin/var/run \
         "$ROOT"/scripts

cp "$(command -v busybox)" "$ROOT/bin/busybox"
# A regular file is enough: the chroot only redirects output to /dev/null.
touch "$ROOT/dev/null"
ldd "$(command -v busybox)" 2>/dev/null | grep -o '/[^ ]*' | while read -r lib; do
  mkdir -p "$ROOT$(dirname "$lib")"
  cp -L "$lib" "$ROOT$lib"
done || true
for applet in sh ls cat rm mkdir sleep kill ps touch chmod echo grep find seq; do
  ln -sf busybox "$ROOT/bin/$applet"
done

cp "$REPO/rbw/scripts/pre-remove" "$ROOT/scripts/pre-remove"

# Stub of /etc/rc.local: the real one re-creates its directories even on stop.
cat > "$ROOT/etc/rc.local" <<'EOF'
#!/bin/sh
echo "rc.local $1" >> /data/jellyfin/var/log/app.log
mkdir -p /data/jellyfin/config /data/jellyfin/data /data/jellyfin/cache /data/jellyfin/var/run /data/jellyfin/var/log /etc/jellyfin
exit 0
EOF
chmod +x "$ROOT/etc/rc.local"

# Representative runtime artifacts
touch "$ROOT/data/jellyfin/config/network.xml" \
      "$ROOT/data/jellyfin/config/system.xml" \
      "$ROOT/data/jellyfin/data/jellyfin.db" \
      "$ROOT/data/jellyfin/data/library.db" \
      "$ROOT/data/jellyfin/cache/tmp1" \
      "$ROOT/data/jellyfin/var/log/app.log" \
      "$ROOT/data/jellyfin/var/log/jellyfin-stdout.log" \
      "$ROOT/data/jellyfin/var/log/log_20261226.log" \
      "$ROOT/data/jellyfin/var/run/jellyfin.pid" \
      "$ROOT/etc/jellyfin/network.xml" \
      "$ROOT/etc/jellyfin/leftover-config"

unshare -rm chroot "$ROOT" /bin/sh /scripts/pre-remove

LEFTOVERS="$(find "$ROOT/data/jellyfin" "$ROOT/etc/jellyfin" "$ROOT/run" -mindepth 1 2>/dev/null || true)"
if [ -n "$LEFTOVERS" ]; then
  echo "FAIL: pre-remove left files behind:" >&2
  echo "$LEFTOVERS" >&2
  exit 1
fi
echo "PASS: pre-remove leaves no data/config behind"
