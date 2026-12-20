"""Interleave corresponding bars of two sets of masters at equal loudness."""

import base64, io, json, sys
from pathlib import Path
import numpy as np
import soundfile as sf
from render import RATE, meter, wav, OUT, gain, peak


def compare(previous):
    parts = []
    waveforms = []
    for name, beats in (("A", 16), ("B", 16), ("C", 16)):
        for path in (previous, OUT):
            n = round(beats * RATE * 60 / (96 if name == "C" else 128))
            x, rate = sf.read(path / (name + ".wav"), frames=n)
            assert rate == RATE and len(x) == n
            ramp = np.linspace(0, 1, round(RATE * 0.008))[:, None]
            x[: len(ramp)] *= ramp
            x[-len(ramp) :] *= ramp[::-1]
            x *= float(gain(-22 - meter(x)))
            assert peak(x) < -2
            print(name, path, round(float(meter(x)), 3))
            rms = np.sqrt(np.mean(x.reshape(80, -1) ** 2, axis=1))
            waveforms.append(
                np.clip(np.round(94 * np.sqrt(rms / rms.max())), 4, 94).astype(int).tolist()
            )
            parts.append(x)
            parts.append(np.zeros((RATE // 4, 2)))
    wav("Comparaison", np.vstack(parts[:-1]))
    buf = io.BytesIO()
    pcm, rate = sf.read(OUT / "Comparaison.wav", dtype="int32")
    sf.write(buf, pcm, rate, format="FLAC", subtype="PCM_24")
    data = buf.getvalue()
    page = Path(__file__).with_suffix(".html").read_text()
    (OUT / "Comparaison.html").write_text(
        page.replace("__PEAKS__", json.dumps(waveforms)).replace(
            "__AUDIO__", base64.b64encode(data).decode()
        )
    )


if __name__ == "__main__":
    compare(Path(sys.argv[1]))
