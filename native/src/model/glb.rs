//! glTF 2.0 binary export of the exact assembled pose. No references to the
//! device, source paths, original photo, avatar profile, or external images.
use super::*;
use image::{codecs::png::PngEncoder, ExtendedColorType, ImageEncoder};
use serde_json::json;

const LIMIT: usize = 32 * 1024 * 1024;

#[derive(Default)]
struct Scene {
    binary: Vec<u8>,
    views: Vec<Value>,
    accessors: Vec<Value>,
    meshes: Vec<Value>,
    materials: Vec<Value>,
    images: Vec<Value>,
    textures: Vec<Value>,
}

fn pad(b: &mut Vec<u8>, byte: u8) {
    while b.len() % 4 != 0 {
        b.push(byte)
    }
}
fn u32le(b: &mut Vec<u8>, v: usize) {
    b.extend_from_slice(&(v as u32).to_le_bytes())
}
fn linear(c: f32) -> f32 {
    if c <= 0.04045 {
        c / 12.92
    } else {
        ((c + 0.055) / 1.055).powf(2.4)
    }
}

// Compute the exported tangent frame after mirroring, posing and resizing.
// Consumers that do not calculate tangents still get the authored normal maps.
fn tangents(p: &Part) -> Vec<[f32; 4]> {
    let mut basis = vec![(Vec3::ZERO, Vec3::ZERO); p.vertices.len() / 8];
    let load = |i: usize| {
        let v = &p.vertices[i * 8..];
        (Vec3::from_slice(v), Vec2::from_slice(&v[6..]))
    };
    for tri in p.indices.chunks_exact(3) {
        let [a, b, c] = [tri[0] as usize, tri[1] as usize, tri[2] as usize];
        let (origin, uv) = load(a);
        let (v1, u1) = load(b);
        let (v2, u2) = load(c);
        let (u1, u2) = (u1 - uv, u2 - uv);
        let det = u1.perp_dot(u2);
        if det.abs() < 1e-10 {
            continue;
        }
        let (d1, d2) = (v1 - origin, v2 - origin);
        let t = (d1 * u2.y - d2 * u1.y) / det;
        let s = (d2 * u1.x - d1 * u2.x) / det;
        for i in [a, b, c] {
            basis[i].0 += t;
            basis[i].1 += s;
        }
    }
    basis
        .into_iter()
        .zip(p.vertices.chunks_exact(8))
        .map(|((t, s), v)| {
            let n = Vec3::from_slice(&v[3..]).try_normalize().unwrap_or(Vec3::Z);
            let t = (t - n * n.dot(t))
                .try_normalize()
                .unwrap_or_else(|| n.any_orthonormal_vector());
            [t.x, t.y, t.z, if n.cross(t).dot(s) < 0. { -1. } else { 1. }]
        })
        .collect()
}

impl Scene {
    fn png(&mut self, tex: &Texture) -> Option<Value> {
        if tex.width == 0
            || tex.height == 0
            || tex.width > 8192
            || tex.height > 8192
            || tex.rgba.len() != tex.width as usize * tex.height as usize * 4
        {
            return None;
        }
        pad(&mut self.binary, 0);
        let offset = self.binary.len();
        PngEncoder::new(&mut self.binary)
            .write_image(&tex.rgba, tex.width, tex.height, ExtendedColorType::Rgba8)
            .ok()?;
        let image = self.images.len();
        self.images
            .push(json!({"bufferView":self.views.len(),"mimeType":"image/png"}));
        self.views
            .push(json!({"buffer":0,"byteOffset":offset,"byteLength":self.binary.len()-offset}));
        self.textures.push(json!({"source":image,"sampler":0}));
        Some(json!({"index":image}))
    }
    fn material(&mut self, p: &Part) -> Option<Value> {
        let [r, g, b, a] = p.color;
        let mut mat = json!({
            "name":p.name,"doubleSided":true,
            "pbrMetallicRoughness":{
                "baseColorFactor":[linear(r),linear(g),linear(b),a],
                "roughnessFactor":p.roughness,"metallicFactor":p.metallic,
            },
        });
        if let Some(im) = &p.albedo {
            mat["pbrMetallicRoughness"]["baseColorTexture"] = self.png(im)?;
            if im.rgba.chunks_exact(4).any(|p| p[3] != 255) {
                mat["alphaMode"] = json!("BLEND");
            }
        }
        if a < 1. {
            mat["alphaMode"] = json!("BLEND");
        }
        if let Some(im) = &p.normal {
            mat["normalTexture"] = self.png(im)?;
        }
        if let Some(im) = &p.orm {
            let map = self.png(im)?;
            mat["occlusionTexture"] = map.clone();
            mat["pbrMetallicRoughness"]["metallicRoughnessTexture"] = map;
        }
        Some(mat)
    }
    fn push(&mut self, p: &Part) -> Option<()> {
        let nv = p.vertices.len() / 8;
        let ni = p.indices.len();
        if nv == 0
            || p.vertices.len() != 8 * nv
            || ni == 0
            || ni % 3 != 0
            || p.indices.iter().any(|&i| i as usize >= nv)
        {
            return None;
        }
        let stride = if p.normal.is_some() { 48 } else { 32 };
        if nv * stride + ni * 4 + self.binary.len() > LIMIT {
            return None;
        }
        let mut min = Vec3::splat(f32::INFINITY);
        let mut max = Vec3::splat(f32::NEG_INFINITY);
        pad(&mut self.binary, 0);
        let offset = self.binary.len();
        let basis = p.normal.as_ref().map(|_| tangents(p));
        for (i, v) in p.vertices.chunks_exact(8).enumerate() {
            if v.iter().any(|x| !x.is_finite()) {
                return None;
            }
            let point = Vec3::from_slice(v);
            min = min.min(point);
            max = max.max(point);
            let normal = Vec3::from_slice(&v[3..]).try_normalize().unwrap_or(Vec3::Z);
            for f in point
                .to_array()
                .into_iter()
                .chain(normal.to_array())
                .chain(v[6..8].iter().copied())
            {
                self.binary.extend_from_slice(&f.to_le_bytes());
            }
            if let Some(t) = basis.as_ref() {
                for f in t[i] {
                    self.binary.extend_from_slice(&f.to_le_bytes());
                }
            }
        }
        let view = self.views.len();
        self.views.push(json!({"buffer":0,"byteOffset":offset,"byteLength":stride*nv,"byteStride":stride,"target":34962}));
        self.views.push(
            json!({"buffer":0,"byteOffset":self.binary.len(),"byteLength":4*ni,"target":34963}),
        );
        for i in &p.indices {
            self.binary.extend_from_slice(&i.to_le_bytes())
        }
        let start = self.accessors.len();
        for (byte, kind) in [(0, "VEC3"), (12, "VEC3"), (24, "VEC2")] {
            self.accessors.push(json!({"bufferView":view,"byteOffset":byte,"componentType":5126,"count":nv,"type":kind}));
        }
        self.accessors[start]["min"] = json!(min.to_array());
        self.accessors[start]["max"] = json!(max.to_array());
        self.accessors
            .push(json!({"bufferView":view+1,"componentType":5125,"count":ni,"type":"SCALAR"}));
        let mut attributes = json!({"POSITION":start,"NORMAL":start+1,"TEXCOORD_0":start+2});
        if basis.is_some() {
            attributes["TANGENT"] = json!(self.accessors.len());
            self.accessors.push(json!({"bufferView":view,"byteOffset":32,"componentType":5126,"count":nv,"type":"VEC4"}));
        }
        let mat = self.material(p)?;
        if self.binary.len() > LIMIT {
            return None;
        }
        self.meshes.push(json!({"name":p.name,"primitives":[{
            "attributes":attributes,
            "indices":start+3,"material":self.materials.len()
        }]}));
        self.materials.push(mat);
        Some(())
    }
    fn finish(self) -> Vec<u8> {
        let mut nodes =
            vec![json!({"name":"Mii","children":(1..=self.meshes.len()).collect::<Vec<_>>()})];
        nodes.extend(
            self.meshes
                .iter()
                .enumerate()
                .map(|(i, m)| json!({"name":m["name"],"mesh":i})),
        );
        let mut root = json!({
            "asset":{"generator":"Mii Plaza","version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],
            "nodes":nodes, "meshes":self.meshes, "accessors":self.accessors,
            "bufferViews":self.views,"buffers":[{"byteLength":self.binary.len()}],
            "materials":self.materials,
        });
        if !self.textures.is_empty() {
            root["images"] = Value::Array(self.images);
            root["textures"] = Value::Array(self.textures);
            root["samplers"] = json!([{"wrapS":33071,"wrapT":33071}]);
        }
        let mut text = serde_json::to_vec(&root).expect("glTF document contains JSON values only");
        let mut bin = self.binary;
        pad(&mut text, b' ');
        pad(&mut bin, 0);
        let size = 28 + text.len() + bin.len();
        if size > LIMIT {
            return Vec::new();
        }
        let mut glb = Vec::with_capacity(size);
        glb.extend_from_slice(b"glTF");
        u32le(&mut glb, 2);
        u32le(&mut glb, size);
        u32le(&mut glb, text.len());
        glb.extend_from_slice(b"JSON");
        glb.extend_from_slice(&text);
        u32le(&mut glb, bin.len());
        glb.extend_from_slice(b"BIN\0");
        glb.extend_from_slice(&bin);
        glb
    }
}

/// Empty on missing geometry, incompatible inputs or an oversized export.
pub fn glb(parts: &[Part]) -> Vec<u8> {
    if parts.is_empty() {
        return Vec::new();
    }
    let mut scene = Scene::default();
    for p in parts {
        if scene.push(p).is_none() {
            return Vec::new();
        }
    }
    scene.finish()
}
