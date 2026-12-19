"""Align PCM16 decoded on an Android device to the original PCM24 masters."""

from bank import CACHE, save
from scipy import signal
import soundfile as sf
import numpy as np
from render import NAMES
import sys

probe = CACHE / "probe"
data = {}
for stem in NAMES:
    ref = sf.read(CACHE / "masters" / (stem + ".wav"), frames=210000)[0]
    for bitrate in [160, 192]:
        name = f"{stem}-{bitrate}.ogg"
        path = probe / (name + ".pcm")
        if not path.exists() and "--partial" in sys.argv:
            continue
        x = np.fromfile(path, "<i2").reshape(-1, 2).astype(float) / 32768
        assert len(x) >= 192000
        x = x[:192000]
        lag = int(
            signal.correlation_lags(len(x), len(ref))[np.argmax(signal.correlate(x[:, 0], ref[:, 0]))]
        )
        assert abs(lag) < 2048
        y = ref[max(0, -lag) : max(0, -lag) + len(x) - max(0, lag)]
        x = x[max(0, lag) :]
        snr = float(10 * np.log10(np.mean(y * y) / np.mean((x - y) ** 2)))
        data[name] = {
            "snr_db": round(snr, 2),
            "lag_frames": lag,
            "frames": len(x),
            "bytes": (CACHE / name).stat().st_size,
        }
        print(name, data[name])
        assert snr > 18
save(probe / "comparison.json", data)
