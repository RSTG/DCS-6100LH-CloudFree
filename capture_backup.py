"""Capture a private 16 MiB flash dump from an explicitly started camera listener."""
import socket, hashlib
from pathlib import Path
host = input('Camera IP: ').strip()
port = int(input('One-time listener port [19001]: ') or '19001')
expected = input('MD5 read on camera: ').strip().lower()
if len(expected) != 32 or any(c not in '0123456789abcdef' for c in expected):
    raise SystemExit('Invalid MD5.')
out = Path(__file__).resolve().parent / 'private-device'
out.mkdir(mode=0o700, exist_ok=True)
target = out / 'full-flash.bin'
digest = hashlib.md5()
with target.open('xb') as f, socket.create_connection((host, port), timeout=10) as s:
    s.settimeout(30)
    total = 0
    while total < 16777216:
        chunk = s.recv(min(65536, 16777216 - total))
        if not chunk: break
        f.write(chunk); digest.update(chunk); total += len(chunk)
if total != 16777216 or digest.hexdigest() != expected:
    raise SystemExit('Backup incomplete or checksum mismatch; do not modify firmware.')
(out / 'full-flash.sha256').write_text(hashlib.sha256(target.read_bytes()).hexdigest() + '\n')
print('16 MiB backup verified. Private file: do not share.')
