"""Stereo listening reels and level/null/duration checks outside the APK."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from scipy import signal
import soundfile as sf

from perform import HERE, WORK, ASSETS, N, R
from bank import CACHE, save, sha
from render import metrics
from mix import NAMES


def audio24(file):
    info = sf.info(file)
    assert (info.frames, info.channels, info.samplerate, info.subtype) == (N, 2, R, 'PCM_24')
    return sf.read(file, dtype='float32')[0]


def check_master(result):
    base = audio24(WORK/'Chasse-croise_Reglages.wav')
    result['master_reduced'] = metrics(base)
    residue = base.copy()
    for part in 'BPH':
        residue -= audio24(WORK/f'{part}-{NAMES[part]}.wav')
    # One independent triangular dither per stem and per master.
    result['BPH_residual_lsb24'] = round(float(abs(residue).max())*2**23, 3)
    assert result['BPH_residual_lsb24'] <= 7
    del residue
    full = audio24(WORK/'Chasse-croise_Complet.wav')
    result['master_full'] = metrics(full)
    residue = full - base - audio24(WORK/'M-Couleur.wav')
    result['M_residual_lsb24'] = round(float(abs(residue).max())*2**23, 3)
    assert result['M_residual_lsb24'] <= 5


def zones():
    read = lambda k: json.loads((CACHE/(k+'.json')).read_text())
    tuning, audit = read('intonation'), read('audit')
    manifest = json.loads((HERE/'manifest.json').read_text())
    files = {f['name']: f['sha256'] for f in manifest['downloads']}
    new = []
    for z in read('zones'):
        if z['source'] != manifest['id']:
            continue
        path = z['path']
        digest = files[Path(path).name]
        assert sha(CACHE/path) == digest
        cal = tuning[path]
        assert np.isfinite(cal['tune']) and abs(cal['tune']) <= 70
        new.append(dict(zone=z, sha256=digest, tuning=cal, audit=audit[path]))
    assert len(set(z['sha256'] for z in new)) == len(files)
    save(WORK/'zones-interface.json',new)


def verify(android=None):
    report = dict(source='MediaCodec' if android else 'FFmpeg', frames=N)
    check_master(report)
    zones()
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        paths, decoded = [], []
        for tag, title in [('base','Chasse-croise_Reglages'),('theme','M-Couleur')]:
            source = ASSETS/f'chasse_{tag}.ogg'
            target = (android or tmp)/(source.name+'.pcm')
            if not android:
                subprocess.run(['ffmpeg','-v','error','-i',source,'-f','s16le',target],check=True)
            data = np.fromfile(target,dtype='<i2').reshape(-1,2).astype('f') / 32768
            assert len(data)==N
            ref = audio24(WORK/(title+'.wav'))
            lag = [int(np.argmax(signal.correlate(ref[i:i+R,0],data[i:i+R,0],method='fft'))-R+1)
                   for i in [0,45*R,N-R]]
            assert lag==[0,0,0], lag
            report[tag] = dict(lag=lag, pcm_sha256=sha(target), vorbis_sha256=sha(source),
                               error_db=round(float(10*np.log10(np.sum((ref-data)**2)/np.sum(ref**2))),2))
            del ref
            if android:
                reference = tmp/(source.name+'.pcm')
                subprocess.run(['ffmpeg','-v','error','-i',source,'-f','s16le',reference],check=True)
                stereo = np.fromfile(reference,dtype='<i2').reshape(-1,2).astype('f')
                residual = data*32768 - stereo
                report[tag]['max_pcm16_error'] = int(abs(residual).max())
                report[tag]['decoder_snr_db'] = round(float(10*np.log10(
                    np.sum(stereo*stereo) / max(float(np.sum(residual*residual)), 1e-10))),2)
                assert report[tag]['max_pcm16_error'] <= 2
                del stereo, residual
            paths.append(target)
            decoded.append(data)
        source = HERE.parents[2]/'android/src/main/java/fr/corbetq/plaza/HomeMix.java'
        subprocess.run(['javac','--release','11','-d',tmp,source,HERE/'HomeReview.java'],check=True)
        report['transport'] = subprocess.check_output(
            ['java','-Xmx150m','-cp',tmp,'fr.corbetq.plaza.HomeReview',*paths,tmp],text=True).strip()
        base, theme = decoded
        for key,x in [('decoded_reduced',base),('decoded_full',base+theme)]:
            report[key] = metrics(x)
            report[key]['wrap_step'] = round(float(abs(x[-1]-x[0]).max()),6)
            report[key]['p99_step'] = round(float(np.quantile(abs(np.diff(x,axis=0)),.99)),6)
        for key,seconds in [('demo',50),('wrap',10)]:
            x = np.fromfile(tmp/(key+'.pcm'),dtype='<i2').reshape(-1,2)
            assert len(x)==seconds*R
            title = key + ('-android' if android else '')
            sf.write(WORK/(title+'.wav'),x,R,subtype='PCM_16')
            report[key] = metrics(x.astype('f')/32768)
            if key=='demo':
                assert np.array_equal(x[:18*R], (base[:18*R]+theme[:18*R])*32768)
                assert np.array_equal(x[19*R:38*R],base[19*R:38*R]*32768)
                assert np.array_equal(x[40*R:], (base[40*R:50*R]+theme[40*R:50*R])*32768)
            else:
                assert np.array_equal(x[5*R+R//2:6*R],base[R//2:R]*32768)
            subprocess.run(['ffmpeg','-v','error','-y','-i',WORK/(title+'.wav'),
                            '-b:a','192k',WORK/(title+'.mp3')],check=True)
    for entry in report.values():
        if isinstance(entry, dict) and 'true_peak' in entry:
            assert entry['true_peak'] < -1
    save(WORK/('review-'+report['source']+'.json'),report)
    print(json.dumps(report,indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--android',type=Path,help='directory produced by android-probe.sh')
    verify(parser.parse_args().android)
