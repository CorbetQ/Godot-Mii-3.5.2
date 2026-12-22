"""Compile a single BAL1 note bank and print masters using the Android player."""
import argparse
import collections
import json
import math
from pathlib import Path
import struct
import subprocess as sp
import sys
import numpy as np
import soundfile as sf
from voices import sample, soft_layer
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0,str(HERE.parent))
from render import meter, CACHE

MIX = json.loads((HERE / "mix.json").read_text())
SCORE = json.loads((HERE / "score.json").read_text())
INST = list(MIX["desk"])
LABELS = MIX["labels"]
N, R = SCORE["frames"], SCORE["rate"]
WORK = CACHE / SCORE["id"]
BANK = ROOT / "android/src/main/res/raw/neighbors.bin"
ENGINE = ROOT / "android/src/main/java/fr/corbetq/plaza/PlazaDance.java"
BUS = [0,1,2,3,4,5,6,6,7,7]


def prepare():
    WORK.mkdir(exist_ok=True,parents=True)
    sp.run(["javac","-encoding","UTF-8","-d",str(WORK),str(ENGINE),str(HERE/"BalPrint.java")],check=True)


def bank():
    assert N == 4608000 and R == 48000 and LABELS == SCORE["labels"]
    assert len(MIX["thresholds"]) == 8 and MIX["thresholds"][0]==0
    assert all(x < y for x,y in zip(MIX["thresholds"],MIX["thresholds"][1:]))
    # An event common to several arrangements must be sounding only once.
    union = collections.defaultdict(int)
    for i, notes in enumerate(SCORE["versions"]):
        for note in notes:
            assert not union[tuple(note)] & (1<<i)
            union[tuple(note)] |= 1<<i
    sizes, packed, active = {}, bytearray(), []
    for (t,name,key,length,v,art),mask in sorted(union.items()):
        root = 4*((key+2)//4)
        src = name,root,art,soft_layer(name,v)
        step = 2 ** ((key-root)/12)
        cfg = MIX["desk"][name]
        rel = round(R*.001*cfg["release_ms"]*(1 if art=="long" or name=="bell" else .76))
        idx = list(sizes).index(src) if src in sizes else len(sizes)
        sizes[src] = max(sizes.get(src,0), math.ceil((length+rel)*step)+4)
        active += [(t,1),(t+length+rel+480,-1)]
        amp = 10**(cfg["db"]/20)*(v/80)**1.35
        # The accordion steps forward when switching to cantabile.
        if name=="accordion" and art=="long" and v>=70:
            amp *= 1.24
        l,r = (amp*math.sqrt(.5*(1+sign*cfg["pan"])) for sign in (-1,1))
        packed.extend(struct.pack(">iiiHBBdfff",t,length,rel,mask,INST.index(name),idx,step,l,r,amp*cfg["send"]))
    assert np.cumsum([x[1] for x in sorted(active)]).max() < 60
    out = bytearray(struct.pack(">4sI8H11fII",b'BAL1',N,*MIX["thresholds"],*([1]*10),
                                MIX["room_s"],len(sizes),len(union)))
    rng = np.random.default_rng(907)
    for src,n in sizes.items():
        x = sample(*src[:3],soft=src[3])
        assert len(x)>=n and np.abs(x).max()<1, (src,n,len(x))
        dither = rng.random(n)-rng.random(n)
        out.extend(struct.pack(">i",n))
        out.extend(np.rint(32768*x[:n]+dither).astype(">i2").tobytes())
    out.extend(packed)
    print("BAL1",len(out),"octets,",len(sizes),"prises,",len(union),"événements uniques",flush=True)
    return out


def render(asset, population, skip=N, frames=N, solo=-1, changes=()):
    assert skip%480==0 and frames%480==0
    args = [asset,population,solo,skip,frames]
    for sec,p in changes:
        at = round(sec*R)+skip
        assert at%480==0 and skip<=at<skip+frames
        args += [at,p]
    p = sp.run(["java","-Xmx120m","-cp",str(WORK),"fr.corbetq.plaza.BalPrint",*map(str,args)],
               capture_output=True)
    if p.returncode:
        raise RuntimeError(p.stderr.decode())
    x=np.frombuffer(p.stdout,dtype="<f4").reshape(-1,2)
    assert len(x)==frames and np.isfinite(x).all()
    log = p.stderr.decode().splitlines()
    return x,json.loads(log[-1]),log[:-1]


def bounce(asset,i,solo=-1):
    return render(asset,MIX["thresholds"][BUS[i]],skip=2*N if i in (6,8) else N,solo=solo)[0]


def compile_bank():
    blob=bank()
    dry=WORK/"calibration.bin"
    dry.write_bytes(blob)
    amps=[]
    for i,tag in enumerate(LABELS):
        x=bounce(dry,i)
        level=float(meter(x))
        amp=min(10**((MIX["target_lufs"][i]-level)/20),.64/float(abs(x).max()))
        print(tag,round(level,2),"→",round(level+20*math.log10(amp),2),flush=True)
        amps.append(amp)
    struct.pack_into(">10f",blob,24,*amps)
    BANK.write_bytes(blob)
    (WORK/"trim.json").write_text(json.dumps(amps,indent=2))


def masters(stems=False):
    for i,tag in enumerate(LABELS):
        x=bounce(BANK,i)
        path=WORK/(tag+".flac")
        assert abs(x).max()<.94
        sf.write(path,x,R,subtype="PCM_24")
        print(tag,round(float(meter(x)),2),path.stat().st_size,flush=True)
        if stems:
            sub=WORK/"stems"/tag
            sub.mkdir(parents=True,exist_ok=True)
            total=np.zeros_like(x)
            used={e[1] for e in SCORE["versions"][i]}
            for j,name in enumerate(INST):
                if name not in used: continue
                audio=bounce(BANK,i,j)
                sf.write(sub/(name+".flac"),audio,R,subtype="PCM_24")
                total+=audio
            assert np.max(abs(total-x))<1e-5


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--stems",action="store_true")
    p.add_argument("--use-bank",action="store_true")
    p.add_argument("--bank-only",action="store_true")
    a=p.parse_args()
    prepare()
    if not a.use_bank: compile_bank()
    if not a.bank_only: masters(a.stems)
