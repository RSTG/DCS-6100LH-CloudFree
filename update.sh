#!/bin/sh
# Update only the local panel's fixed code files. Never flash partitions or replace secrets.
set -e
trap '' HUP
BASE=/mnt/mtd/local-panel
PATH=/bin:/sbin:/usr/bin:/usr/sbin:/mnt/mtd
export PATH LD_LIBRARY_PATH=/mnt/mtd/lib
FILES='panel index.html control.sh boot.sh osd.sh update.sh VERSION'
[ "$(id -u)" = 0 ] || { echo 'Root required'; exit 1; }
WORK=$(mktemp -d /tmp/panel-update.XXXXXX)
case "$WORK" in /tmp/panel-update.*) :;; *) exit 1;; esac
trap 'rm -rf "$WORK"' EXIT
restart_panel() {
    pid=$(cat /tmp/local-panel-services.pid 2>/dev/null || true)
    case "$pid" in ''|*[!0-9]*) :;; *)
        if [ -f /proc/$pid/cmdline ] && grep -q 'local-panel/control.sh' /proc/$pid/cmdline; then kill "$pid" 2>/dev/null || true; fi;;
    esac
    pids=$(pidof panel || true)
    [ -z "$pids" ] || kill $pids
    sleep 1
    "$BASE/panel" </dev/null >/tmp/local-panel.log 2>&1 &
    sh "$BASE/control.sh" services </dev/null >/tmp/local-panel-services.log 2>&1 &
}
if [ "$1" = --rollback ]; then
    [ -f "$BASE/rollback.tar.gz" ] || { echo 'No rollback copy'; exit 1; }
    # This archive was generated locally from the fixed file list below.
    tar -xzf "$BASE/rollback.tar.gz" -C "$WORK"
    for f in $FILES; do
        if [ -f "$WORK/$f" ]; then cp "$WORK/$f" "$BASE/$f.rollback-new"; mv "$BASE/$f.rollback-new" "$BASE/$f"; fi
    done
    chmod 700 "$BASE/panel" "$BASE/control.sh" "$BASE/boot.sh"
    sync
    restart_panel
    echo 'Previous panel restored; Wi-Fi, PIN and service settings preserved.'
    exit 0
fi
ARCHIVE=$1
[ -n "$ARCHIVE" ] && [ -f "$ARCHIVE" ] || { echo 'Usage: update.sh /tmp/panel-update.tar.gz OR --rollback'; exit 1; }
tar -tzf "$ARCHIVE" > "$WORK/members"
[ "$(wc -l < "$WORK/members")" -eq 8 ] || { echo 'Wrong package file count'; exit 1; }
[ "$(sort -u "$WORK/members" | wc -l)" -eq 8 ] || { echo 'Duplicate archive entry'; exit 1; }
while IFS= read -r entry; do
    case "$entry" in panel|index.html|control.sh|boot.sh|osd.sh|update.sh|VERSION|SHA256SUMS) :;;
        *) echo 'Unexpected archive path'; exit 1;;
    esac
done < "$WORK/members"
tar -tvzf "$ARCHIVE" | awk 'substr($0,1,1)!="-" {bad=1} END {exit bad}' || { echo 'Only regular files are accepted'; exit 1; }
mkdir "$WORK/new"
tar -xzf "$ARCHIVE" -C "$WORK/new"
for f in $FILES; do
    expected=$(awk -v name="$f" '$2==name {print $1}' "$WORK/new/SHA256SUMS")
    [ "${#expected}" -eq 64 ] || { echo 'Missing checksum'; exit 1; }
    case "$expected" in *[!0-9a-f]*) exit 1;; esac
    actual=$(openssl dgst -sha256 "$WORK/new/$f" | awk '{print $NF}')
    [ "$actual" = "$expected" ] || { echo "Checksum mismatch: $f"; exit 1; }
done
[ "$(dd if="$WORK/new/panel" bs=1 count=4 2>/dev/null | hexdump -v -e '1/1 "%02x"')" = 7f454c46 ] || { echo 'Not ELF'; exit 1; }
grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' "$WORK/new/VERSION" || { echo 'Invalid version'; exit 1; }
for f in control.sh boot.sh osd.sh update.sh; do sh -n "$WORK/new/$f"; done
set --
for f in $FILES; do [ ! -f "$BASE/$f" ] || set -- "$@" "$f"; done
tar -czf "$WORK/rollback.tar.gz" -C "$BASE" "$@"
cp "$WORK/rollback.tar.gz" "$BASE/rollback.tar.gz.new"
mv "$BASE/rollback.tar.gz.new" "$BASE/rollback.tar.gz"
for f in $FILES; do
    cp "$WORK/new/$f" "$BASE/$f.update-new"
    chmod 700 "$BASE/$f.update-new"
done
for f in $FILES; do mv "$BASE/$f.update-new" "$BASE/$f"; done
chmod 600 "$BASE/index.html" "$BASE/VERSION"
sync
restart_panel
printf 'Panel updated to '; cat "$BASE/VERSION"
echo 'Settings preserved. Rollback: sh /mnt/mtd/local-panel/update.sh --rollback'
