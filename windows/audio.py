"""Prepare the public desktop score: python3 windows/audio.py windows/build/stage

Run after native/stage.py. WPF's MediaPlayer needs no optional Ogg extension
and opens one stream at a time. Use Android's existing layers and gains, mixed
offline to avoid drift between independent media clocks.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile


LAYERS = ("FACE", "HAIR", "EYES", "NOSE", "MOUTH", "ACCESSORIES", "CLOTHES", "BODY", "PROFILE")
CUES = ("adjust", "channel", "back", "cancel", "guide", "qr", "failure", "success")


def tracks(stage):
    home = stage / "audio"
    hand = stage / "art/hand"
    studio = stage / "art/like_you"
    base = home / "chasse_base.ogg"
    yield "home", 4_800_000, 1, [base, home / "chasse_theme.ogg"]
    yield "reduced", 4_800_000, 1, [base]
    rhythm = [hand / "share_drums.ogg", hand / "share_bass.ogg"]
    yield "share1", 2_880_000, .881, rhythm
    yield "share2", 2_880_000, .881, [*rhythm, hand / "share_ensemble.ogg"]
    yield "share3", 3_840_000, .881, [hand / "share_reading.ogg"]
    for i, layer in enumerate(LAYERS, 1):
        yield f"editor{i}", 4_189_091, .708, [studio / "00_CORE.ogg", studio / f"{i:02}_{layer}.ogg"]


def verify(path, codec, frames):
    info = subprocess.check_output(["ffprobe", "-v", "error", "-of", "json", "-show_entries",
                                    "stream=codec_name,channels,sample_rate,duration", path])
    stream, = json.loads(info)["streams"]
    # Allow for encoder delay and padding only in MP3 containers.
    tolerance = 0.06 if codec == "mp3" else 1 / 48_000
    if (stream["codec_name"] != codec or stream["channels"] != 2 or stream["sample_rate"] != "48000"
            or abs(float(stream["duration"]) - frames / 48_000) > tolerance):
        raise ValueError(f"Unexpected audio format or duration for {path.name}")


def prepare(stage):
    if (stage.parts[-3:] != ("windows", "build", "stage")
            or stage.resolve().parts[-3:] != stage.parts[-3:]):
        raise ValueError("Expected a separate windows/build/stage")
    audio = stage / "audio"
    planned = list(tracks(stage))
    sources = {path: frames for _, frames, _, inputs in planned for path in inputs}
    unused = {stage / f"art/like_you/SAVE_{key}.ogg" for key in ("F", "Ab")}
    cues = {stage / f"art/hand/{cue}.wav" for cue in CUES}
    allowed = set(sources) | unused | cues
    for path in stage.rglob("*"):
        if path.is_symlink() or (path.suffix.lower() in {".ogg", ".mp3", ".wav", ".m4a", ".wma", ".flac"}
                                 and path not in allowed):
            raise ValueError(f"Unexpected asset in public build: {path.name}")
    for path, frames in sources.items():
        verify(path, "vorbis", frames)
    if not all(path.is_file() for path in cues):
        raise ValueError("Missing interface cues")
    with tempfile.TemporaryDirectory(dir=stage.parent) as tmp:
        for name, frames, gain, inputs in planned:
            out = Path(tmp) / (name + ".mp3")
            mix = f"amix=inputs={len(inputs)}:normalize=0:duration=first,volume={gain}"
            subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-xerror",
                            *(arg for path in inputs for arg in ("-i", path)),
                            "-filter_complex", mix, "-map_metadata", "-1", "-vn",
                            "-c:a", "libmp3lame", "-b:a", "192k", "-ar", "48000", out], check=True)
            verify(out, "mp3", frames)
        for out in Path(tmp).iterdir():
            out.replace(audio / out.name)
    # No raw layers, editor save jingles or private tracks in desktop assets.
    for path in set(sources) | unused:
        path.unlink(missing_ok=True)
    print(f"Windows audio: {len(planned)} MP3 tracks verified, {len(cues)} WAV cues")


if __name__ == "__main__":
    prepare(Path(sys.argv[1]).absolute())
