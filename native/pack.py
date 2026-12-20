"""Stage the same signed-off facial resources as the mobile editor for Rust.

Usage: python3 native/pack.py <APK assets root>. No network or third-party modules.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "mods/Timimimi.Mii/Assets/Mii"
MOBILE = ROOT / "mobile"


def mesh(raw):
    """Convert the single, identity-transform primitives used here to island GEO."""
    magic, version, length, size, kind = struct.unpack_from("<4sIIII", raw)
    if (magic, version, length, kind) != (b"glTF", 2, len(raw), 0x4E4F534A):
        raise ValueError("Unsupported GLB")
    meta = json.loads(raw[20 : 20 + size])
    payload = raw[28 + size :]
    (node,) = meta["nodes"]
    if set(node) - {"name", "mesh"}:
        raise ValueError("Unexpected node transform")
    (primitive,) = meta["meshes"][node["mesh"]]["primitives"]
    attrs = primitive["attributes"]

    def field(index, kind, component, step):
        accessor = meta["accessors"][index]
        view = meta["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        if (accessor["type"], accessor["componentType"], view.get("byteStride", step)) != (
            kind, component, step
        ):
            raise ValueError("Unexpected GLB attribute format")
        return payload[start : start + step * accessor["count"]]

    vertex = field(attrs["POSITION"], "VEC3", 5126, 12)
    normal = field(attrs["NORMAL"], "VEC3", 5126, 12)
    nv = len(vertex) // 12
    uv = field(attrs["TEXCOORD_0"], "VEC2", 5126, 8) if "TEXCOORD_0" in attrs else bytes(nv * 8)
    indices = field(primitive["indices"], "SCALAR", 5123, 2)
    ni = len(indices) // 2
    # Godot's source arrays use clockwise triangles, GLB uses counterclockwise.
    triangles = struct.iter_unpack("<HHH", indices)
    out = b"".join(struct.pack("<III", a, c, b) for a, b, c in triangles)
    return struct.pack("<IIII", 1, nv, ni, 0) + vertex + normal + uv + bytes(nv * 12) + out


def pack(dest):
    classic = dest / "portraits"
    classic.mkdir(parents=True, exist_ok=True)
    found = json.loads((ROOT / "native/portraits.json").read_text()).items()
    if not found:
        raise ValueError("Missing portrait catalog")
    for name, digest in found:
        is_glb = name.endswith(".glb")
        folder = "AFLResHigh_2_3_" + ("shape" if is_glb else "texture")
        raw = (ASSETS / folder / name).read_bytes()
        if hashlib.sha256(raw).hexdigest() != digest:
            raise ValueError(f"Portrait digest mismatch: {name}")
        if is_glb:
            (classic / name).with_suffix(".geo").write_bytes(mesh(raw))
        else:
            (classic / name).write_bytes(raw)
    count = len(found)
    for group in ("island", "face", "hair", "wardrobe"):
        path = dest / "art/collection" / group
        path.mkdir(parents=True, exist_ok=True)
        location = ROOT / "native/src/model" if group == "wardrobe" else MOBILE / "art/collection"
        with zipfile.ZipFile(location / f"{group}.pack") as archive:
            for name in archive.namelist():
                if Path(name).name != name or not name.endswith((".png", ".geo", ".json")):
                    continue
                (path / name).write_bytes(archive.read(name))
                count += 1
    print(f"Staged {count} Mii components in {dest}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    pack(parser.parse_args().destination)
