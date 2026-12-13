"""Generate private deployment files locally; never commit the output directory."""
from pathlib import Path
import base64, getpass, io, re, tarfile

root = Path(__file__).resolve().parent
private = root / 'private-device'
archive = private / 'panel-install.tar.gz'
if archive.exists():
    raise SystemExit('Private archive already exists; move it before preparing another.')
files = ('panel', 'index.html', 'control.sh', 'boot.sh', 'osd.sh', 'update.sh', 'VERSION')
# Scripts run on the camera; CRLF line endings (e.g. from a Windows checkout) break them.
for name in ('control.sh', 'boot.sh', 'osd.sh', 'update.sh', 'VERSION'):
    if b'\r' in (root / name).read_bytes():
        raise SystemExit('Use LF line endings: ' + name + ' (re-checkout with .gitattributes or convert to LF).')
user = input('Panel username [admin]: ').strip() or 'admin'
# Same rules as the panel's own credential change (panel.c).
if not re.fullmatch(r'[A-Za-z0-9._-]{1,32}', user):
    raise SystemExit('Username: 1-32 letters, digits, dot, underscore or dash.')
# Use a new panel-only password, separate from the camera PIN, RTSP and root credentials.
pin = getpass.getpass('New panel password (8-64 printable ASCII, not your camera PIN): ')
if not 8 <= len(pin) <= 64 or any(not 32 <= ord(c) <= 126 for c in pin):
    raise SystemExit('Panel password: 8-64 printable ASCII characters.')
if getpass.getpass('Repeat panel password: ') != pin:
    raise SystemExit('Panel passwords do not match.')
ssid = input('Your Wi-Fi SSID (case sensitive): ')
password = getpass.getpass('Your WPA2 Wi-Fi password: ')
if not 1 <= len(ssid.encode()) <= 32 or not 8 <= len(password.encode()) <= 63:
    raise SystemExit('SSID must be 1-32 bytes; WPA2 password 8-63 bytes.')
if any(ord(c) < 32 or ord(c) == 127 for c in ssid + password):
    raise SystemExit('Control characters are not supported.')
enc = lambda s: base64.b64encode(s.encode())
secrets = {'auth': enc(user + ':' + pin) + b'\n',
           'wifi.env': b'SSID_B64=' + enc(ssid) + b'\nPSK_B64=' + enc(password) + b'\n'}
private.mkdir(mode=0o700, exist_ok=True)
with tarfile.open(archive, 'w:gz') as tar:
    for name in files + ('auth', 'wifi.env'):
        data = secrets[name] if name in secrets else (root / name).read_bytes()
        info = tarfile.TarInfo('local-panel/' + name)
        info.mode = 0o700 if name in ('panel', 'control.sh', 'boot.sh', 'osd.sh', 'update.sh') else 0o600
        info.size = len(data)
        tar.addfile(info, io.BytesIO(data))
print('Created private-device/panel-install.tar.gz. Contains secrets: do not share.')
