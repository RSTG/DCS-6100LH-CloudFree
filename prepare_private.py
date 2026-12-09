"""Generate private deployment files locally; never commit the output directory."""
from pathlib import Path
import base64, getpass, io, tarfile

root = Path(__file__).resolve().parent
private = root / 'private-device'
archive = private / 'panel-install.tar.gz'
if archive.exists():
    raise SystemExit('Private archive already exists; move it before preparing another.')
user = input('Panel username [admin]: ').strip() or 'admin'
pin = getpass.getpass('Your camera PIN / panel password: ')
ssid = input('Your Wi-Fi SSID (case sensitive): ')
password = getpass.getpass('Your WPA2 Wi-Fi password: ')
if not user or ':' in user or not pin or len((user + ':' + pin).encode()) > 140 or any(ord(c) < 32 or ord(c) == 127 for c in user + pin):
    raise SystemExit('Invalid panel credentials.')
if not 1 <= len(ssid.encode()) <= 32 or not 8 <= len(password.encode()) <= 63:
    raise SystemExit('SSID must be 1-32 bytes; WPA2 password 8-63 bytes.')
if any(ord(c) < 32 or ord(c) == 127 for c in ssid + password):
    raise SystemExit('Control characters are not supported.')
enc = lambda s: base64.b64encode(s.encode())
secrets = {'auth': enc(user + ':' + pin) + b'\n',
           'wifi.env': b'SSID_B64=' + enc(ssid) + b'\nPSK_B64=' + enc(password) + b'\n'}
private.mkdir(mode=0o700, exist_ok=True)
with tarfile.open(archive, 'w:gz') as tar:
    for name in ('panel', 'index.html', 'control.sh', 'boot.sh', 'osd.sh', 'update.sh', 'VERSION', 'auth', 'wifi.env'):
        data = secrets[name] if name in secrets else (root / name).read_bytes()
        info = tarfile.TarInfo('local-panel/' + name)
        info.mode = 0o700 if name in ('panel', 'control.sh', 'boot.sh', 'osd.sh', 'update.sh') else 0o600
        info.size = len(data)
        tar.addfile(info, io.BytesIO(data))
print('Created private-device/panel-install.tar.gz. Contains secrets: do not share.')
