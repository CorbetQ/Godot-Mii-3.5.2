//! Optional close-up geometry. This runs on the assembled, posed meshes so
//! the crowd, saves, imported assets and exported models stay untouched.
use super::{Part, Vec3, SLEEVE, TOP};
use std::collections::HashMap;

// Limit additional triangles for the whole photo, including guests.
const EXTRA_TRIANGLES: usize = 64_000;

/// Upgrade the silhouettes first, then the wardrobe. No new draw calls.
pub fn refine_rtx(parts: &mut [Part]) {
    let mut budget = EXTRA_TRIANGLES;
    // In a group each avatar's skin comes before its own painted mask.
    // Infer its direction from the transformed normals, even in a tilted pose.
    for batch in parts.split_inclusive_mut(|p| p.name == "mask") {
        let front = batch
            .last()
            .filter(|p| p.name == "mask")
            .map_or(Vec3::ZERO, |p| {
                p.vertices
                    .chunks_exact(8)
                    .map(|v| Vec3::from_slice(&v[3..]))
                    .sum::<Vec3>()
                    .normalize_or_zero()
            });
        for p in batch {
            let (limit, paint) = match p.name.as_str() {
                "nose" => (0.0007, Vec3::ZERO),
                "skin" => (0.008, front),
                "hair" | "beard" => (0.008, Vec3::ZERO),
                "ear" => (0.003, Vec3::ZERO),
                _ => continue,
            };
            refine(p, &mut budget, limit, paint);
        }
    }
    for p in parts {
        if matches!(p.name.as_str(), "shirt" | "pants" | "shoes" | "cloth") {
            refine(p, &mut budget, 0.003, Vec3::ZERO);
        }
    }
}

fn refine(p: &mut Part, budget: &mut usize, limit: f32, paint: Vec3) {
    let triangles = p.indices.len() / 3;
    if !(8..=5200).contains(&triangles)
        || p.indices.len() != triangles * 3
        || !p.vertices.len().is_multiple_of(8)
        || p.indices
            .iter()
            .any(|&i| i as usize >= p.vertices.len() / 8)
    {
        return;
    }
    if rings(p) {
        garment(p, budget);
    } else if triangles * 3 <= *budget {
        // Leave the user's 12x12 artwork of disconnected pixel quads intact.
        if p.name == "shirt" && p.vertices.len() == triangles * 16 {
            return;
        }
        subdivide(p, limit, paint);
        *budget -= triangles * 3;
    }
}

fn vertex(v: &[f32], i: usize) -> Vec3 {
    Vec3::from_slice(&v[i * 8..])
}

// Midpoint of the cubic Bézier edge whose two controls are projected
// onto the endpoint tangent planes. Keep creases, caps and long skinny
// triangles flat when their normals cannot define a plausible surface.
fn midpoint(a: &[f32], b: &[f32], limit: f32, paint: Vec3) -> Vec3 {
    let pa = Vec3::from_slice(a);
    let pb = Vec3::from_slice(b);
    let na = Vec3::from_slice(&a[3..]);
    let nb = Vec3::from_slice(&b[3..]);
    let d = pb - pa;
    let chord = (pa + pb) * 0.5;
    let da = d.dot(na);
    let db = d.dot(nb);
    if na.dot(nb) < 0.45 || da * db >= 0. || (da + db).powi(2) > 0.04 * d.length_squared() {
        return chord;
    }
    let lift = (nb * db - na * da) * 0.125;
    // The independently painted eyebrows and eyes lie <1 mm off some
    // faces. Round only the jawline and silhouette, fading into the front.
    let clearance = ((0.55 - (na + nb).dot(paint) * 0.5) * 2.5).clamp(0., 1.);
    chord + lift.clamp_length_max(limit * clearance)
}

fn subdivide(p: &mut Part, limit: f32, paint: Vec3) {
    // Split each indexed edge exactly once. Keep open borders linear so
    // disconnected UV islands and hard normals cannot open visible cracks.
    let mut edges = HashMap::with_capacity(p.indices.len() / 2);
    let v = &mut p.vertices;
    v.reserve(p.indices.len() * 4);
    let mut indices = Vec::with_capacity(p.indices.len() * 4);
    for tri in p.indices.chunks_exact(3) {
        let [a, b, c] = [tri[0], tri[1], tri[2]];
        let [x, y, z] = [(a, b), (b, c), (c, a)].map(|(i, j)| {
            let key = (i.min(j), i.max(j));
            let left = &v[8 * i as usize..][..8];
            let right = &v[8 * j as usize..][..8];
            if let Some(&k) = edges.get(&key) {
                let pos = midpoint(left, right, limit, paint);
                v[k as usize * 8..][..3].copy_from_slice(&pos.to_array());
                k
            } else {
                let k = (v.len() / 8) as u32;
                let mut m: [f32; 8] = std::array::from_fn(|j| (left[j] + right[j]) * 0.5);
                let n = Vec3::from_slice(&m[3..]).normalize_or(Vec3::from_slice(&left[3..]));
                m[3..6].copy_from_slice(&n.to_array());
                v.extend(m);
                edges.insert(key, k);
                k
            }
        });
        indices.extend([a, x, z, x, b, y, z, y, c, x, y, z]);
    }
    p.indices = indices;
}

// Only resample the exact 24-sided topology produced by body::form.
// Each row has an extra copy of its first point with u=1 for the UV seam.
const SIDES: usize = 48;
const STRIDE: usize = SIDES + 1;
fn rings(p: &Part) -> bool {
    let n = p.vertices.len() / 8;
    (50..=400).contains(&n)
        && n.is_multiple_of(25)
        && p.indices.len() == (n / 25 - 1) * 144
        && p.indices.chunks_exact(6).enumerate().all(|(i, tri)| {
            let t = (i + i / 24) as u32;
            tri == [t, t + 1, t + 25, t + 25, t + 1, t + 26]
        })
}

#[derive(Clone, Copy)]
enum Profile {
    Torso,
    Sleeve,
    Trouser,
    Cuff,
    Smooth,
}

impl Profile {
    // Sewing lines and tension folds in the garment's own coordinates,
    // independent of pose or camera. No vertex noise on printed emblems.
    fn relief(self, row: f32, s: f32, c: f32) -> f32 {
        fn ridge(x: f32) -> f32 {
            (1. - x * x).max(0.).powi(3)
        }
        let fold = |x: f32| ridge(x) - 0.65 * ridge(x - 0.68);
        match self {
            Self::Torso => {
                let loose = ridge((row - 7.) * 0.22);
                let drape = ridge((s - 0.55) * 4.) + ridge((s + 0.72) * 4.);
                0.004 * fold(row - 5.3 - s * 0.72 + c * 0.4) * s.abs()
                    + loose * (0.003 * drape - 0.0014 * ridge(c * 5.))
            }
            Self::Sleeve => {
                0.0032 * fold(row - 2.5 + 0.6 * c) + 0.0025 * fold(row - 5.4 - s * 0.58) * c.abs()
            }
            Self::Trouser => {
                let fade = ridge((row - 2.5) * 0.4);
                0.0033 * fold((row - 1. - 0.31 * s) * 1.5)
                    + 0.0028 * fold(row - 2.25 + 0.42 * s) * c.abs()
                    - 0.0018 * ridge(c * 4.8) * fade
            }
            Self::Cuff => 0.0014 * ridge((row - 1.5) * 2.) - 0.001 * ridge((row - 1.25) * 4.),
            Self::Smooth => 0.,
        }
    }
}

fn garment(p: &mut Part, budget: &mut usize) {
    let v = &p.vertices;
    let rows = v.len() / 200;
    let width = vertex(v, 6).distance(vertex(v, 18));
    let (surface, steps) = match (p.name.as_str(), rows) {
        ("shirt", n) if n == TOP.len() => (Profile::Torso, 3),
        ("shirt", n) if n == SLEEVE.len() && width > 0.03 => (Profile::Sleeve, 3),
        ("pants", 7) => (Profile::Trouser, 4),
        ("shirt" | "pants", 4) if width > 0.03 => (Profile::Cuff, 4),
        ("pants", 4) => (Profile::Smooth, 1),
        ("skin", 13) | ("ear", 13) | ("shoes", 6 | 9) => (Profile::Smooth, 1),
        _ => return,
    };
    let end = (rows - 1) * steps;
    let extra = end * SIDES * 2 - p.indices.len() / 3;
    if extra > *budget {
        return;
    }
    *budget -= extra;
    let mut out = Vec::with_capacity((end + 1) * STRIDE * 8);
    let mut triangles = Vec::with_capacity(end * SIDES * 6);

    // Every section is an ellipse transformed by the already posed arm,
    // leg or torso. The half-step correction restores its exact radius.
    let center = |row: usize| (vertex(v, row * 25) + vertex(v, row * 25 + 12)) * 0.5;
    let sample = |row: usize, k: usize| {
        let i = row * 25 + k / 2;
        if k.is_multiple_of(2) {
            vertex(v, i)
        } else {
            let middle = (vertex(v, i) + vertex(v, i + 1)) * 0.5;
            middle + (middle - center(row)) * 0.008_628_96 // sec(π/24) - 1
        }
    };
    let angles: [_; SIDES] =
        std::array::from_fn(|k| (std::f32::consts::TAU * k as f32 / SIDES as f32).sin_cos());
    for j in 0..=end {
        let row = j / steps;
        let next = (row + 1).min(rows - 1);
        let t = (j % steps) as f32 / steps as f32;
        let axis = center(row).lerp(center(next), t);
        for k in 0..STRIDE {
            let i = k % SIDES;
            let mut xyz = sample(row, i).lerp(sample(next, i), t);
            let (s, c) = angles[i];
            xyz += (xyz - axis).normalize_or_zero() * surface.relief(row as f32 + t, s, c);
            out.extend(xyz.to_array());
            out.extend([
                0.,
                0.,
                0.,
                k as f32 / SIDES as f32,
                1. - j as f32 / end as f32,
            ]);
            if j < end && k < SIDES {
                let a = (j * STRIDE + k) as u32;
                let b = a + STRIDE as u32;
                triangles.extend([a, a + 1, b, b, a + 1, b + 1]);
            }
        }
    }

    // Differentiate the final deformed surface, wrapping through the seam.
    for j in 0..=end {
        for k in 0..STRIDE {
            let at = j * STRIDE + k;
            let dx = vertex(&out, j * STRIDE + (k + 1) % SIDES)
                - vertex(&out, j * STRIDE + (k + SIDES - 1) % SIDES);
            let dy = vertex(&out, (j + 1).min(end) * STRIDE + k)
                - vertex(&out, j.saturating_sub(1) * STRIDE + k);
            let src = (j / steps * 25 + k / 2) * 8;
            let n = dx.cross(dy).normalize_or(Vec3::from_slice(&v[src + 3..]));
            out[at * 8 + 3..][..3].copy_from_slice(&n.to_array());
        }
    }
    p.vertices = out;
    p.indices = triangles;
}

#[test]
fn curvature_fades_before_the_painted_eyes() {
    let a = [-0.1, 0., 0., -0.28, 0., 0.96];
    let b = [0.1, 0., 0., 0.28, 0., 0.96];
    assert_eq!(midpoint(&a, &b, 0.008, Vec3::Z), Vec3::ZERO);
    let jaw = midpoint(&a, &b, 0.008, Vec3::Y);
    assert!(jaw.z > 0. && jaw.z <= 0.008);
}
