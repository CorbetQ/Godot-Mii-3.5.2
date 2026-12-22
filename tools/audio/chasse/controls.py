"""Conservative peak bound, UI cues and narrow-band mono listening copy."""
import numpy as np
from scipy import signal
import soundfile as sf
from perform import WORK, ASSETS, R
from render import metrics
from bank import save


def check():
    cues={}
    for file in sorted((ASSETS.parent/'hand').glob('*.wav')):
        cue,rate=sf.read(file,dtype='float32')
        assert rate==R and cue.ndim==1
        cues[file.stem]=cue
    x=sf.read(WORK/'demo.wav',dtype='float32')[0]
    for t,name in [(12,'adjust'),(18,'adjust'),(32,'adjust'),(38,'back'),(45,'back')]:
        cue=cues[name]
        x[t*R:t*R+len(cue)]+=cue[:,None]
    worst=max(np.abs(signal.resample_poly(c,4,1)).max() for c in cues.values())
    result={'max_cue':float(worst),'navigation':metrics(x)}
    # Linear gain always lies between the two orchestration endpoints.
    # Bound the individual channels including the absolute FIR contributions
    # of 4x interpolation for any instant inside a smooth 25k+ frame ramp.
    base=sf.read(ASSETS/'chasse_base.ogg',dtype='float32')[0]
    theme=sf.read(ASSETS/'chasse_theme.ogg',dtype='float32')[0]
    peak=0
    for ch in range(2):
        for i in range(0,len(base),R):
            pos=np.arange(i-20,i+R+20)%len(base)
            a=signal.resample_poly(base[pos,ch],4,1)
            b=signal.resample_poly(theme[pos,ch],4,1)
            peak=max(peak,np.max((abs(a)+abs(b))[80:-80]))
    # smoothstep slope <= 1.5 / 25000 per frame, FIR support 10 input
    # frames on either side, L1 per phase < 3. Include PCM16 rounding.
    allowance=3*(11*1.5/25000*np.max(abs(theme))+3/32768)
    result['all_gains_with_one_cue_dbtp_bound']=round(float(20*np.log10(peak+allowance+worst)),2)
    assert result['all_gains_with_one_cue_dbtp_bound'] < -1
    mono=signal.sosfilt(signal.butter(2,[280,6500],btype='bandpass',fs=R,output='sos'),x.mean(axis=1))
    sf.write(WORK/'mobile-mono.wav',mono,R,subtype='PCM_16')
    save(WORK/'controls.json',result)
    print(result)


if __name__ == '__main__':
    check()
