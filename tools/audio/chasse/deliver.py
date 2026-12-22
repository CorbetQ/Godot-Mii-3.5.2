"""Lossless stems for a DAW. All tracks start at frame zero in every archive."""
import argparse
import io
import subprocess
import zipfile
from pathlib import Path
import numpy as np
import soundfile as sf
from perform import HERE, WORK, S, R, N
from mix import NAMES


def deliver(folder):
    folder.mkdir(exist_ok=True,parents=True)
    for title in ('Complet','Reglages'):
        file = 'Chasse-croise_'+title+'.wav'
        (folder/file).write_bytes((WORK/file).read_bytes())
        subprocess.run(['ffmpeg','-v','error','-y','-i',WORK/file,'-b:a','224k',folder/(title+'.mp3')],check=True)
    for key,name in [('demo.mp3','Demo-50s.mp3'),('wrap.mp3','Raccord.mp3')]:
        (folder/name).write_bytes((WORK/key).read_bytes())
    (folder/'Chasse-croise.mid').write_bytes((HERE/'score.mid').read_bytes())

    def flac(out,name,pcm):
        assert pcm.shape == (N,2)
        buf=io.BytesIO()
        sf.write(buf,pcm,R,format='FLAC',subtype='PCM_24')
        buf.seek(0)
        decoded,rate=sf.read(buf,dtype='int32')
        assert rate==R and np.array_equal(decoded,pcm)
        out.writestr(name+'.flac',buf.getvalue())

    with zipfile.ZipFile(folder/'Familles-HD.zip','w') as archive:
        for group,name in NAMES.items():
            label = group+'-'+name
            flac(archive,label,sf.read(WORK/(label+'.wav'),dtype='int32')[0])
    with zipfile.ZipFile(folder/'Instruments-HD.zip','w') as archive:
        for index,name in enumerate(S['tracks']):
            with np.load(WORK/(name+'.npz')) as file:
                x = file['audio']
            assert np.max(abs(x)) < 1
            # Final PCM reduction on export only. Leave digital rests at zero.
            rng=np.random.default_rng(S['seed']+index)
            pcm = np.zeros(x.shape,'int32')
            for i in range(0,N,R):
                y=x[i:i+R]
                noise=rng.random(y.shape)-rng.random(y.shape)
                pcm[i:i+R] = np.rint(y*8388608 + noise*(y!=0)).astype('int32') << 8
            flac(archive,f'{index+1:02d}-{name}',pcm)
        archive.write(HERE/'mix.json','mix.json')
        archive.write(HERE/'score.mid','Chasse-croise.mid')


if __name__ == '__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('folder',type=Path)
    deliver(cli.parse_args().folder)
