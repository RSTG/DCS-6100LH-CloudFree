"""Package only the explicit public code allowlist; never include private settings."""
from pathlib import Path
import hashlib,io,tarfile,re
root=Path(__file__).resolve().parent
files=('panel','index.html','control.sh','boot.sh','osd.sh','update.sh','VERSION')
version=(root/'VERSION').read_text().strip()
if not re.fullmatch(r'\d+\.\d+\.\d+',version): raise SystemExit('Invalid VERSION')
for name in ('control.sh','boot.sh','osd.sh','update.sh','VERSION'):
    if b'\r' in (root/name).read_bytes(): raise SystemExit('Use LF line endings: '+name)
manifest=''.join(hashlib.sha256((root/n).read_bytes()).hexdigest()+'  '+n+'\n' for n in files).encode()
out=root/('panel-update-'+version+'.tar.gz')
with tarfile.open(out,'w:gz') as t:
    for n in files+('SHA256SUMS',):
        b=manifest if n=='SHA256SUMS' else (root/n).read_bytes()
        info=tarfile.TarInfo(n);info.size=len(b)
        info.mode=0o600 if n in ('index.html','VERSION','SHA256SUMS') else 0o700
        t.addfile(info,io.BytesIO(b))
print('Created public update package:',out.name)
