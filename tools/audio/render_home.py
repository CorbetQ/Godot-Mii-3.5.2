"""Render the existing « Mélodie Plaza » phrase as one gapless mono loop.

Run with Python 3 and FFmpeg with libvorbis. Android SoundPool decodes this
short clip once, without a permanent mixer or an imported track in the APK.
"""
import math
from pathlib import Path
import struct
import subprocess

RATE = 48_000
NOTES = [392, 494, 587, 740, 659, 494, 440, 523, 659, 784, 659, 523, 440, 392, 330, 294]
STEPS = [15_360, 15_360, 15_360, 24_960]
FRAMES = 4 * sum(STEPS)
OUTPUT = Path(__file__).resolve().parents[2] / "android/src/main/res/raw/plaza_home.ogg"


def render():
    cursor = 0
    data = [0] * FRAMES
    length = 29_388
    for index, frequency in enumerate(NOTES):
        for i in range(length):
            phase = math.tau * frequency * i / RATE
            env = min(1, i / 200) * (1 - i / length)**3
            data[(cursor + i) % FRAMES] += int(
                5000 * env * (math.sin(phase) + 0.23 * math.sin(phase * 2))
            )
        cursor += STEPS[index % 4]
    assert cursor == FRAMES and max(map(abs, data)) < 32768
    assert 2 * len(data) < 1024 * 1024
    return struct.pack(f"<{FRAMES}h", *data)


if __name__ == "__main__":
    subprocess.run([
        "ffmpeg", "-v", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1",
        "-i", "-", "-c:a", "libvorbis", "-q:a", "7", "-fflags", "+bitexact",
        "-y", str(OUTPUT)
    ], input=render(), check=True)
