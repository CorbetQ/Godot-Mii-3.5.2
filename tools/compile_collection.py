"""Pack supplied Collada meshes and PNGs for Godot. Requires Python 3, numpy and Pillow.

Arguments are paths to local component ZIPs. FBX twins are not runtime assets.
No scene nodes, animation scripts, file references or external URLs are imported.
"""
from pathlib import Path
import argparse
import collections
import re
import struct
import xml.etree.ElementTree as ET
import zipfile
import numpy as np


def joint(name):
    side = int(name.endswith('_L'))
    if name.startswith(('Arm_2', 'Wrist', 'Item_Wrist')):
        return 4 + side
    if name.startswith('Arm_1'):
        return 2 + side
    if name.startswith(('Leg_2', 'Ankle', 'Toe')):
        return 8 + side
    if name.startswith(('Leg_1', 'Skirt')):
        return 6 + side
    return int(name in ['Waist', 'Skl_Root', 'Root'])


def skin_data(root, geom):
    ref = '#' + geom.get('id')
    skin = root.find(f'.//skin[@source="{ref}"]')
    table = {n.get('sid'): joint(n.get('name')) for n in root.findall('.//node')}
    joints = np.array([table[j] for j in skin.findtext('.//Name_array').split()])
    weights = np.fromstring(skin.findall('source/float_array')[-1].text, sep=' ')
    sizes = np.fromstring(skin.findtext('vertex_weights/vcount'), dtype=int, sep=' ')
    pairs = np.fromstring(skin.findtext('vertex_weights/v'), dtype=int, sep=' ').reshape(-1, 2)
    influence = np.zeros((len(sizes), 10))
    np.add.at(influence, (np.repeat(np.arange(len(sizes)), sizes), joints[pairs[:, 0]]), weights[pairs[:, 1]])
    ids = np.argsort(-influence, axis=1)[:, :4]
    factors = np.take_along_axis(influence, ids, axis=1)
    assert np.all(factors.sum(axis=1) > 0)
    return ids, factors / factors.sum(axis=1, keepdims=True)


def array(source):
    stride = int(source.find('.//accessor').get('stride'))
    return np.fromstring(source.findtext('float_array'), sep=' ').reshape(-1, stride)


def geometry(root, geom, cloth, unit=1.0):
    mesh = geom.find('mesh')
    sources = {'#' + s.get('id'): array(s) for s in mesh.findall('source')}
    sources['#' + mesh.find('vertices').get('id')] = sources[mesh.find('vertices/input').get('source')]
    for tri in mesh.findall('triangles'):
        inputs = tri.findall('input')
        stride = max(int(item.get('offset')) for item in inputs) + 1
        corners = np.fromstring(tri.findtext('p'), dtype=int, sep=' ').reshape(-1, stride)
        unique, order = np.unique(corners, axis=0, return_inverse=True)
        order = order.reshape(-1, 3)[:, [0, 2, 1]]  # Godot clockwise
        attrs = {}
        for item in inputs:
            key = item.get('semantic')
            index = unique[:, int(item.get('offset'))]
            if key == 'VERTEX':
                vi = index
            if key == 'TEXCOORD' and item.get('set') == '2':
                key = 'UV2'
            attrs.setdefault(key, sources[item.get('source')][index])
        pos, normal = attrs['VERTEX'], attrs['NORMAL']
        # Z-up, -Y towards the camera, in the bind pose.
        pos = pos[:, [0, 2, 1]] * [unit, unit, -unit]
        normal = normal[:, [0, 2, 1]] * [1, 1, -1]
        uv = attrs.get('TEXCOORD', np.zeros((len(pos), 2)))[:, :2].copy()
        uv[:, 1] = 1 - uv[:, 1]
        color = attrs.get('COLOR', np.ones_like(pos))[:, :3]
        assert np.isfinite(pos).all() and len(pos) and len(order)
        buf = struct.pack('<III', len(pos), order.size, int(cloth) | (2 if 'UV2' in attrs else 0))
        for data in [pos, normal, uv, color]:
            buf += data.astype('<f4').tobytes()
        if 'UV2' in attrs:
            uv2 = attrs['UV2'][:, :2].copy()
            uv2[:, 1] = 1 - uv2[:, 1]
            buf += uv2.astype('<f4').tobytes()
        if cloth:
            ids, factors = skin_data(root, geom)
            buf += ids[vi].astype('<i4').tobytes() + factors[vi].astype('<f4').tobytes()
        yield buf + order.astype('<i4').tobytes()


def model(raw, cloth, key):
    root = ET.fromstring(raw)
    for node in root.iter():
        node.tag = node.tag.split('}')[-1]
    chunks = []
    for geom in root.findall('.//geometry'):
        name = geom.get('name')
        if key.startswith(('MiiHead', 'MiiNose')):
            suffix = 'Mask' if name.startswith('Mask') else ('Line' if name.startswith('NoseLine') else '')
            items = list(geometry(root, geom, False))
            yield key + suffix + '.geo', struct.pack('<I', len(items)) + b''.join(items)
            continue
        if 'Softmesh' in name:
            continue  # simulation cage
        chunks.extend(geometry(root, geom, cloth))
    if key.startswith(('MiiHead', 'MiiNose')):
        return
    if not chunks:
        raise ValueError('Missing triangles')
    yield key + '.geo', struct.pack('<I', len(chunks)) + b''.join(chunks)


def compile_pack(paths, out):
    counts = collections.Counter()
    with zipfile.ZipFile(out, 'w') as pack:
        for path in sorted(paths):
            with zipfile.ZipFile(path) as src:
                for name in sorted(src.namelist()):
                    p = Path(name)
                    if p.suffix.lower() not in ['.png', '.dae']:
                        continue
                    if p.stem.endswith('_UVSplit'):
                        # The unsplit head already contains both UV channels.
                        if name.replace('_UVSplit', '') not in src.NameToInfo:
                            raise ValueError(name)
                        continue
                    if p.parent.name == 'MiiParts_Split':
                        # Verify that split textures duplicate the packed RGBA channels.
                        from PIL import Image
                        from io import BytesIO
                        match = re.fullmatch(r'(.+?)(?:_([1234]))?', p.stem)
                        rgba = Image.open(BytesIO(src.read("MiiParts/"+match[1]+".png")))
                        channel = Image.open(BytesIO(src.read(name)))
                        possible = [int(match[2])-1] if match[2] else [0, 1]
                        if not any(np.array_equal(np.asarray(rgba)[:, :, i], np.asarray(channel)[:, :, 0]) for i in possible):
                            raise ValueError(name)
                        counts['split'] += 1
                        continue
                    data = src.read(name)
                    prefix = 'lo/' if '_Lo/' in name else ''
                    if p.suffix.lower() == '.dae':
                        entries = model(data, p.stem.startswith('Cloth'), p.stem)
                    else:
                        entries = [(prefix + p.name, data)]
                    for key, blob in entries:
                        if key in pack.NameToInfo:
                            raise ValueError(key)
                        pack.writestr(zipfile.ZipInfo(key), blob, compress_type=zipfile.ZIP_DEFLATED)
                    counts[p.suffix] += 1
    print(out, counts, out.stat().st_size)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archives', type=Path, nargs='+')
    parser.add_argument('-o', '--out', type=Path, default=Path('mobile/art/collection/island.pack'))
    args = parser.parse_args()
    compile_pack(args.archives, args.out)
