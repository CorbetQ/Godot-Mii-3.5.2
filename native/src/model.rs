//! Assemble the same face meshes, authored channel masks and body profiles used
//! in the editor. Geometry is already in world space when sent to GLES or GLB.
use crate::{Part, Texture};
use glam::{vec2, vec3, EulerRot, Mat4, Vec2, Vec3};
use image::RgbaImage;
use serde_json::Value;
use std::f32::consts::{FRAC_PI_2, TAU};

mod accessories;
mod body;
mod cache;
pub use cache::Cache;
mod data;
mod decals;
mod glb;
mod head;
mod piece;
mod rtx;
use data::*;
pub use glb::glb;
pub use piece::valid_glb;
pub use rtx::refine_rtx;

type Color = [f32; 4];
const WHITE: Color = [1.; 4];
fn rgb(c: u32) -> Color {
    [
        ((c >> 16) & 255) as f32 / 255.,
        ((c >> 8) & 255) as f32 / 255.,
        (c & 255) as f32 / 255.,
        1.,
    ]
}
fn hex(value: &Value) -> Option<Color> {
    let v = value.as_str()?.trim_start_matches('#');
    if v.len() == 3 || v.len() == 4 {
        let hex = u32::from_str_radix(v.get(..3)?, 16).ok()?;
        return Some(rgb(
            ((hex & 0xf00) << 8 | (hex & 0xf0) << 4 | hex & 0xf) * 17
        ));
    }
    if !(v.len() == 6 || v.len() == 8) {
        return None;
    }
    Some(rgb(u32::from_str_radix(v.get(..6)?, 16).ok()?))
}
fn texture(im: RgbaImage) -> Texture {
    Texture {
        width: im.width(),
        height: im.height(),
        rgba: im.into_raw(),
    }
}
fn trans(x: f32, y: f32, z: f32) -> Mat4 {
    Mat4::from_translation(vec3(x, y, z))
}
fn scale(x: f32, y: f32, z: f32) -> Mat4 {
    Mat4::from_scale(vec3(x, y, z))
}
fn uniform(s: f32) -> Mat4 {
    Mat4::from_scale(Vec3::splat(s))
}
fn rotate(x: f32, y: f32, z: f32) -> Mat4 {
    Mat4::from_euler(
        EulerRot::YXZ,
        y.to_radians(),
        x.to_radians(),
        z.to_radians(),
    )
}

/// Geometry exposed by the roaming residents. Two signed normalized bytes
/// per vertex carry the imported left/right arm and leg weights.
pub(crate) type LimbWeights = Vec<Vec<[i8; 2]>>;
#[derive(PartialEq, Eq)]
pub(crate) enum Detail {
    Full,
    Walking,
    Portrait,
}

struct Avatar<'a> {
    detail: Detail,
    weights: LimbWeights,
    cache: Option<&'a Cache>,
    data: &'a Value,
    read: &'a dyn Fn(&str) -> Option<Vec<u8>>,
    parts: Vec<Part>,
    v: [f32; 36],
}
impl Avatar<'_> {
    fn n(&self, k: &str) -> usize {
        let default = match k {
            "hair" | "hair_color" | "lip" | "brow_color" | "beard_color" => 1,
            "height" | "weight" => 64,
            "iris" => 8,
            "tips" => 35,
            "color" => 5,
            "eye_size" | "mouth_size" | "brow_size" | "eye_tall" | "mouth_tall" => 3,
            "brow_tall" => 1,
            "brow_rot" => 6,
            "brow_y" | "stache_y" | "glass_y" => 10,
            "eye_rot" | "nose_size" | "glass_size" | "stache_size" | "mole_size" => 4,
            "eye_gap" | "brow_gap" => 2,
            "eye_y" => 12,
            "nose_y" => 9,
            "mouth_y" => 13,
            "eyeshadow" => 100,
            _ => 0,
        };
        let value = &self.data[k];
        value
            .as_f64()
            .map(|n| n.clamp(0., 255.) as usize)
            .or_else(|| value.as_bool().map(|b| b as usize))
            .unwrap_or(default)
    }
    fn f(&self, k: &str) -> f32 {
        self.n(k) as f32
    }
    fn o(&self, k: &str) -> usize {
        self.data["outfit"][k]
            .as_f64()
            .unwrap_or(0.)
            .clamp(0., 255.) as usize
    }
    fn color(&self, k: &str) -> Color {
        if let Some(c) = hex(&self.data["custom"][k]) {
            return c;
        }
        let i = self.n(k);
        let pal: &[u32] = match k {
            "skin" => &SKIN,
            "color" => &FAVORITE,
            "hair_color" | "brow_color" | "beard_color" if i == 8 => return rgb(0x1e1a18),
            "eyeshadow" if i == 100 => return rgb(0x593024),
            _ => &COMMON,
        };
        rgb(*pal.get(i).unwrap_or(&pal[0]))
    }
    fn dye(&self, k: &str, fallback: Color) -> Color {
        hex(&self.data["outfit"][k]).unwrap_or(fallback)
    }
    fn shirt(&self) -> Color {
        self.dye("top", self.color("color"))
    }
    fn png(&self, path: &str) -> Option<RgbaImage> {
        if self.detail == Detail::Portrait && (path.ends_with("_Nrm") || path.ends_with("_Ocl")) {
            return None;
        }
        let load = || {
            let bytes = (self.read)(&format!("{path}.png"))?;
            image::load_from_memory_with_format(&bytes, image::ImageFormat::Png)
                .ok()
                .map(|im| im.into_rgba8())
        };
        match self.cache {
            Some(c) => c.png(path, load),
            None => load(),
        }
    }
    fn model(&mut self, path: &str, name: &str, color: Color, matrix: Mat4) -> Option<&mut Part> {
        let mut item = geo(
            &(self.read)(&format!("{path}.geo"))?,
            name,
            color,
            &[matrix],
        )?
        .into_iter()
        .next()?;
        if name == "glasses" || name == "skin" {
            for p in item.vertices.chunks_exact_mut(8) {
                p[6] *= 0.5;
            }
        }
        self.parts.push(item);
        self.parts.last_mut()
    }
}
fn blank(name: &str, color: Color) -> Part {
    Part {
        name: name.to_owned(),
        color,
        roughness: match name {
            "hair" | "beard" => 0.65,
            "frame" | "shoes" => 0.42,
            "shirt" | "pants" => 0.88,
            _ => 0.73,
        },
        metallic: 0.,
        vertices: Vec::new(),
        indices: Vec::new(),
        albedo: None,
        normal: None,
        orm: None,
    }
}
// Little-endian island GEO. Attributes are planar, bones are optional. Bounds
// are checked before allocation so a truncated packaged asset simply drops out.
fn geo(bytes: &[u8], name: &str, color: Color, bones: &[Mat4]) -> Option<Vec<Part>> {
    geo_rigged(bytes, name, color, bones, None)
}
fn geo_rigged(
    bytes: &[u8],
    name: &str,
    color: Color,
    bones: &[Mat4],
    mut weights: Option<&mut LimbWeights>,
) -> Option<Vec<Part>> {
    fn u(b: &[u8], i: usize) -> usize {
        u32::from_le_bytes(b[i..i + 4].try_into().unwrap()) as usize
    }
    fn f(b: &[u8], i: usize) -> f32 {
        f32::from_bits(u(b, i) as u32)
    }
    fn v3(b: &[u8], i: usize) -> Vec3 {
        vec3(f(b, i), f(b, i + 4), f(b, i + 8))
    }
    let mut b = bytes.get(4..)?;
    let count = u(bytes, 0);
    if !(1..=16).contains(&count) {
        return None;
    }
    let mut parts = Vec::new();
    let normals: Vec<_> = bones.iter().map(|m| m.inverse().transpose()).collect();
    for _ in 0..count {
        let h = b.get(..12)?;
        let (nv, ni, flags) = (u(h, 0), u(h, 4), u(h, 8));
        if nv > 200000 || ni > 1000000 || ni % 3 != 0 || flags > 3 {
            return None;
        }
        let skin = flags & 1 != 0;
        let joints = nv * (44 + if flags & 2 != 0 { 8 } else { 0 });
        let idx = joints + if skin { nv * 32 } else { 0 };
        b = b.get(12..)?;
        let block = b.get(..idx + 4 * ni)?;
        let mut p = blank(name, color);
        let mut limbs = Vec::new();
        if weights.is_some() && skin {
            limbs.reserve(nv);
        }
        p.vertices.reserve(nv * 8);
        for i in 0..nv {
            let at = v3(block, 12 * i);
            let normal = v3(block, 12 * (nv + i));
            let (mut point, mut direction) = (Vec3::ZERO, Vec3::ZERO);
            if skin && bones.len() > 1 {
                let mut influence = [0_f32; 2];
                for j in 0..4 {
                    let k = joints + 16 * i + j * 4;
                    let weight = f(block, k + 16 * nv);
                    if weight <= 0. {
                        continue;
                    }
                    let slot = u(block, k);
                    point += bones.get(slot)?.transform_point3(at) * weight;
                    direction += normals[slot].transform_vector3(normal) * weight;
                    if slot >= 2 && weights.is_some() {
                        let side = if slot % 2 == 0 { -1. } else { 1. };
                        influence[usize::from(slot >= 6)] += weight * side;
                    }
                }
                if weights.is_some() {
                    limbs.push(influence.map(|v| (127. * v.clamp(-1., 1.)).round() as i8));
                }
            } else {
                point = bones[0].transform_point3(at);
                direction = normals[0].transform_vector3(normal);
            }
            p.vertices.extend_from_slice(&point.to_array());
            p.vertices
                .extend_from_slice(&direction.normalize_or_zero().to_array());
            let k = nv * 24 + 8 * i;
            p.vertices
                .extend_from_slice(&[f(block, k), f(block, k + 4)]);
        }
        p.indices.reserve(ni);
        let mirrored = bones[0].determinant() < 0.;
        for k in (idx..idx + 4 * ni).step_by(12) {
            let (a, c, d) = (u(block, k), u(block, k + 4), u(block, k + 8));
            if a.max(c).max(d) >= nv {
                return None;
            }
            let face = if mirrored { [a, c, d] } else { [a, d, c] };
            p.indices.extend(face.map(|x| x as u32));
        }
        if let Some(w) = weights.as_deref_mut() {
            w.push(limbs)
        }
        parts.push(p);
        b = &b[block.len()..];
    }
    Some(parts)
}

pub fn build(avatar: &Value, read: &dyn Fn(&str) -> Option<Vec<u8>>) -> Vec<Part> {
    build_cached(avatar, read, None)
}
pub fn build_cached(
    avatar: &Value,
    read: &dyn Fn(&str) -> Option<Vec<u8>>,
    cache: Option<&Cache>,
) -> Vec<Part> {
    build_detail(avatar, read, cache, Detail::Full).0
}
pub(crate) fn build_detail(
    avatar: &Value,
    read: &dyn Fn(&str) -> Option<Vec<u8>>,
    cache: Option<&Cache>,
    detail: Detail,
) -> (Vec<Part>, LimbWeights) {
    let mut v = [
        12., 12., 0., 0., 0., 0., 0., 0., -1., 100., -1., -1., -1., 0., 0., 0., 0., 0., 0., 0., 0.,
        0., 0., 0., 100., 0., 0., 100., 0., 0., 0., 0., 0., 0., 0., 0.,
    ];
    match avatar["pose"].as_f64().unwrap_or(0.) as usize {
        1 => v[1] = 123.,
        2 => {
            v[0] = 123.;
            v[1] = 123.;
        }
        3 => {
            v[0] = 83.;
            v[1] = 83.;
        }
        _ => {}
    }
    if let Some(channels) = avatar["channels"].as_array() {
        for (out, x) in v.iter_mut().zip(channels) {
            if let Some(n) = x.as_f64() {
                *out = n.clamp(-360., 360.) as f32;
            }
        }
    }
    let mut a = Avatar {
        detail,
        weights: Vec::new(),
        cache,
        data: avatar,
        read,
        v,
        parts: Vec::new(),
    };
    let head = body::build(&mut a);
    head::build(&mut a, head);
    (a.parts, a.weights)
}

#[cfg(test)]
mod tests;
