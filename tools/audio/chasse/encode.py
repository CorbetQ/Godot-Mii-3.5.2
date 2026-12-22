"""Measure both encodings from the same programme, without changing stem gains."""
import shutil
import subprocess
import numpy as np
import soundfile as sf
from scipy import signal
from perform import ASSETS, WORK, N, R
from bank import save, sha
from render import decode, metrics

BITRATE=160
NAMES=("base","theme")


def encode():
    ASSETS.mkdir(exist_ok=True, parents=True)
    stats={}
    for rate in (128,160,192):
        folder=WORK/str(rate)
        folder.mkdir(exist_ok=True)
        stats[str(rate)] = info = {}
        for track,title in zip(NAMES,("Chasse-croise_Reglages","M-Couleur")):
            out=folder/("chasse_"+track+".ogg")
            master=WORK/(title+".wav")
            subprocess.run(["ffmpeg","-v","error","-y","-i",master,"-map_metadata","-1",
                "-c:a","libvorbis","-b:a",f"{rate}k","-fflags","+bitexact","-flags:a","+bitexact",str(out)],check=True)
            data=decode(out)
            assert data.shape == (N,2) and sf.info(out).samplerate == R
            src=sf.read(master,dtype='float32')[0]
            # Test independent windows on both sides of the wrap, not just timestamps.
            lag=[]
            for i in [0,R*45,N-R]:
                x=src[i:i+R,0]
                y=data[i:i+R,0]
                lag.append(int(np.argmax(signal.correlate(x,y,method='fft'))-(R-1)))
            assert lag==[0,0,0],lag
            error=10*np.log10(np.sum((src-data)**2)/np.sum(src**2))
            info[track]=dict(bytes=out.stat().st_size,sha256=sha(out),frames=len(data),
                             error_db=round(float(error),2),lag=lag)
            print(rate,track,out.stat().st_size,round(error,2),lag,flush=True)
            if rate==BITRATE:
                shutil.copyfile(out,ASSETS/out.name)
        info["bytes"]=sum(info[t]["bytes"] for t in NAMES)
    save(WORK/"encodings.json",stats)


if __name__ == "__main__":
    encode()
