#!/usr/bin/env python3
"""Réaliser l'écoute de Mii Plaza depuis les pistes intégrées d'un APK.
Python 3.10+, NumPy et FFmpeg (libmp3lame + ebur128).
    python3 album.py MiiPlaza.apk Musiques.mp3

Montage hors ligne, volume musical à 100 %. Pas de modification de l'APK.
Les fondus aux changements de morceaux appartiennent au montage.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess as sp
from zipfile import ZipFile

os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np

RATE = 48000
EDIT = 4189091
SOLOS = [
    ("01_FACE", "Visage"), ("02_HAIR", "Cheveux"), ("03_EYES", "Yeux"),
    ("04_NOSE", "Nez"), ("05_MOUTH", "Bouche"), ("06_ACCESSORIES", "Accessoires"),
    ("07_CLOTHES", "Dressing"), ("08_BODY", "Corps"), ("09_PROFILE", "Profil"),
]
FF = ["ffmpeg", "-nostdin", "-hide_banner", "-threads", "1"]
assets = {}
markers = []
offset = 0


def mark(frame, label):
    markers.append({"s": round((offset + frame) / RATE, 3), "label": label})


def stem(archive, name, size, start=0):
    path = f"assets/{name}.ogg"
    raw = archive.read(path)
    assets[path] = hashlib.sha256(raw).hexdigest()
    cmd = FF + ["-loglevel", "error", "-f", "ogg", "-i", "pipe:0",
                "-af", f"atrim=start_sample={start}:end_sample={start+size}",
                "-f", "s16le", "pipe:1"]
    pcm = sp.run(cmd, input=raw, stdout=sp.PIPE, check=True).stdout
    if len(pcm) != size * 4:
        raise ValueError(f"{path}: {len(pcm) // 4} trames au lieu de {size}")
    return np.frombuffer(pcm, "<i2").reshape(size, 2).astype(np.float32)


def fade(length, smooth=True):
    t = np.arange(length, dtype=np.float32) / length
    return (t*t*(3-2*t) if smooth else t)[:, None]


def home(archive):
    n = 800000
    base = stem(archive, "audio/chasse_base", n)
    melodic = stem(archive, "audio/chasse_theme", n)
    mark(0, "Chassé-croisé · Accueil")
    mark(400000, "Réglages")
    mark(600000, "Retour à l’accueil")
    melodic[400000:425000] *= 1 - fade(25000)
    melodic[425000:600000] = 0
    melodic[600000:637500] *= fade(37500)
    base += melodic
    return base


def editor(archive):
    # Deux mesures par soliste. Le socle garde sa position du début à la fin.
    stop = round(EDIT * 9 / 24)
    beat = round(EDIT / 192)
    base = stem(archive, "art/like_you/00_CORE", stop)
    t = fade(beat, False)
    for i, (name, label) in enumerate(SOLOS):
        start = round(EDIT * i / 24)
        end = min(stop, round(EDIT * (i+1) / 24) + beat)
        mark(start, ("A Little More Like You · " if not i else "") + label)
        voice = stem(archive, "art/like_you/" + name, end-start, start)
        if i:
            voice[:beat] *= np.sqrt(t)
        if i < len(SOLOS)-1:
            voice[-beat:] *= np.sqrt(1-t)
        base[start:end] += voice
    base *= .708
    return base


def share(archive):
    # Au début de la mesure 9, 15 s à 128 BPM équivalent à 20 s à 96 BPM.
    # Fondu symétrique de 160 ms, percussion coupée avant le premier temps.
    jump = 15 * RATE
    opening = 180000
    half = 3840
    end = jump + half
    at = jump - half
    mark(0, "De main en main · Choix")
    mark(opening, "Configuration")
    mark(jump, "Lecture")
    out = np.zeros((25 * RATE, 2), dtype=np.float32)
    out[:end] = stem(archive, "art/hand/share_bass", end)
    group = stem(archive, "art/hand/share_ensemble", end)
    group[:opening] = 0
    group[opening:opening+45000] *= fade(45000)
    out[:end] += group
    del group
    blend = fade(2 * half)
    out[at:end] *= 1-blend
    gate = min(half, max(1, 5625-at%5625-512))
    drums = stem(archive, "art/hand/share_drums", at+gate)
    drums[at:] *= 1-fade(gate)
    out[:len(drums)] += drums
    del drums
    guide = stem(archive, "art/hand/share_reading", len(out)-at, 20*RATE-half)
    guide[:len(blend)] *= blend
    out[at:] += guide
    out *= .881
    return out


def render(apk, mp3):
    global offset
    args = FF + ["-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
                 "-i", "pipe:0", "-c:a", "libmp3lame", "-b:a", "224k",
                 "-metadata", "title=Les musiques de Mii Plaza",
                 "-metadata", "album=Mii Plaza", str(mp3)]
    with ZipFile(apk) as archive, sp.Popen(args, stdin=sp.PIPE) as encoder:
        for generate in [home, editor, share]:
            data = generate(archive)
            offset += len(data)
            data[:480] *= fade(480)
            tail = RATE * (2 if generate is share else 1) // 4
            data[-tail:] *= 1-fade(tail)
            data /= 32768
            if data.min() < -1 or data.max() >= 1:
                raise ValueError("Écrêtage")
            encoder.stdin.write(memoryview(data).cast("B"))
            del data
    if encoder.returncode or len(assets) != 16:
        raise RuntimeError("Montage incomplet")
    check = FF + ["-i", str(mp3), "-af", "ebur128=peak=true",
                  "-f", "s16le", "pipe:1"]
    with sp.Popen(check, stdout=sp.PIPE, stderr=sp.PIPE) as meter:
        raw, stderr = meter.communicate()
    frames = len(raw) // 4
    del raw
    if meter.returncode or frames != offset:
        raise RuntimeError(f"Durée incorrecte après décodage MP3 ({frames} trames)")
    report = stderr.decode().split("Summary:")[-1]
    peak = float(re.search(r"Peak:\s+(-?[\d.]+) dBFS", report).group(1))
    loudness = float(re.search(r"I:\s+(-?[\d.]+) LUFS", report).group(1))
    if peak > -2:
        raise ValueError(f"Crête de {peak} dBTP trop élevée")
    summary = {"frames": frames, "s": round(frames / RATE, 3),
               "dBTP": peak, "LUFS": loudness, "markers": markers,
               "sources_sha256": assets,
               "mp3_sha256": hashlib.sha256(mp3.read_bytes()).hexdigest()}
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    mp3.with_suffix(".json").write_text(json.dumps(summary, indent=2, ensure_ascii=False)+"\n",
                                       encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("mp3", type=Path)
    args = parser.parse_args()
    render(args.apk, args.mp3)
