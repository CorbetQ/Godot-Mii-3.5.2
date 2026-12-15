"""Compile the owner-supplied Mii folder. See docs/2.0.5 for usage."""
from collections import defaultdict, Counter
from pathlib import Path
import argparse
from io import BytesIO
import json
import re
import struct
from tempfile import TemporaryDirectory
from xml.etree import ElementTree as ET
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

import numpy as np
from PIL import Image
from compile_collection import compile_pack, geometry


def collect_meshes(file, body):
    tree = ET.parse(file)
    for n in tree.iter():
        n.tag = n.tag.rsplit('}', 1)[-1]
    chunks = defaultdict(list)
    for geom in tree.findall('.//geometry'):
        name = geom.get('name')
        if 'Softmesh' in name:
            continue
        key = name.split('__')[0] if body else file.stem
        if key == 'BodyHip' and 'Socks' in name:
            key = 'BodyBriefs'
        if not body and 'Decoration' in name:
            key += '_Deco'
        chunks[key].extend(geometry(tree, geom, body, unit=1 if body else 100))
    for key, items in chunks.items():
        if items:
            yield key + '.geo', struct.pack('<I', len(items)) + b''.join(items)


def merge_maps(channels, scale=None):
    """Combine the greyscale masks in one GPU texture per hair section."""
    bands = []
    size = None
    for name in ['Mim', 'Mim_2', 'Mim_3', 'Mgh', 'Mgh_2', 'Msk']:
        if name in channels:
            with Image.open(channels[name]) as im:
                if not size or im.width * im.height > size[0] * size[1]:
                    size = im.size
    if not size:
        return
    if scale:
        size = tuple(max(1, i // scale) for i in size)
    for key, default in [('Mim', 255), ('Mim_2', 0), ('Mim_3', 155), ('Mgh', 0)]:
        channel = Image.new('L', size, default)
        if key in channels:
            with Image.open(channels[key]) as im:
                channel = im.getchannel(0).resize(size, Image.Resampling.BILINEAR)
        bands.append(channel)
    for extra in ['Mgh_2', 'Msk']:
        if extra in channels:
            with Image.open(channels[extra]) as im:
                layer = im.getchannel(0).resize(size, Image.Resampling.BILINEAR)
                bands[3] = Image.fromarray(np.maximum(np.asarray(layer), np.asarray(bands[3])))
    data = BytesIO()
    Image.merge('RGBA', bands).save(data, format='PNG')
    return data.getvalue()


def compile_hair(source, output):
    counts = Counter()
    maps = defaultdict(dict)
    def write(key, data):
        if key in pack.NameToInfo:
            raise ValueError(f'Duplicate entry {key}')
        pack.writestr(ZipInfo(key), data, compress_type=ZIP_DEFLATED, compresslevel=6)
    with ZipFile(output, 'w') as pack:
        for path in sorted(source.rglob('*')):
            if not path.is_file():
                continue
            root = path.relative_to(source).parts[0]
            hair = root.startswith('MiiHair')
            body = path.name == 'BodyBaseDefault.dae'
            if path.suffix == '.dae' and (body or hair):
                for name, data in collect_meshes(path, body):
                    write(name, data)
                    counts['surfaces'] += 1
                counts['model'] += 1
            if path.suffix != '.png':
                continue
            if hair:
                low = path.parent.name.endswith('_Lo')
                match = re.fullmatch(r'(.+)_(Mim(?:_[23])?|Mgh(?:_2)?|Nrm|Msk)', path.stem)
                if not match:
                    raise ValueError(path.name)
                key, role = match.groups()
                maps[key, low][role] = path
            elif (root.startswith(('BodyBaseDefault_', 'Dummy_')) and path.parent == source) or root == 'MiiFaceMaskPos':
                write(path.name, path.read_bytes())
            else:
                continue
            counts['png'] += 1
        for key in sorted({s[0] for s in maps}):
            for low in [False, True]:
                channels = maps.get((key, low))
                fallback = low and not channels
                if fallback:
                    channels = maps[key, False]
                if not channels:
                    continue
                prefix = 'lo/' if low else ''
                pixels = merge_maps(channels, 2 if fallback else None)
                if pixels:
                    write(prefix + key + '.png', pixels)
                if 'Nrm' in channels:
                    write(prefix + key + '_Nrm.png', channels['Nrm'].read_bytes())
        names = set(pack.namelist())
        # Keep the original file identifiers, including holes in the legacy set.
        catalog = {}
        for group in ['All', 'AllLegacy', 'Front', 'Back', 'Parts']:
            regex = re.compile('MiiHair' + group + r'(\d{3})(?:_(?:Upper|Middle|Lower)\w+)?\.geo')
            catalog[group] = sorted({int(m[1]) for n in names if (m := regex.fullmatch(n))})
        write('catalog.json', json.dumps(catalog, separators=(',', ':')).encode())
    print('Available styles', {k: len(v) for k, v in catalog.items()})
    print(output, counts, output.stat().st_size)


def compile_archive(source, target):
    """Make all three packs from the full Mii ZIP, keeping FBX and source files out of the APK."""
    # Preserve the order of the original 2.0.4 component archives.
    groups = {
        'island': ('MiiGlass', 'MiiBeard', 'BodyBaseDefault_Lo', 'MiiEar', 'Cloth', 'ClothTexDefault'),
        'face': ('MiiHead', 'MiiParts', 'MiiNose'),
    }
    target.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=target) as folder, ZipFile(source) as src:
        work = Path(folder)
        files = [p for p in src.namelist() if not p.endswith('/')]
        if len(set(files)) != len(files) or src.testzip() is not None:
            raise ValueError('Duplicate entry or corrupt ZIP')
        types = Counter(Path(name).suffix for name in files)
        if types != {'.dae': 1217, '.fbx': 1217, '.png': 4974}:
            raise ValueError(f'Expected the complete Mii archive, found {types}')
        for name in files:
            parts = name.split('/')
            if parts[0] != 'Mii' or any(n in ('', '.', '..') or ':' in n or chr(92) in n for n in parts):
                raise ValueError(f'Invalid path {name}')
            if name.endswith('.dae') and name[:-4]+'.fbx' not in src.NameToInfo:
                raise ValueError(f'Missing FBX twin for {name}')
            if name.endswith('.fbx') or name == 'Mii/#Tag-TL_LTD.png':
                continue
            if len(parts)==2 or parts[1].startswith('MiiHair') or parts[1]=='MiiFaceMaskPos':
                path = work / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(src.read(name))
            elif not any(parts[1] in folders for folders in groups.values()):
                raise ValueError(f'Unknown group {name}')
        # Reuse the split-channel checks and deterministic order of the component compiler.
        for group, folders in groups.items():
            archives = []
            for index, component in enumerate(folders):
                archive = work / f'{index:02d}-{component}.zip'
                with ZipFile(archive, 'w') as dst:
                    for name in files:
                        if name.startswith('Mii/'+component+'/') and not name.endswith('.fbx'):
                            dst.writestr(name[4:], src.read(name))
                archives.append(archive)
            compile_pack(archives, work / (group+'.pack'))
        compile_hair(work / 'Mii', work / 'hair.pack')
        for pack in work.glob('*.pack'):
            pack.replace(target / pack.name)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, help='Full ZIP (all packs), or extracted Mii directory (hair only)')
    parser.add_argument('-o', '--out', type=Path, default=Path('mobile/art/collection'), help='Output directory')
    args = parser.parse_args()
    if args.source.is_file():
        compile_archive(args.source, args.out)
    else:
        if not (args.source / 'MiiHairParts' / 'MiiHairPartsLocator.dae').is_file():
            parser.error('Expected a complete Mii directory')
        args.out.mkdir(parents=True, exist_ok=True)
        compile_hair(args.source, args.out / 'hair.pack')
