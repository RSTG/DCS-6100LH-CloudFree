#!/bin/sh
# Compatibility-gated changes to OSD data flags, not executable code or flash.
BASE=/mnt/mtd/local-panel
APP=/mnt/mtd/aoni_ipc
EXPECTED=ade6f9cbea0191e3190755053f4f020c
supported() {
    [ "$(md5sum "$APP" 2>/dev/null | cut -d ' ' -f 1)" = "$EXPECTED" ]
}
if [ "$1" = supported ]; then supported; exit $?; fi
supported || { echo 'Unsupported aoni_ipc version'; exit 1; }
LOGO=1
TIME=1
[ ! -f "$BASE/osd.env" ] || . "$BASE/osd.env"
case "$LOGO:$TIME" in 0:0|0:1|1:0|1:1) :;; *) exit 1;; esac
pid=$(pidof aoni_ipc)
case "$pid" in ''|*[!0-9]*) exit 1;; esac
mem=/proc/$pid/mem
printf '\000\000\000\000' > /tmp/local-panel-flag0
printf '\001\000\000\000' > /tmp/local-panel-flag1
# pvideo_osd_status: date flag +0, time flag +8, logo flag +56.
# Exact offsets are valid only for the verified application hash above.
dd if=/tmp/local-panel-flag"$TIME" of="$mem" bs=4 seek=1442362 count=1 conv=notrunc 2>/dev/null || exit 1
dd if=/tmp/local-panel-flag"$TIME" of="$mem" bs=4 seek=1442364 count=1 conv=notrunc 2>/dev/null || exit 1
dd if=/tmp/local-panel-flag"$LOGO" of="$mem" bs=4 seek=1442376 count=1 conv=notrunc 2>/dev/null || exit 1
