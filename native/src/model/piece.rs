//! Private GLB accessory import. Decode only a bounded static subset directly
//! to draw surfaces. No scene instantiation, external resources or user paths.
use super::*;
use glam::Quat;
use sha2::{Digest, Sha256};

const MAX_FILE: usize = 5_000_000;
const MAX_TEXELS: usize = 2_097_152;
const MAX_INDICES: usize = 60_000;
const MAX_POINTS: usize = 240_000;

fn index(v: &Value) -> Option<usize> {
    usize::try_from(v.as_u64()?).ok()
}
fn number(v: &Value, name: &str, fallback: usize) -> Option<usize> {
    if let Some(n) = v.get(name) {
        index(n)
    } else {
        Some(fallback)
    }
}
fn vector<const N: usize>(v: &Value, name: &str, mut default: [f32; N]) -> Option<[f32; N]> {
    if let Some(raw) = v.get(name) {
        let array = raw.as_array()?;
        if array.len() != N {
            return None;
        }
        for (f, n) in default.iter_mut().zip(array) {
            *f = n.as_f64()? as f32;
            if !f.is_finite() {
                return None;
            }
        }
    }
    Some(default)
}
fn local(v: &Value) -> Option<Mat4> {
    let out = if v.get("matrix").is_some() {
        if ["rotation", "scale", "translation"]
            .iter()
            .any(|k| v.get(k).is_some())
        {
            return None;
        }
        Mat4::from_cols_array(&vector(v, "matrix", [0.; 16])?)
    } else {
        let q = Quat::from_array(vector(v, "rotation", [0., 0., 0., 1.])?);
        if (q.length_squared() - 1.).abs() > 0.01 {
            return None;
        }
        Mat4::from_scale_rotation_translation(
            Vec3::from_array(vector(v, "scale", [1.; 3])?),
            q.normalize(),
            Vec3::from_array(vector(v, "translation", [0.; 3])?),
        )
    };
    (out.row(3) == glam::Vec4::W && out.is_finite() && out.inverse().is_finite()).then_some(out)
}

fn container(data: &[u8]) -> Option<(Value, &[u8])> {
    let u =
        |offset: usize| u32::from_le_bytes(data[offset..offset + 4].try_into().unwrap()) as usize;
    if !(48..=MAX_FILE).contains(&data.len())
        || &data[..4] != b"glTF"
        || u(4) != 2
        || u(8) != data.len()
        || &data[16..20] != b"JSON"
    {
        return None;
    }
    let end = 20usize.checked_add(u(12))?;
    if end > 524288
        || end % 4 != 0
        || end + 8 >= data.len()
        || &data[end + 4..end + 8] != b"BIN\0"
        || u(end) != data.len() - end - 8
        || u(end) % 4 != 0
    {
        return None;
    }
    let doc: Value = serde_json::from_slice(&data[20..end]).ok()?;
    if doc["asset"]["version"] != "2.0" || doc["buffers"].as_array()?.len() != 1 {
        return None;
    }
    if [
        "extensionsRequired",
        "extensions",
        "animations",
        "skins",
        "cameras",
    ]
    .iter()
    .any(|key| doc.get(key).is_some())
    {
        return None;
    }
    if let Some(raw) = doc.get("extensionsUsed") {
        let ext = raw.as_array()?;
        if !ext.is_empty() && (ext.len() != 1 || ext[0] != "GODOT_single_root") {
            return None;
        }
    }
    for key in [
        "meshes",
        "nodes",
        "buffers",
        "bufferViews",
        "accessors",
        "images",
        "materials",
        "textures",
        "samplers",
        "scenes",
    ] {
        if let Some(items) = doc.get(key) {
            let items = items.as_array()?;
            if items.len() > 256
                || items.iter().any(|v| {
                    !v.is_object() || v.get("uri").is_some() || v.get("extensions").is_some()
                })
            {
                return None;
            }
        }
    }
    let size = index(&doc["buffers"][0]["byteLength"])?;
    if u(end).checked_sub(size)? > 3 {
        return None;
    }
    let bin = &data[end + 8..end + 8 + size];
    Some((doc, bin))
}

struct Attribute<'a> {
    values: &'a [u8],
    stride: usize,
    count: usize,
    kind: usize,
    components: usize,
    normalized: bool,
}
impl Attribute<'_> {
    fn float(&self, vertex: usize, axis: usize) -> Option<f32> {
        let start = vertex * self.stride;
        let f = match self.kind {
            5126 => {
                let k = start + axis * 4;
                f32::from_le_bytes(self.values[k..k + 4].try_into().ok()?)
            }
            5121 if self.normalized => self.values[start + axis] as f32 / 255.,
            5123 if self.normalized => {
                let k = start + axis * 2;
                u16::from_le_bytes(self.values[k..k + 2].try_into().ok()?) as f32 / 65535.
            }
            _ => return None,
        };
        (f.is_finite() && f.abs() < 1e9).then_some(f)
    }
    fn xyz(&self, i: usize) -> Option<Vec3> {
        if self.components != 3 || self.kind != 5126 {
            return None;
        }
        Some(vec3(
            self.float(i, 0)?,
            self.float(i, 1)?,
            self.float(i, 2)?,
        ))
    }
    fn read_index(&self, i: usize) -> Option<u32> {
        if self.components != 1 || self.normalized {
            return None;
        }
        let bytes = &self.values[i * self.stride..];
        Some(match self.kind {
            5121 => bytes[0] as u32,
            5123 => u16::from_le_bytes(bytes[..2].try_into().ok()?) as u32,
            5125 => u32::from_le_bytes(bytes[..4].try_into().ok()?),
            _ => return None,
        })
    }
}
fn view<'a>(bin: &'a [u8], v: &Value) -> Option<&'a [u8]> {
    if index(&v["buffer"])? != 0 {
        return None;
    }
    let start = number(v, "byteOffset", 0)?;
    let len = index(&v["byteLength"])?;
    if len == 0 {
        return None;
    }
    bin.get(start..start.checked_add(len)?)
}
fn attributes<'a>(doc: &Value, bin: &'a [u8]) -> Option<Vec<Attribute<'a>>> {
    let mut budget = MAX_POINTS;
    for v in doc["bufferViews"].as_array()? {
        view(bin, v)?;
    }
    let mut out = Vec::new();
    for a in doc["accessors"].as_array()? {
        if a.get("sparse").is_some() {
            return None;
        }
        let count = index(&a["count"])?;
        if !(1..=MAX_INDICES).contains(&count) {
            return None;
        }
        budget = budget.checked_sub(count)?;
        let v = doc["bufferViews"].get(index(&a["bufferView"])?)?;
        let components = match a["type"].as_str()? {
            "SCALAR" => 1,
            "VEC2" => 2,
            "VEC3" => 3,
            "VEC4" => 4,
            _ => return None,
        };
        let kind = index(&a["componentType"])?;
        let width = match kind {
            5121 => 1,
            5123 => 2,
            5125 | 5126 => 4,
            _ => return None,
        };
        let normalized = match a.get("normalized") {
            Some(f) => f.as_bool()?,
            None => false,
        };
        if normalized && width == 4 {
            return None;
        }
        let offset = number(a, "byteOffset", 0)?;
        let stride = number(v, "byteStride", width * components)?;
        if offset % width != 0 || stride < width * components || stride > 252 || stride % width != 0
        {
            return None;
        }
        let values = view(bin, v)?.get(offset..)?;
        if (count - 1) * stride + width * components > values.len() {
            return None;
        }
        out.push(Attribute {
            values,
            stride,
            count,
            kind,
            components,
            normalized,
        });
    }
    Some(out)
}

fn images(doc: &Value, bin: &[u8]) -> Option<Vec<RgbaImage>> {
    let mut out = Vec::new();
    let mut pixels = MAX_TEXELS;
    let mut compressed = MAX_FILE;
    if let Some(items) = doc.get("images") {
        for raw in items.as_array()? {
            if raw["mimeType"] != "image/png" {
                return None;
            }
            let item = doc["bufferViews"].get(index(&raw["bufferView"])?)?;
            let payload = view(bin, item)?;
            compressed = compressed.checked_sub(payload.len())?;
            if payload.len() < 33
                || &payload[..8] != b"\x89PNG\r\n\x1a\n"
                || &payload[12..16] != b"IHDR"
            {
                return None;
            }
            let w = u32::from_be_bytes(payload[16..20].try_into().ok()?);
            let h = u32::from_be_bytes(payload[20..24].try_into().ok()?);
            if !(1..=1024).contains(&w) || !(1..=1024).contains(&h) {
                return None;
            }
            pixels = pixels.checked_sub((w * h) as usize)?;
            let mut reader = image::ImageReader::with_format(
                std::io::Cursor::new(payload),
                image::ImageFormat::Png,
            );
            let mut limits = image::Limits::default();
            limits.max_image_width = Some(1024);
            limits.max_image_height = Some(1024);
            limits.max_alloc = Some(16 * 1024 * 1024);
            reader.limits(limits);
            let decoded = reader.decode().ok()?.into_rgba8();
            if decoded.dimensions() != (w, h) {
                return None;
            }
            out.push(decoded);
        }
    }
    if let Some(textures) = doc.get("textures") {
        for v in textures.as_array()? {
            out.get(index(&v["source"])?)?;
        }
    }
    Some(out)
}

fn material(
    doc: &Value,
    images: &[RgbaImage],
    surface: &Value,
    budget: &mut usize,
) -> Option<Part> {
    let mut p = blank("piece", WHITE);
    let Some(slot) = surface.get("material") else {
        return Some(p);
    };
    let mat = doc["materials"].get(index(slot)?)?;
    let pbr = &mat["pbrMetallicRoughness"];
    let mut color = vector(pbr, "baseColorFactor", WHITE)?;
    for v in &mut color[..3] {
        let x = v.clamp(0., 1.);
        *v = if x <= 0.0031308 {
            x * 12.92
        } else {
            1.055 * x.powf(1. / 2.4) - 0.055
        };
    }
    color[3] = color[3].clamp(0., 1.);
    p.color = color;
    p.roughness = (pbr["roughnessFactor"].as_f64().unwrap_or(1.) as f32).clamp(0., 1.);
    p.metallic = (pbr["metallicFactor"].as_f64().unwrap_or(1.) as f32).clamp(0., 1.);
    for (field, slot) in [
        (&pbr["baseColorTexture"], &mut p.albedo),
        (&mat["normalTexture"], &mut p.normal),
        (&pbr["metallicRoughnessTexture"], &mut p.orm),
    ] {
        if field.is_null() {
            continue;
        }
        if number(field, "texCoord", 0)? != 0 {
            return None;
        }
        let tex = doc["textures"].get(index(&field["index"])?)?;
        let im = images.get(index(&tex["source"])?)?;
        *budget = budget.checked_sub((im.width() * im.height()) as usize)?;
        *slot = Some(texture(im.clone()));
    }
    Some(p)
}

fn geometry(
    p: &mut Part,
    s: &Value,
    at: Mat4,
    attrs: &[Attribute],
    vertices: &mut usize,
    indices: &mut usize,
) -> Option<()> {
    if number(s, "mode", 4)? != 4 || s.get("extensions").is_some() || s.get("targets").is_some() {
        return None;
    }
    let a = s["attributes"].as_object()?;
    let position = attrs.get(index(a.get("POSITION")?)?)?;
    let count = position.count;
    *vertices = vertices.checked_sub(count)?;
    for field in a.values() {
        if attrs.get(index(field)?)?.count != count {
            return None;
        }
    }
    let normal = match a.get("NORMAL") {
        Some(v) => Some(attrs.get(index(v)?)?),
        None => None,
    };
    let uv = match a.get("TEXCOORD_0") {
        Some(v) => Some(attrs.get(index(v)?)?),
        None => None,
    };
    if let Some(i) = s.get("indices") {
        let ix = attrs.get(index(i)?)?;
        *indices = indices.checked_sub(ix.count)?;
        for k in 0..ix.count {
            let i = ix.read_index(k)?;
            if i as usize >= count {
                return None;
            }
            p.indices.push(i);
        }
    } else {
        *indices = indices.checked_sub(count)?;
        p.indices.extend(0..count as u32);
    }
    if p.indices.len() % 3 != 0 {
        return None;
    }
    if at.determinant() < 0. {
        for tri in p.indices.chunks_exact_mut(3) {
            tri.swap(0, 2);
        }
    }
    let inv = at.inverse().transpose();
    if !inv.is_finite() {
        return None;
    }
    for i in 0..count {
        let pos = at.transform_point3(position.xyz(i)?);
        if !pos.is_finite() || pos.abs().max_element() > 1e8 {
            return None;
        }
        let n = if let Some(nn) = normal {
            inv.transform_vector3(nn.xyz(i)?).try_normalize()?
        } else {
            Vec3::ZERO
        };
        let uv = if let Some(uv) = uv {
            if uv.components != 2 {
                return None;
            }
            vec2(uv.float(i, 0)?, uv.float(i, 1)?)
        } else {
            Vec2::ZERO
        };
        p.vertices
            .extend_from_slice(&[pos.x, pos.y, pos.z, n.x, n.y, n.z, uv.x, uv.y]);
    }
    if normal.is_none() {
        let mut per_vertex = vec![Vec3::ZERO; count];
        for tri in p.indices.chunks_exact(3) {
            let point = |i: usize| Vec3::from_slice(&p.vertices[tri[i] as usize * 8..]);
            let n = (point(1) - point(0))
                .cross(point(2) - point(0))
                .normalize_or_zero();
            for &i in tri {
                per_vertex[i as usize] += n;
            }
        }
        for (v, n) in p.vertices.chunks_exact_mut(8).zip(per_vertex) {
            v[3..6].copy_from_slice(&n.try_normalize().unwrap_or(Vec3::Z).to_array());
        }
    }
    Some(())
}

fn parse(data: &[u8]) -> Option<Vec<Part>> {
    let (doc, bin) = container(data)?;
    let attrs = attributes(&doc, bin)?;
    let nodes = doc["nodes"].as_array()?;
    let meshes = doc["meshes"].as_array()?;
    if !(1..=24).contains(&meshes.len()) || !(1..=64).contains(&nodes.len()) {
        return None;
    }
    for mesh in meshes {
        if !(1..=12).contains(&mesh["primitives"].as_array()?.len()) {
            return None;
        }
    }
    let mut parent = vec![None; nodes.len()];
    let mut transforms = Vec::new();
    for (i, node) in nodes.iter().enumerate() {
        transforms.push(local(node)?);
        if let Some(children) = node.get("children") {
            for c in children.as_array()? {
                if parent.get_mut(index(c)?)?.replace(i).is_some() {
                    return None;
                }
            }
        }
    }
    let images = images(&doc, bin)?;
    let (mut pixels, mut vertices, mut indices) = (MAX_TEXELS, MAX_POINTS, MAX_INDICES);
    let mut scene = Vec::new();
    let (mut lo, mut hi) = (Vec3::splat(f32::INFINITY), Vec3::splat(f32::NEG_INFINITY));
    for (i, n) in nodes.iter().enumerate() {
        let mut at = transforms[i];
        let mut j = i;
        let mut depth = 0;
        while let Some(k) = parent[j] {
            depth += 1;
            if depth > 16 {
                return None;
            }
            at = transforms[k] * at;
            j = k;
        }
        let Some(mesh) = n.get("mesh") else {
            continue;
        };
        let mesh = meshes.get(index(mesh)?)?;
        for s in mesh["primitives"].as_array()? {
            let mut p = material(&doc, &images, s, &mut pixels)?;
            geometry(&mut p, s, at, &attrs, &mut vertices, &mut indices)?;
            for v in p.vertices.chunks_exact(8) {
                let q = Vec3::from_slice(v);
                lo = lo.min(q);
                hi = hi.max(q);
            }
            scene.push(p);
        }
    }
    let extent = (hi - lo).max_element();
    if !extent.is_finite() || extent < 1e-5 {
        return None;
    }
    let centre = (hi + lo) * 0.5;
    for p in &mut scene {
        for v in p.vertices.chunks_exact_mut(8) {
            let q = (Vec3::from_slice(v) - centre) / extent;
            v[..3].copy_from_slice(&q.to_array());
        }
    }
    Some(scene)
}

/// Validate and decode exactly the same static subset used by the renderer.
pub fn valid_glb(data: &[u8]) -> bool {
    parse(data).is_some()
}

pub(super) fn attach(a: &mut Avatar, head: Mat4, jersey: Mat4) {
    let Some(id) = a.data["outfit"]["model"]
        .as_str()
        .filter(|s| s.len() == 64 && s.bytes().all(|c| c.is_ascii_hexdigit()))
    else {
        return;
    };
    let id = id.to_ascii_lowercase();
    let Some(raw) = (a.read)(&format!("pieces/{id}.glb")) else {
        return;
    };
    if raw.len() > MAX_FILE || format!("{:x}", Sha256::digest(&raw)) != id {
        return;
    }
    let Some(mut parts) = parse(&raw) else {
        return;
    };
    let anchor = a.o("anchor").min(2);
    let span = [1.38, 0.323, 0.67][anchor];
    let pivot = [
        vec3(0., 0.734, 0.),
        vec3(0., 0.714, 0.282),
        vec3(0., 0.706, -0.337),
    ][anchor];
    let adjustment = |key: &str, mid: f32| {
        (a.data["outfit"][key].as_f64().unwrap_or(mid as f64) as f32 - mid).clamp(-mid, mid)
    };
    let shift = vec3(0., adjustment("rise3d", 50.), adjustment("depth3d", 50.))
        * if anchor == 0 { 0.014 } else { 0.006 };
    let yaw = adjustment("turn3d", 180.) + if anchor == 2 { 180. } else { 0. };
    let size = span * (1. + adjustment("size3d", 75.) * 0.01);
    let mount = if anchor == 0 { head } else { jersey }
        * Mat4::from_translation(pivot + shift)
        * rotate(0., yaw, 0.)
        * uniform(size);
    for p in &mut parts {
        if anchor == 0 {
            p.name = "hat".to_owned();
        }
        body::transformed(p, 0, mount);
    }
    a.parts.extend(parts);
}
