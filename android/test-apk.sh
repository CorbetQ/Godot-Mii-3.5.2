#!/usr/bin/env bash
# Verify packaged code, all ABI variants and run actual GLES draws against its assets.
set -euo pipefail
cd "$(dirname "$0")"
apk="${1:-build/outputs/apk/release/MiiPlaza-release-unsigned.apk}"
dir=$(mktemp -d)
trap 'find "$dir" -depth -delete' EXIT
python3 - "$apk" "$dir" <<'PY'
import os, re, sys, zipfile, subprocess, pathlib
archive, out = sys.argv[1:]
with zipfile.ZipFile(archive) as z:
    assert not z.testzip()
    assert len({*z.namelist()})==len(z.namelist())
    for name in z.namelist():
        assert not re.search(r'godot|\.pck$|\.gd(c|script)?$|\.import$|\.mp3|\.keystore|\.p12$|\.rs$|\.sfz$|^assets/.*\.zip$', name, re.I), name
        if name.startswith('assets/'):
            z.extract(name, out)
        if re.fullmatch('classes[0-9]*.dex',name):
            assert b'org/godotengine/' not in z.read(name)
    for abi,cpu in [('arm64-v8a',183),('armeabi-v7a',40),('x86_64',62)]:
        path='lib/'+abi+'/libplaza.so'
        data=z.read(path)
        assert data[:4]==b'\x7fELF' and int.from_bytes(data[18:20],'little')==cpu
        for method in ('step','start','frame','glb','stop','hit'):
            assert ('Java_fr_corbetq_plaza_Bridge_'+method).encode() in data
        native=z.extract(path,out)
        for seg in subprocess.check_output(['readelf','-lW',native],text=True).splitlines():
            if seg.strip().startswith('LOAD '):
                assert int(seg.split()[-1],16)>=16384
    expected=pathlib.Path('build/stage')
    paths=[p for p in expected.rglob('*') if p.is_file()]
    assert len(paths)>3244
    for p in paths:
        assert p.read_bytes()==(pathlib.Path(out)/'assets'/p.relative_to(expected)).read_bytes(),p
    print(len(paths),'ressources vérifiées. APK',os.stat(archive).st_size,'octets.')
PY
export EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1
cargo run --locked --manifest-path ../native/Cargo.toml --example capture -- --assets "$dir/assets" --out "$dir/renders" --size 420x350 --verify --matrix --crowd
python3 ../native/tests/retro.py --assets "$dir/assets"
