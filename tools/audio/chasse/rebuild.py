"""Rebuild just the interface score, never regenerate another project's score."""
from pathlib import Path
import argparse
import hashlib
import os
import subprocess
import sys

HERE = Path(__file__).resolve().parent
AUDIO = HERE.parent
ROOT = AUDIO.parents[1]


def protect():
    paths = [AUDIO/'score.json', AUDIO/'presets.json', HERE/'score.json', HERE/'score.mid']
    for name in ('mobile/art/hand','audio/like-you','mobile/art/like_you'):
        paths += [p for p in (ROOT/name).rglob('*') if p.is_file() and '__pycache__' not in p.parts]
    return {p:hashlib.sha256(p.read_bytes()).digest() for p in paths}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--offline',action='store_true',help='Only use verified local samples')
    args = parser.parse_args()
    saved = protect()
    os.environ.update(OPENBLAS_NUM_THREADS='1',OMP_NUM_THREADS='1')

    def run(file,*flags):
        print('>>>',file.name,*flags,flush=True)
        subprocess.run([sys.executable,'-B',file,*flags],cwd=ROOT,check=True)

    run(HERE/'compose.py','--check')
    run(AUDIO/'bank.py','--chasse',*(['--offline'] if args.offline else []))
    for job in ['perform','tuning','mix','encode']:
        run(HERE/(job+'.py'))
    run(AUDIO/'retro.py','--home-only')
    run(HERE/'packets.py')
    run(HERE/'review.py')
    run(HERE/'controls.py')
    run(AUDIO/'check.py')
    if saved != protect():
        raise RuntimeError('A protected score or recording changed during the build')
    print('Chassé-croisé OK')


if __name__ == '__main__':
    main()
