"""Regenerate the offline license notice after changing the Cargo.lock file."""
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parent
target = 'aarch64-linux-android'
def cargo(*args):
    return subprocess.check_output(['cargo', *args, '--locked'], cwd=root, text=True)
manifest = json.loads(cargo('metadata', '--format-version', '1', '--filter-platform', target))
used = {tuple(line.split()[:2]) for line in
        cargo('tree', '--target', target, '-e', 'normal', '--prefix', 'none').splitlines()}
texts = {}
lines = ['Mii Plaza • Bibliothèques Rust, dépendances et licences', '']
for crate in manifest['packages']:
    name, version = crate['name'], crate['version']
    if (name, 'v'+version) not in used or name == 'plaza':
        continue
    label = name + ' ' + version
    base = Path(crate['manifest_path']).parent
    files = [base / f for f in ('LICENSE-MIT', 'LICENSE-MIT.md', 'LICENSE.md', 'LICENSE')
             if (base / f).exists()]
    if name in ('cesu8', 'jni-sys-macros'):
        files = [root.parent / 'android/src/main/res/raw/apache_license.txt']
    paths = [files[0]]
    paths.extend(p for p in (base/'LICENSE-UNICODE', base/'COPYRIGHT-RUST.txt', base/'NOTICE') if p.exists())
    for path in paths:
        body = '\n'.join(line.rstrip() for line in path.read_text().strip().splitlines())
        texts.setdefault(body, []).append(label)
    lines.append(f"{label} • {crate['license']} • https://crates.io/crates/{name}/{version}")
for body, labels in texts.items():
    lines.extend(['', '='*64, ', '.join(labels), '', body])
(root.parent / 'android/src/main/res/raw/rust_licenses.txt').write_text('\n'.join(lines)+'\n')
