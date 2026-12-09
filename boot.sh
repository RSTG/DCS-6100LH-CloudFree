#!/bin/sh
/bin/sh /mnt/mtd/local-panel/control.sh boot
/bin/sh /mnt/mtd/local-panel/control.sh services </dev/null >/tmp/local-panel-services.log 2>&1 &
if ! pidof panel >/dev/null 2>&1; then
    /mnt/mtd/local-panel/panel </dev/null >/tmp/local-panel.log 2>&1 &
fi
