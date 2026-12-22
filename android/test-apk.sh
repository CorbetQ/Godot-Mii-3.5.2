#!/usr/bin/env bash
# Verify packaged code, all ABI variants and run actual GLES draws against its assets.
set -euo pipefail
cd "$(dirname "$0")"
apk="${1:-build/outputs/apk/release/MiiPlaza-release-unsigned.apk}"
dir=$(mktemp -d)
trap 'find "$dir" -depth -delete' EXIT
python3 - "$apk" "$dir" <<'PY'
import os, re, sys, zipfile, subprocess, pathlib, hashlib
archive, out = sys.argv[1:]
with zipfile.ZipFile(archive) as z:
    assert not z.testzip()
    assert len({*z.namelist()})==len(z.namelist())
    # AssetManager.openFd must be able to access each independent stream.
    music = {f"assets/audio/chasse_{name}.ogg" for name in ("base","theme")}
    assert {n for n in z.namelist() if n.startswith("assets/audio/")} == music
    # AGP shortens raw resource names in release packages.
    raw = {hashlib.sha256(z.read(p)).hexdigest() for p in z.namelist()
           if p.startswith("res/") and p.endswith((".bin",".ogg"))}
    assert "a77ef763cf86a1b0d811d04d4698bf1093a6f3f405445cedb11cd30c1b22fc38" not in raw
    bal = pathlib.Path("src/main/res/raw/neighbors.bin").read_bytes()
    assert bal[:4] == b"BAL1" and hashlib.sha256(bal).hexdigest() in raw
    chips = list(pathlib.Path("src/main/res/raw").glob("retro_*.bin"))
    assert len(chips) == 5 and all(hashlib.sha256(f.read_bytes()).hexdigest() in raw for f in chips)
    for name in music:
        assert z.getinfo(name).compress_type == zipfile.ZIP_STORED
        assert z.read(name) == (pathlib.Path("../mobile/art/chasse")/pathlib.Path(name).name).read_bytes()
    # The listening room reuses these 14 Atelier/Partage stems. The two
    # confirmations are effects, never alternate copies of a music track.
    atelier = "00_CORE 01_FACE 02_HAIR 03_EYES 04_NOSE 05_MOUTH 06_ACCESSORIES 07_CLOTHES 08_BODY 09_PROFILE SAVE_F SAVE_Ab"
    songs = {f"assets/art/like_you/{part}.ogg" for part in atelier.split()}
    songs |= {f"assets/art/hand/share_{part}.ogg" for part in ("drums","bass","ensemble","reading")}
    assert {n for n in z.namelist() if n.startswith("assets/") and n.endswith(".ogg")} == music | songs
    for name in songs:
        assert z.getinfo(name).compress_type == zipfile.ZIP_STORED, name
        assert z.read(name) == (pathlib.Path("../mobile") / name[len("assets/"):]).read_bytes(), name
    assert not any(n.lower().endswith((".mid",".flac",".npz",".track")) for n in z.namelist())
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
