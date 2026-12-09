#!/bin/sh
set -e
trap '' HUP
BASE=/mnt/mtd/local-panel
BOOT=/mnt/mtd/boot.sh
BACKUP=/mnt/mtd/boot.sh.before-local-panel
ARCHIVE=${1:-/tmp/panel-install.tar.gz}
[ "$(id -u)" = 0 ] || { echo 'Root required'; exit 1; }
for path in /mnt/mtd/wpa_cli /mnt/mtd/aoni_ipc "$BOOT"; do
    [ -f "$path" ] || { echo 'Unsupported layout'; exit 1; }
done
[ ! -e "$BASE" ] && [ ! -e "$BACKUP" ] || { echo 'Existing install/backup; inspect manually'; exit 1; }
if grep -q 'local-wifi.sh\|local-panel' "$BOOT"; then
    echo 'Existing startup modification; merge manually'; exit 1
fi
[ -f "$ARCHIVE" ] || { echo 'Missing private archive'; exit 1; }
tar -tzf "$ARCHIVE" > /tmp/local-panel-members
# Accept only the nine fixed files; do not extract arbitrary archive paths.
[ "$(sort -u /tmp/local-panel-members | wc -l)" -eq 9 ] || { echo 'Duplicate/missing entry'; exit 1; }
tar -tvzf "$ARCHIVE" | awk 'substr($0,1,1)!="-" {bad=1} END {exit bad}' || { echo 'Only regular files accepted'; exit 1; }
count=0
while IFS= read -r entry; do
    case "$entry" in
        local-panel/panel|local-panel/index.html|local-panel/control.sh|local-panel/boot.sh|local-panel/osd.sh|local-panel/update.sh|local-panel/VERSION|local-panel/auth|local-panel/wifi.env) count=$((count + 1));;
        *) echo 'Unexpected archive entry'; exit 1;;
    esac
done < /tmp/local-panel-members
[ "$count" = 9 ] || { echo 'Incomplete archive'; exit 1; }
tar -xzf "$ARCHIVE" -C /mnt/mtd
chmod 700 "$BASE" "$BASE/panel" "$BASE/control.sh" "$BASE/boot.sh" "$BASE/osd.sh" "$BASE/update.sh"
chmod 600 "$BASE/auth" "$BASE/wifi.env" "$BASE/index.html"
sh -n "$BASE/control.sh"
sh -n "$BASE/boot.sh"
sh -n "$BASE/osd.sh"
sh -n "$BASE/update.sh"
cp -p "$BOOT" "$BACKUP"
(echo '/bin/sh /mnt/mtd/local-panel/boot.sh'; cat "$BACKUP") > /tmp/local-panel-boot.new
sh -n /tmp/local-panel-boot.new
cp /tmp/local-panel-boot.new "$BOOT"
sync
# Preserve the currently working Wi-Fi during installation. Apply it on next boot.
"$BASE/panel" </dev/null >/tmp/local-panel.log 2>&1 &
echo 'Panel installed on port 8081. Verify login, then test reboot via UART.'
