# DCS-6100LH Local Panel

![Version](https://img.shields.io/badge/version-0.1.0-blue)
![License](https://img.shields.io/badge/original_code-MIT-green)
![Access](https://img.shields.io/badge/access-local_LAN-teal)
![Languages](https://img.shields.io/badge/UI-English_%7C_Polski-blue)
![Status](https://img.shields.io/badge/status-experimental-orange)

A small web settings panel that runs directly on a **D-Link DCS-6100LH**. It supports a local-camera setup using the camera's existing RTSP stream, including playback in VLC and integration with Home Assistant. No computer or Home Assistant instance is needed to keep the settings panel running.

**Independent community project. Not affiliated with or endorsed by D-Link. This is an add-on to the existing camera software, not replacement firmware.**

> Tested on one camera. Keep a verified private flash backup and working UART access. Installing the panel does not automatically disable mydlink or block internet access.

## Features

| Area | Available functionality |
| --- | --- |
| Local web interface | Runs on the camera at `http://<CAMERA_IP>:8081/`; responsive tabs for Overview, Settings and Administration. |
| Languages | English by default; Polish selectable, with the preference stored in the browser. No external fonts, scripts, CDN or translation service. |
| Camera status | SSID and Wi-Fi connection state; expandable details show MAC, IP, known cloud-agent state, UTC time and uptime. |
| RTSP | Displays and copies the current stream URL using the camera's reported IP. Existing H.264 video and AAC audio were verified over TCP. |
| Wi-Fi | Changes 2.4 GHz WPA2 credentials, saves them across restarts and attempts to return to the previous network if connection fails. |
| Device name | Saves a system hostname and DHCP hostname. DHCP is reconnected; a router may refresh its display later or retain a manually assigned label. |
| Date and time | Manual local date/time or time copied from the browser's computer; converted to UTC. Must be set again after reboot. |
| Image overlays | Independent D-Link logo/watermark and date/time overlay switches, saved and reapplied after restart, on the supported application build only. |
| Panel credentials | Changes the panel username/password after checking the current password. Separate from RTSP and root credentials. |
| Credential recovery | Restores initial panel credentials from an authenticated root UART or enabled Telnet console. |
| IP console | Enables/disables built-in Telnet on port 23; saved across restarts. Disabling closes active sessions. New installations default to disabled. |
| Updates | Panel-only update upload through the browser or installation from a console; validates package contents and keeps one previous-code backup. |
| Maintenance | Restarts the camera from the panel. |

Status polling runs every 10 seconds, pauses in a hidden browser tab and avoids overlapping requests. The panel is a settings interface; it does not include a browser video player or an RTSP-to-browser gateway.

## Screenshots

These owner-provided screenshots contain no device credentials or network identifiers. They document the development UI; the administration screenshot predates the current tabbed layout and client-neutral Telnet label.

### Panel header and navigation

![Panel header with Polish language selected and navigation tabs](docs/images/panel-navigation.png)

### Administration controls — earlier layout

![Earlier administration layout showing Telnet, panel update and restart controls](docs/images/panel-administration-earlier.png)

## Compatibility and requirements

| Item | Tested or required |
| --- | --- |
| Camera | D-Link DCS-6100LH; one physical unit tested. Other revisions are unverified. |
| Processor | Realtek RTS3903N / Taroko, little-endian MIPS1, soft-float. |
| Kernel | Linux 4.9.51. |
| Firmware release | **Exact vendor firmware version was not established.** No release-wide compatibility claim is made. |
| Overlay compatibility | `aoni_ipc` MD5: `ade6f9cbea0191e3190755053f4f020c`. Controls stay disabled for other application builds. |
| Storage/layout | Writable `/mnt/mtd`, existing vendor application and `wpa_cli`; tested flash size 16 MiB. Verify your own partition map. |
| Network | Already configured 2.4 GHz WPA2 Wi-Fi and a trusted local network. |
| Initial access | Root shell through UART; compatible USB-to-UART adapter and terminal. |
| Computer tools | Python 3 for private package preparation and backup capture. Zig 0.13.0 only if rebuilding the executable. |

The executable uses Linux/MIPS o32 system calls directly, without libc or compiler-rt. The project calls tools already present in the camera firmware; it does not bundle the vendor firmware, Linux, BusyBox or a replacement SSH server.

For a complete Polish installation walkthrough, see [INSTALLATION.PL.md](INSTALLATION.PL.md).

## Installation through UART

Commands below assume the public project files are in the repository root and that your terminal is open there. All documentation links are relative to that published layout; keep `docs/images/`, `LICENSE` and `PASSWORD-RECOVERY.EN.txt` alongside the other project files.

### 1. Connect and obtain root access

1. Verify the UART pinout and logic voltage for your board revision. The tested board used **3.3 V logic**.
2. Power the camera separately. Connect adapter ground and cross TX/RX; **do not connect adapter VCC**.
3. Open a terminal at **115200 baud, 8 data bits, no parity, 1 stop bit**.
4. Obtain a root shell using the method appropriate to your device. See the [community UART and access notes](https://github.com/mouldybread/DCS-6100LH/issues/9).

#### PCB pin locations and wiring

The upstream [PCB description](https://github.com/mouldybread/DCS-6100LH#initial-notes) identifies **three tiny through-holes next to the micro-USB power connector**. Starting at the hole nearest that connector and moving away, the order is **GND → camera TX → camera RX**. This connector-relative description avoids an ambiguous left/right orientation; it applies to the board described upstream, not necessarily every hardware revision.

| Camera PCB connection | Physical location on the documented board | USB-to-UART adapter connection |
| --- | --- | --- |
| GND | Hole nearest the micro-USB connector | GND |
| TX (camera output) | Middle of the three holes | RX |
| RX (camera input) | End hole, farthest from the micro-USB connector | TX |
| Power / VCC | Not part of this connection | **Leave disconnected**; power the camera separately |

| Serial setting | Value |
| --- | --- |
| Baud rate | 115200 |
| Data bits / parity / stop bits | 8 / none / 1 (8N1) |
| Flow control | None |
| Logic level | 3.3 V USB-to-UART adapter; verify your board before connecting |

[Issue #9 by AlixCozmo](https://github.com/mouldybread/DCS-6100LH/issues/9) reports successful use of a 3.3 V adapter and supplies the original PCB photographs: [IMG_0628-min](https://github.com/mouldybread/DCS-6100LH/assets/66059104/be6d8b05-eb0c-4d48-9788-54d132e90e12) and [IMG_0627-min](https://github.com/mouldybread/DCS-6100LH/assets/66059104/a6849b24-940e-4a2d-9cbe-79f577449f08). These are links to the author's originals; no photographs are copied or rehosted here. The pin order above comes from the explicit upstream PCB description, not an inferred interpretation of the photographs. If your PCB does not match, stop and establish its pinout rather than assuming this order.

Root credentials, panel credentials and RTSP credentials are separate. Do not publish device-specific access information.

### 2. Create and verify a private backup

Inspect the device before reading flash:

```sh
cat /proc/mtd
mount
```

On the tested layout, `/dev/mtd0ro` covered the full 16 MiB flash. **Confirm this on your device before using the following commands.** In the camera console:

```sh
md5sum /dev/mtd0ro
nc -l -p 19001 < /dev/mtd0ro
```

On the computer:

```sh
python capture_backup.py
```

Enter your camera address, transfer port and the checksum obtained locally. The helper requires exactly 16 MiB and a matching MD5; it is specific to the tested flash size. Confirm that the temporary listener exits after transfer.

Flash dumps and configuration backups contain secrets. Store them privately and never commit them to Git.

### 3. Prepare the private installation archive

With the camera already configured for its Wi-Fi network, run on the computer:

```sh
python prepare_private.py
```

Enter your own panel credentials, SSID and Wi-Fi password locally. The helper creates:

```text
private-device/panel-install.tar.gz
```

**This archive contains credentials. Do not upload it to GitHub or share it.**

### 4. Transfer and install

Transfer the private archive and `install.sh` to `/tmp` on the camera using a trusted local transfer method available on your device. Compare file sizes and checksums before continuing. If transferring through UART, use short chunks; long pasted Base64 commands can be truncated.

Read the installer, then run as root:

```sh
sh /tmp/install.sh /tmp/panel-install.tar.gz
```

The installer backs up `/mnt/mtd/boot.sh`, adds the panel startup hook and starts the web server. It refuses to overwrite an existing panel, its startup backup or a recognized earlier `local-wifi.sh` customization; inspect and merge existing modifications manually.

Open `http://<CAMERA_IP>:8081/` and sign in with the panel credentials chosen during preparation. Keep UART connected while checking login, restart, Wi-Fi and RTSP. Remove temporary private transfer files after installation.

The generic installer has been syntax-checked, but has **not been validated on a second camera**.

## Local-only operation and cloud isolation

The panel installer does not disable cloud services. On the development camera, an early `exit 0` after the shebang in `/mydlink/mydlink_watchdog.sh` disabled the known mydlink agents, with the original script backed up first. See the [community cloud-service notes](https://github.com/mouldybread/DCS-6100LH/issues/8).

Also deny the camera **WAN/internet access at the router**, while allowing the LAN connections needed for viewing and administration. The panel's cloud status reports whether known processes are running; it is not a network traffic audit or an internet-blocking switch.

On the tested unit, internet HTTP/HTTPS and ping attempts failed with the router restriction in place while local RTSP continued working. This does not establish that every possible protocol was audited.

## RTSP: VLC and Home Assistant

```text
rtsp://<CAMERA_IP>:554/live/profile.0/video
```

Use **RTSP over TCP**. Supply your camera's RTSP credentials when prompted; these are independent of the web-panel credentials. The tested camera used its existing camera administrator/PIN credentials. Never commit a stream URL containing a real password.

### VLC

Open **Media → Open Network Stream**, paste the RTSP address and enter the camera credentials if requested. Select TCP transport in VLC's RTSP settings if necessary.

### Home Assistant

Use Home Assistant's **Generic Camera** integration with the RTSP URL as the stream source, your camera's RTSP username/password and TCP transport where offered. Keep the camera reachable from the Home Assistant host; a camera internet block should still allow this LAN traffic.

This project does not add ONVIF discovery or provide a custom Home Assistant integration. RTSP playback was verified; Home Assistant setup can vary with its installed version. Browser viewing needs a local media gateway, such as Home Assistant's streaming facilities or go2rtc.

## Updating the panel

Updates affect only the panel executable, UI and scripts. They do not replace the camera bootloader, kernel or root filesystem.

### Browser update

1. Open **Administration → Panel update**.
2. Select a trusted `panel-update-<VERSION>.tar.gz`, up to **128 KiB**.
3. Upload and confirm. Keep power connected until completion, then reload the page.

Credentials and saved preferences remain on the device. The updater validates a fixed regular-file allowlist, SHA-256 checksums, ELF magic and shell syntax, and creates a previous-code backup. Checksums detect corruption; **packages are not cryptographically signed**.

### Console update and rollback

Using UART or a root Telnet console, first transfer the trusted update archive to `/tmp`, then run:

```sh
sh /mnt/mtd/local-panel/update.sh /tmp/panel-update.tar.gz
```

Restore the last code backup:

```sh
sh /mnt/mtd/local-panel/update.sh --rollback
```

Rollback preserves private settings. Older panel code may not understand newer preferences. Rollback is a console operation, not a web factory reset.

## Recovering panel credentials

From an authenticated root UART console, or Telnet if previously enabled:

```sh
sh /mnt/mtd/local-panel/control.sh reset-panel-credentials --confirm
```

This restores the **initial panel credentials** and restarts the panel server. Initial means the credentials saved at first startup, including those chosen through `prepare_private.py`. There is no universal panel recovery password.

This does not reset the whole camera, change RTSP/root credentials or undo cloud isolation. There is no unauthenticated web reset endpoint. See [the recovery guide](PASSWORD-RECOVERY.EN.txt).

## Removing the startup hook and restoring previous behavior

For an installation made by the generic installer, restore its saved startup script from a root console:

```sh
cp -p /mnt/mtd/boot.sh.before-local-panel /mnt/mtd/boot.sh
sync
/sbin/reboot
```

This stops the panel from starting on the next boot and restores the previous Wi-Fi startup behavior. Ensure the previous network remains available. It leaves panel files on flash; it is not a complete uninstall or a factory firmware restore.

Cloud-watchdog edits and router WAN rules are separate. To restore those, use your own verified original script backup and deliberately reverse the corresponding router restriction. No automated full return-to-stock procedure or flash-restoration tool is supplied. Earlier manually modified installations may use different backup names.

## Security and limitations

- **Trusted LAN only.** HTTP Basic authentication and Telnet are unencrypted. Do not expose ports 8081, 23 or RTSP to the internet.
- Web actions require authentication and a random request token. The panel runs with root privileges; only install code you trust.
- Telnet is optional and disabled by default on new installations. SSH is not provided.
- `auth`, `auth.factory`, `auth.next`, `wifi.env`, `wifi.pending`, `wifi.env.bak` and `private-device/` contain private data. Base64 is not encryption. The on-camera private directory uses mode 700 and secret files mode 600.
- Failed Wi-Fi changes trigger an attempt to restore the previous network, not a guaranteed recovery. If both networks are unavailable, UART may be required. DHCP changes may also change the camera IP.
- Date/time is not persistent across reboot. The panel provides neither NTP synchronization nor a persistent RTC; the date form supports 2024–2037.
- Overlay support changes three data flags in the running vendor process, guarded by its exact application checksum. Do not remove the compatibility check or reuse the offsets on another build.
- Compatibility, security and power-loss recovery are not guaranteed across firmware revisions. Keep your original backups and UART access.

## Building and packaging

The public source consists of `panel.c`, `start.S`, `index.html`, `control.sh`, `boot.sh`, `osd.sh`, `update.sh` and `VERSION`, with installation and packaging helpers.

Using the official **Zig 0.13.0** toolchain in PowerShell:

```powershell
.\build.ps1 -Zig <PATH_TO_ZIG_EXE>
python make_update.py
```

Set `VERSION` appropriately before making a new release. Shell scripts and `VERSION` must retain **LF** line endings. `make_update.py` packages only the explicit public code allowlist; it does not include device credentials.

For GitHub, publish only the curated public project files and sanitized documentation assets. Exclude flash dumps, private installation archives, device configuration, logs and development toolchains. Review `.gitignore` and the files being committed.

## License and acknowledgements

The original panel code, UI, project scripts and documentation are available under the **[MIT License](LICENSE)**. This permission applies only to original project material; it does not relicense D-Link firmware, vendor applications, Linux, BusyBox, build tools or other third-party components, which retain their respective licenses. Firmware and third-party toolchains are not included in the public panel package.

Community device research: [mouldybread/DCS-6100LH](https://github.com/mouldybread/DCS-6100LH). Linked research is credited as reference material and remains subject to its own terms. D-Link and mydlink are trademarks of their respective owner.
