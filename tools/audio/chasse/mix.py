"""Family bounces on a circular timeline. Gain staging is independent of the player."""
import json
import numpy as np
import soundfile as sf
from perform import HERE, WORK, S, N, R, BPM
from render import meter
from dsp import gain, effects

RECIPE = json.loads((HERE / "mix.json").read_text())
NAMES = dict(B="Basse", P="Percussions", H="Nappe", M="Couleur")


def print_wav(title,x):
    assert x.shape == (N,2) and np.isfinite(x).all() and np.max(np.abs(x)) < 1
    # Decorrelate TPDF seeds, including on the two full-resolution masters.
    rng = np.random.default_rng(S["seed"] + sum(map(ord,title)))
    with sf.SoundFile(WORK / (title+".wav"),"w",R,2,subtype="PCM_24") as f:
        for i in range(0,N,R):
            y = x[i:i+R]
            f.write(y + (rng.random(y.shape)-rng.random(y.shape)+.5)/8388608)


def family(key):
    x = np.zeros((N,2),"f")
    for name in S["families"][key]:
        with np.load(WORK / (name+".npz")) as take:
            x += take["audio"] * float(gain(RECIPE["tracks_db"][name]))
    # Every block is time-invariant. Provide a cycle's end for the impulse
    # response and dynamics. Repeat with extra history to check convergence.
    chain = RECIPE["buses"][key]
    assert all(fx["type"] in ("room","eq","highpass","compress","width","lowpass") for fx in chain)
    def bounce(tail, end):
        return effects(np.concatenate([x[-tail:], x[:end]]), chain, BPM)[tail:].astype("f")
    ref = bounce(4*R,R)
    y = bounce(3*R,N)
    assert np.max(abs(ref-y[:R])) < 2e-6
    y *= float(gain(RECIPE["master_db"]+(RECIPE["colour_db"] if key=="M" else 0)))
    print(key,round(float(meter(y)),2),round(float(abs(y).max()),4),flush=True)
    print_wav(key+"-"+NAMES[key],y)
    return y


def mix(reuse=False):
    base = np.zeros((N,2),"f")
    def stem(key):
        if not reuse:
            return family(key)
        return sf.read(WORK/(key+"-"+NAMES[key]+".wav"),dtype="float32")[0]
    for k in "BPH":
        base += stem(k)
    for name,x in (("Reglages",base),("Complet",base+stem("M"))):
        print(name,round(float(meter(x)),2),round(float(abs(x).max()),4),flush=True)
        print_wav("Chasse-croise_"+name,x)


if __name__=="__main__":
    mix()
