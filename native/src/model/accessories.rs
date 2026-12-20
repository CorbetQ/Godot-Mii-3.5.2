//! Original wardrobe designs, with their local fit computed from the actual
//! transformed skull and locks, before the translucent face is added.
use super::*;

const RES: &str = "art/collection/wardrobe";
const SWATCH: [[u32; 2]; 17] = [
    [0x36539e, 0xffffff],
    [0xe1a34b, 0xd44045],
    [0xd42d54, 0xffcca3],
    [0xa2654d, 0xffe7c2],
    [0x385073, 0xffac80],
    [0x915537, 0xffca56],
    [0x218ba6, 0xfff8db],
    [0xe53253, 0xfff6d8],
    [0xefad34, 0x0a9899],
    [0xe36a8e, 0xfff3d4],
    [0xfdeada, 0xff8a9b],
    [0x483590, 0xd9a137],
    [0x3dcab1, 0xffdf67],
    [0x415699, 0x4ac1df],
    [0xde3156, 0xf5b155],
    [0xca3147, 0xfff0cd],
    [0x3e879e, 0xffd887],
];

fn objects(a: &Avatar, key: &str, id: usize, at: Mat4) -> Option<Vec<Part>> {
    let name = format!("{key}{id}");
    let data = (a.read)(&format!("{RES}/{name}.geo"))?;
    let materials: Value =
        serde_json::from_slice(&(a.read)(&format!("{RES}/materials.json"))?).ok()?;
    let slots = materials[&name].as_array()?;
    let mut parts = geo(&data, "hat", WHITE, &[at])?;
    if parts.len() != slots.len() {
        return None;
    }
    let trim = a.dye("trim", WHITE);
    let outer = a.dye("outer", rgb(0x36539e));
    let mut edge = a.dye("edge_dye", trim);
    let base = match key {
        "neck" => a.dye("neck_dye", if id == 2 { rgb(0xf7bb51) } else { trim }),
        "bag" => a.dye("bag_dye", outer),
        _ => {
            if trim == WHITE && hex(&a.data["outfit"]["edge_dye"]).is_none() {
                edge = rgb(SWATCH[id][1]);
            }
            edge = a.dye("hat_edge_dye", edge);
            a.dye(
                "hat_dye",
                if id > 11 {
                    a.shirt()
                } else if outer == rgb(0x36539e) {
                    rgb(SWATCH[id][0])
                } else {
                    outer
                },
            )
        }
    };
    for (p, slot) in parts.iter_mut().zip(slots) {
        let marker = hex(&slot[0])?;
        let mut tint = match slot[0].as_str()? {
            "00ff00" => edge,
            "ff3d3d" => base.map(|v| v * 0.76 + 0.24),
            _ if marker[1] == 0. && marker[2] == 0. => base.map(|v| v * marker[0]),
            _ => marker,
        };
        tint[3] = 1.;
        p.color = tint;
        match slot[1].as_u64()? {
            10 => {
                p.roughness = 0.32;
                p.metallic = 0.52;
            }
            7 => p.roughness = 0.5,
            11 => p.roughness = 0.64,
            _ => p.roughness = 0.85,
        }
    }
    Some(parts)
}

pub(super) fn body(a: &mut Avatar, jersey: Mat4) {
    for key in ["neck", "bag"] {
        let id = a.o(key);
        if (1..=7).contains(&id) {
            if let Some(parts) = objects(a, key, id, jersey) {
                a.parts.extend(parts);
            }
        }
    }
}

pub(super) fn smooth(a: f32, b: f32, x: f32) -> f32 {
    let f = ((x - a) / (b - a)).clamp(0., 1.);
    f * f * (3. - 2. * f)
}

// Tuck the nape under an independently positioned, tilted brim. Use the same
// deformed coordinates in the renderer and GLB rather than cutting triangles.
fn tuck(parts: &mut [Part], bound: Mat4) {
    let local = bound.inverse();
    for p in parts {
        let hair = p.name != "skin";
        if p.name == "ear" {
            continue;
        }
        for v in p.vertices.chunks_exact_mut(8) {
            let mut q = local.transform_point3(Vec3::from_slice(v));
            if hair {
                q.y += 0.20 * smooth(-0.56, -0.10, q.y) * smooth(0.20, 0.81, -q.z);
            }
            if q.y < -0.25 {
                continue;
            }
            q.y = q.y.min(0.82);
            let r = if hair { 0.938 } else { 0.868 } - 0.60 * q.y.max(0.).powi(2);
            let f =
                1. + ((r / q.x.hypot(q.z).max(0.001)).min(1.) - 1.) * smooth(-0.25, -0.025, q.y);
            q.x *= f;
            q.z *= f;
            v[..3].copy_from_slice(&bound.transform_point3(q).to_array());
        }
    }
}

fn fit_ring(id: usize) -> Option<[f32; 4]> {
    // Contact height, inner radius, top, band slope.
    Some(match id {
        1 => [0.37, 0.709, 0.814, 0.105],
        2 => [0.345, 0.697, 0.904, 0.126],
        3 | 4 => [0.321, 0.736, 0.914, 0.15],
        5 => [0.322, 0.731, 0.914, 0.14],
        6 => [0.391, 0.720, 0.853, 0.127],
        11 => [0.367, 0.723, 1.076, 0.098],
        15 => [0.30, 0.734, 0.914, 0.145],
        16 => [0.314, 0.742, 0.914, 0.143],
        _ => return None,
    })
}

pub(super) fn head(a: &mut Avatar, root: Mat4, start: usize, h: f32) {
    let id = match (a.o("hat"), a.n("accessory")) {
        (0, n @ 1..=5) => n + 11,
        (n @ 1..=16, _) => n,
        _ => return,
    };
    let inverse = root.inverse();
    let mut width = 0.549f32;
    let mut front = 0.50f32;
    let mut back = 0.69f32;
    let mut temple = 0.55f32;
    let mut top = 0.76 + h;
    let mut clip = vec3(0.412, 0.421 + h, 0.35);
    let band = 0.207 + h;
    let points = || {
        a.parts[start..]
            .iter()
            .flat_map(|p| p.vertices.chunks_exact(8))
            .map(|v| inverse.transform_point3(Vec3::from_slice(v)))
    };
    for p in points() {
        let x = p.x.abs();
        if x < 0.24 && (p.z + 0.07).abs() < 0.35 {
            top = top.max(p.y);
        }
        if (p.y - h).abs() < 0.135 && p.z.abs() < 0.23 {
            temple = temple.max(x);
        }
        if id == 14 && (x - 0.412).abs() < 0.06 && (p.y - clip.y).abs() < 0.06 && p.z > clip.z {
            clip.z = p.z;
            clip.x = 0.412 * p.x.signum();
        }
        if (p.y - band - 0.126 * p.z).abs() > 0.105 {
            continue;
        }
        if (p.z + 0.085).abs() < 0.29 {
            width = width.max(x);
        }
        if x < 0.29 {
            front = front.max(p.z);
            back = back.max(-p.z);
        }
    }
    width = width.min(0.672);
    front = front.min(0.651);
    back = back.min(0.806);
    temple = temple.min(0.704);
    top = top.min(0.998 + h);
    let cap = fit_ring(id);
    let (pivot, target, basis) = if let Some([bottom, r, peak, slope]) = cap {
        let level = band
            + match id {
                6 => 0.073,
                15 => 0.048,
                1 | 11 => 0.036,
                _ => 0.,
            };
        let high = top
            + match id {
                11 => 0.18,
                2 => 0.051,
                _ => 0.042,
            };
        let mut tilt = Mat4::IDENTITY;
        tilt.z_axis.y = slope;
        (
            vec3(0., bottom, 0.),
            vec3(0., level, (front - back) * 0.5),
            tilt * scale(
                (width + 0.03) / r,
                (high - level) / (peak - bottom),
                ((back + front) * 0.5 + 0.034) / (r + 0.026),
            ),
        )
    } else {
        match id {
            12 => {
                let (y, z, x) = match a.n("ears") {
                    0 => (-0.17, 0.038, 0.906),
                    5 => (-0.254, 0.106, 1.054),
                    _ => (-0.172, 0.121, 1.022),
                };
                (
                    vec3(0., -0.151, 0.154),
                    vec3(0., y + h, z),
                    scale(x, 0.91, 1.),
                )
            }
            14 => (
                vec3(0.379, 0.491, 0.566),
                clip + Vec3::Z * 0.023,
                scale(clip.x.signum(), 1., 1.) * uniform(0.89),
            ),
            8 => {
                let r = (points()
                    .filter(|p| (p.y - top + 0.186).abs() < 0.08 && (p.z + 0.06).abs() < 0.25)
                    .map(|p| p.x.abs())
                    .fold(0.48, f32::max)
                    * 0.97)
                    .clamp(0.396, 0.495);
                (
                    Vec3::Y * 0.551,
                    vec3(0., top - 0.197, -0.072),
                    Mat4::from_rotation_x(-0.091) * scale(r / 0.55, 0.839, (r + 0.046) / 0.55),
                )
            }
            9 => (
                Vec3::Y * 0.52,
                vec3(0., 0.384 + h, (front - back) * 0.5),
                Mat4::from_rotation_x(-0.121)
                    * scale(
                        (width - 0.038) / 0.637,
                        0.847,
                        ((front + back) * 0.5 - 0.021) / 0.637,
                    ),
            ),
            13 => (
                Vec3::Y * 0.09,
                vec3(0., h - 0.015, 0.008),
                Mat4::from_rotation_x(-0.08)
                    * scale((temple + 0.013) / 0.654, (top - h - 0.011) / 0.744, 1.064),
            ),
            _ => (
                Vec3::Y * 0.09,
                vec3(0., h + 0.094, -0.043),
                Mat4::from_rotation_x(0.086)
                    * scale((width + 0.018) / 0.617, (top - h - 0.12) / 0.714, 0.98),
            ),
        }
    };
    let tweak = |k: &str, d: f32| {
        (a.data["outfit"][k].as_f64().unwrap_or(d as f64) as f32 - d).clamp(-d, d) * 0.01
    };
    let shift = vec3(0., tweak("hat_lift", 25.), tweak("hat_depth", 20.));
    let mount = root
        * Mat4::from_translation(target + shift)
        * basis
        * uniform(1. + tweak("hat_size", 20.));
    let Some(parts) = objects(a, "hat", id, mount * Mat4::from_translation(-pivot)) else {
        return;
    };
    if let Some([b, r, t, _]) = cap {
        tuck(&mut a.parts[start..], mount * scale(r, t - b, r + 0.026));
    }
    a.parts.extend(parts);
}
