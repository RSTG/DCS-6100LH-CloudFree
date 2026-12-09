#!/bin/sh
BASE=/mnt/mtd/local-panel
PATH=/bin:/sbin:/usr/bin:/usr/sbin:/mnt/mtd
export PATH LD_LIBRARY_PATH=/mnt/mtd/lib
WPA=/mnt/mtd/wpa_cli

apply_wifi() {
    SSID_B64=
    PSK_B64=
    . "$1"
    ssid_hex=$(printf '%s' "$SSID_B64" | base64 -d | hexdump -v -e '1/1 "%02x"')
    [ -n "$ssid_hex" ] || return 1
    "$WPA" -i wlan0 disconnect >/dev/null 2>&1
    "$WPA" -i wlan0 set_network 0 ssid "$ssid_hex" | grep -q '^OK' || return 1
    if [ -n "$PSK_B64" ]; then
        pass=$(printf '%s' "$PSK_B64" | base64 -d)
        escaped=$(printf '%s' "$pass" | sed 's/\\/\\\\/g;s/"/\\"/g')
        "$WPA" -i wlan0 set_network 0 psk "\"$escaped\"" | grep -q '^OK' || return 1
        unset pass escaped
    fi
    "$WPA" -i wlan0 select_network 0 | grep -q '^OK'
}

apply_name() {
    [ -s "$BASE/hostname" ] || return 0
    name=$(cat "$BASE/hostname")
    case "$name" in ''|*[!a-zA-Z0-9-]*|-*|*-) return 1;; esac
    [ "${#name}" -le 63 ] || return 1
    hostname "$name" || return 1
    current=$(pidof udhcpc)
    [ -n "$current" ] || return 0
    for client in $current; do
        tr '\000' '\n' < /proc/$client/cmdline | grep -qx "hostname:$name" && return 0
    done
    mac=$(cat /sys/class/net/wlan0/address | tr -d ':')
    ip=$("$WPA" -i wlan0 status | sed -n 's/^ip_address=//p')
    kill $current
    sleep 1
    set -- -b -i wlan0 -n -s /usr/share/udhcpc/default.script -o -x "hostname:$name" -x "0x3d:01$mac" -V 'D-Link IP Camera' -x 0x37:0103060F1C333A3B
    [ -z "$ip" ] || set -- "$@" -r "$ip"
    udhcpc "$@" >/tmp/local-panel-dhcp.log 2>&1
}

case "$1" in
hostname)
    sleep 2
    apply_name
    ;;
reset-panel-credentials)
    [ "$(id -u)" = 0 ] || { echo 'Root required'; exit 1; }
    [ "$2" = --confirm ] || { echo 'Restore only initial panel credentials: control.sh reset-panel-credentials --confirm'; exit 1; }
    [ -s "$BASE/auth.factory" ] || { echo 'Initial panel credentials are missing. No settings changed.'; exit 1; }
    cp "$BASE/auth.factory" "$BASE/auth.next" || exit 1
    chmod 600 "$BASE/auth.next"
    mv "$BASE/auth.next" "$BASE/auth" || exit 1
    sync
    trap '' HUP
    pids=$(pidof panel || true)
    [ -z "$pids" ] || kill $pids
    sleep 1
    "$BASE/panel" </dev/null >/tmp/local-panel.log 2>&1 &
    echo 'Initial PANEL credentials restored. Wi-Fi, RTSP, root password and cloud isolation unchanged.'
    ;;
status)
    {
        "$WPA" -i wlan0 status 2>/dev/null | grep -E '^(ssid|ip_address|wpa_state|address)='
        printf 'HOSTNAME='; if [ -s "$BASE/hostname" ]; then cat "$BASE/hostname"; echo; else echo DCS-6100LH; fi
        printf 'TIME='; date '+%Y-%m-%d %H:%M:%S UTC'
        printf 'UPTIME='; cut -d ' ' -f 1 /proc/uptime
        if pidof da_adaptor sa rec >/dev/null 2>&1; then echo 'CLOUD=running'; else echo 'CLOUD=off'; fi
        LOGO=1; TIME=1
        [ ! -f "$BASE/osd.env" ] || . "$BASE/osd.env"
        echo "OSD_LOGO=$LOGO"
        echo "OSD_TIME=$TIME"
        if sh "$BASE/osd.sh" supported; then echo OSD_SUPPORTED=1; else echo OSD_SUPPORTED=0; fi
        ENABLED=0
        [ ! -f "$BASE/console.env" ] || . "$BASE/console.env"
        echo "TELNET_ENABLED=$ENABLED"
        if pidof telnetd >/dev/null 2>&1; then echo TELNET_RUNNING=1; else echo TELNET_RUNNING=0; fi
        printf 'VERSION='; cat "$BASE/VERSION" 2>/dev/null
        [ ! -f /tmp/local-panel-update-result ] || cat /tmp/local-panel-update-result
        if [ -d /tmp/local-panel-wifi.lock ]; then echo 'WIFI_RESULT=Trwa proba polaczenia...';
        elif [ -f /tmp/local-panel-wifi-result ]; then cat /tmp/local-panel-wifi-result; fi
    } > /tmp/local-panel-status
    ;;
update)
    echo 'UPDATE_RESULT=Trwa sprawdzanie paczki...' > /tmp/local-panel-update-result
    sleep 2
    if sh "$BASE/update.sh" /tmp/local-panel-upload.tar.gz > /tmp/local-panel-update.log 2>&1; then
        echo "UPDATE_RESULT=Aktualizacja zakonczona. Wersja $(cat "$BASE/VERSION"). Odswiez strone." > /tmp/local-panel-update-result
    else
        echo 'UPDATE_RESULT=Aktualizacja odrzucona lub nieudana. Dotychczasowy kod zachowany; szczegoly w konsoli.' > /tmp/local-panel-update-result
    fi
    rmdir /tmp/local-panel-update.lock
    ;;
console)
    ENABLED=0
    [ ! -f "$BASE/console.env" ] || . "$BASE/console.env"
    case "$ENABLED" in
        1) pidof telnetd >/dev/null 2>&1 || /etc/init.d/S50telnet start;;
        0) /etc/init.d/S50telnet stop;;
        *) exit 1;;
    esac
    ;;
osd)
    sh "$BASE/osd.sh" apply
    ;;
services)
    echo $$ > /tmp/local-panel-services.pid
    # Stock boot.sh stops telnetd during initialization; apply the saved choice after it.
    sleep 25
    sh "$BASE/control.sh" console
    last=
    while :; do
        apply_name
        state="$(pidof aoni_ipc):$(cat "$BASE/osd.env" 2>/dev/null)"
        if [ "$state" != "$last" ]; then
            sh "$BASE/osd.sh" apply && last=$state
        fi
        sleep 10
    done
    ;;
boot)
    # The vendor app creates network 0 asynchronously. Leave its watchdog alone.
    (
        n=0
        while [ "$n" -lt 40 ]; do
            sleep 3
            if "$WPA" -i wlan0 list_networks 2>/dev/null | grep -q '^0'; then
                apply_wifi "$BASE/wifi.env"
                sleep 5
                "$WPA" -i wlan0 status 2>/dev/null | grep -q '^wpa_state=COMPLETED' && exit 0
            fi
            n=$((n + 1))
        done
    ) >/dev/null 2>&1 &
    ;;
wifi)
    mkdir /tmp/local-panel-wifi.lock 2>/dev/null || exit 1
    sleep 2
    if apply_wifi "$BASE/wifi.pending"; then
        n=0
        while [ "$n" -lt 8 ]; do
            sleep 3
            if "$WPA" -i wlan0 status 2>/dev/null | grep -q '^wpa_state=COMPLETED'; then
                cp -p "$BASE/wifi.env" "$BASE/wifi.env.bak"
                mv "$BASE/wifi.pending" "$BASE/wifi.env"
                chmod 600 "$BASE/wifi.env" "$BASE/wifi.env.bak"
                sync
                echo 'WIFI_RESULT=Polaczono i zapisano nowe Wi-Fi.' > /tmp/local-panel-wifi-result
                rmdir /tmp/local-panel-wifi.lock
                exit 0
            fi
            n=$((n + 1))
        done
    fi
    # Reload the vendor's original PSK, then reapply the previous working SSID/PSK.
    "$WPA" -i wlan0 reconfigure >/dev/null 2>&1
    sleep 2
    apply_wifi "$BASE/wifi.env" >/dev/null 2>&1
    rm -f "$BASE/wifi.pending"
    echo 'WIFI_RESULT=Nie udalo sie polaczyc. Przywrocono poprzednie ustawienia.' > /tmp/local-panel-wifi-result
    rmdir /tmp/local-panel-wifi.lock
    ;;
reboot)
    sleep 2
    sync
    /sbin/reboot
    ;;
esac
