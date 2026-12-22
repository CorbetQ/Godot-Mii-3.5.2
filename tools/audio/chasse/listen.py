"""Generate a private, standalone two-stem Web Audio listening copy."""
from base64 import b64encode
import json
from pathlib import Path
import sys
import soundfile as sf
import numpy as np
from perform import HERE, ASSETS, S

def listener(target):
    doc = (HERE/'listen.html').read_text()
    for key in ('base','theme'):
        audio = ASSETS/f'chasse_{key}.ogg'
        doc = doc.replace('@'+key+'@',b64encode(audio.read_bytes()).decode())
    notes = [[e['start']/48000,e['name']] for e in S['chords']]
    sections = [v['title'] for v in S['sections']]
    x = sf.read(ASSETS/'chasse_base.ogg',dtype='float32')[0]
    x += sf.read(ASSETS/'chasse_theme.ogg',dtype='float32')[0]
    energy = np.sqrt(np.mean(x.reshape(200,-1)**2,axis=1))
    wave = ''.join(f'<path d="M{i*4+2} {32-h}v{2*h}"/>' for i,h in enumerate(np.rint(30*energy/energy.max()).astype(int)))
    target.write_text(doc.replace('@chords@',json.dumps(notes)).replace('@sections@',json.dumps(sections)).replace('@wave@',wave))

if __name__ == '__main__':
    listener(Path(sys.argv[1]))
