"""Rebuild the RGB555 nearest-colour LUTs consumed by console_visuals.gd."""
from colorsys import hls_to_rgb
from pathlib import Path
from itertools import product

OUT = Path(__file__).resolve().parents[1] / 'mobile/art/retro'
# Shared background and eight triples drawn from a common 2C02 palette.
NES = [bytes.fromhex(c) for c in """
000000 666666 adadad ffffff 002a88 155fd9 64b0ff 003b00 008f32 5ce430
0057a4 0089a1 56e5ff 882a00 d75f00 ffb064 503000 a46800 ffea9e
8a0434 e40058 ff9298 440096 9328f0 ffdebb
""".split()]
# 16 ramps of 16 colours encoded as RGB555. Include softer complexion
# tones, darker warm browns and cool greys rather than a uniform RGB cube.
SNES = []
for angle, saturation in [(0,0),(210,.19),(22,.37),(23,.84),(41,.86),(9,.59),
                           (0,.86),(336,.81),(296,.66),(265,.8),(229,.78),
                           (207,.88),(179,.8),(151,.7),(105,.66),(66,.83)]:
    for level in range(16):
        rgb = hls_to_rgb(angle/360, level/15, saturation)
        SNES.append(tuple(round(round(v*31)*255/31) for v in rgb))

def write(name, palette):
    def closest(r,g,b):
        return min(palette, key=lambda x: 3*(x[0]-r)**2 + 5*(x[1]-g)**2 + 2*(x[2]-b)**2)
    values = [round(i*255/31) for i in range(32)]
    (OUT / name).write_bytes(b''.join(bytes(closest(r,g,b)) for b,g,r in product(values,repeat=3)))

if __name__ == '__main__':
    OUT.mkdir(exist_ok=True)
    write('nes.lut', NES)
    write('snes.lut', SNES)
