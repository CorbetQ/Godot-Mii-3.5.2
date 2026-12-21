//! Mesh rings and proportions ported from body.gd and puppet.gd. Limb
//! rotations precede non-uniform scaling, so moving a hand never flattens it.
use super::*;

pub(super) fn transformed(part: &mut Part, start: usize, basis: Mat4) {
    let n = basis.inverse().transpose();
    for p in part.vertices[start..].chunks_exact_mut(8) {
        let xyz = basis.transform_point3(Vec3::from_slice(p));
        let normal = n
            .transform_vector3(Vec3::from_slice(&p[3..]))
            .normalize_or_zero();
        p[..3].copy_from_slice(&xyz.to_array());
        p[3..6].copy_from_slice(&normal.to_array());
    }
}

pub(super) fn form(a: &mut Avatar, name: &str, color: Color, m: Mat4, rings: &[[f32; 4]]) {
    const SIDES: usize = 24;
    let mut p = blank(name, color);
    for (j, &[y, x, z, d]) in rings.iter().enumerate() {
        let lo = rings[j.saturating_sub(1)];
        let hi = rings[(j + 1).min(rings.len() - 1)];
        for i in 0..=SIDES {
            let u = i as f32 / SIDES as f32;
            let (s, c) = (TAU * u).sin_cos();
            let tangent = vec3(x * c, 0., -z * s);
            let slope = vec3(
                s * (hi[1] - lo[1]),
                hi[0] - lo[0],
                c * (hi[2] - lo[2]) + hi[3] - lo[3],
            );
            let n = tangent.cross(slope).normalize_or_zero();
            p.vertices.extend_from_slice(&[
                x * s,
                y,
                z * c + d,
                n.x,
                n.y,
                n.z,
                u,
                1. - j as f32 / (rings.len() - 1) as f32,
            ]);
            if j > 0 && i < SIDES {
                let b = (j * (SIDES + 1) + i) as u32;
                let t = b - (SIDES + 1) as u32;
                p.indices.extend_from_slice(&[t, t + 1, b, b, t + 1, b + 1]);
            }
        }
    }
    transformed(&mut p, 0, m);
    a.parts.push(p);
}
pub(super) fn ball(a: &mut Avatar, name: &str, color: Color, m: Mat4, r: Vec3) {
    let rings: [_; 13] = std::array::from_fn(|i| {
        let (y, x) = ((i as f32 / 6. - 1.) * FRAC_PI_2).sin_cos();
        [y * r.y, x.max(0.0001) * r.x, x.max(0.0001) * r.z, 0.]
    });
    form(a, name, color, m, &rings);
}
fn band(a: &mut Avatar, name: &str, c: Color, m: Mat4, y: f32, h: f32, x: f32, z: f32) {
    form(
        a,
        name,
        c,
        m,
        &[
            [y, x * 0.9, z * 0.9, 0.],
            [y + 0.004, x, z, 0.],
            [y + h - 0.004, x, z, 0.],
            [y + h, x * 0.9, z * 0.9, 0.],
        ],
    );
}
fn flex(a: &mut Avatar, first: usize, basis: Mat4, pivot: Vec3, bend: Mat4) {
    let m = basis * bend * basis.inverse();
    let inv = basis.inverse();
    let n = m.inverse().transpose();
    for part in &mut a.parts[first..] {
        for p in part.vertices.chunks_exact_mut(8) {
            let v = Vec3::from_slice(p);
            let factor = ((pivot.y - inv.transform_point3(v).y) * 14. + 0.5).clamp(0., 1.);
            if factor <= 0. {
                continue;
            }
            let point = v.lerp(m.transform_point3(v), factor);
            let normal = Vec3::from_slice(&p[3..]);
            let normal = normal
                .lerp(n.transform_vector3(normal), factor)
                .normalize_or_zero();
            p[..3].copy_from_slice(&point.to_array());
            p[3..6].copy_from_slice(&normal.to_array());
        }
    }
}

pub(super) fn build(a: &mut Avatar) -> Mat4 {
    let h = ((a.f("height") - 64.) / 64.).clamp(-1., 1.);
    let w = ((a.f("weight") - 64.) / 64.).clamp(-1., 1.);
    let legs = 1. + 0.096 * h;
    let torso = 1. + 0.06 * h;
    let width = 1. + w * if w < 0. { 0.135 } else { 0.224 } + h.max(0.) * 0.059;
    let depth = 0.89 * (1. + 0.09 * w);
    let skin = a.color("skin");
    let shirt = a.shirt();
    let pants = a.dye("pants", rgb(0x414959));
    let feet = a.dye("feet", rgb(0x2a3446));
    let trim = a.dye("trim", WHITE);
    let v = a.v;
    let base = trans(0., v[31] * 0.01, 0.);
    let trunk = base * trans(0., 0.542 * legs * 1.22, 0.) * rotate(v[20], v[21], v[19]);
    let chest = trunk * scale(width * 0.86, 1.22 * torso, depth);
    let jersey = chest * trans(0., -0.398, 0.) * scale(1., 0.895, 1.);
    let neck = jersey.transform_point3(vec3(0., 1.06, 0.));
    let head = Mat4::from_translation(neck)
        * rotate(v[20], v[21], v[19])
        * rotate(v[13], v[14], v[4])
        * trans(0., 0.49, 0.)
        * uniform(0.935);
    let leg_space = scale(0.86 * width * 0.94, 1.22 * 1.2 * legs, depth * 0.96);
    let lower = base * leg_space;
    let cut = a.o("cut");
    let skirt = matches!(cut, 2 | 5 | 8);
    let short = matches!(cut, 1 | 4 | 9);
    let imported = a.o("island_top") > 0;
    let mut bones = [Mat4::IDENTITY; 10];
    bones[0] = chest * trans(0., -0.692, 0.) * scale(1.17, 1.08, 1.02);
    bones[1] = base * scale(0.91 * width, 1.035 * legs, 0.93);
    band(a, "skin", skin, jersey, 0.94, 0.2, 0.082, 0.083);
    for i in 0..2 {
        let sign = i as f32 * 2. - 1.;
        let ax = width.sqrt() * 0.88;
        let ay = 1.1 * (1. + 0.65 * (torso - 1.));
        let arm = trunk
            * trans(sign * 0.164 * 0.86 * width, 0.361 * 1.22 * torso, 0.)
            * rotate(-v[15 + i], 0., v[i] * sign)
            * scale(ax, ay, ax);
        let x = 0.111 * sign;
        let hip = leg_space.transform_point3(vec3(x, 0.403, 0.));
        let leg = base
            * Mat4::from_translation(hip)
            * rotate(-v[17 + i], 0., v[2 + i] * sign)
            * Mat4::from_translation(-hip)
            * leg_space;
        let elbow = trans(0., -0.224, 0.) * rotate(0., 0., v[32 + i] * sign) * trans(0., 0.224, 0.);
        let knee = trans(x, 0.23, 0.) * rotate(0., 0., v[34 + i] * sign) * trans(-x, -0.23, 0.);
        let hand = trans(0., 0., 0.019)
            * Mat4::from_rotation_z(-sign * FRAC_PI_2)
            * scale(0.99, 1.04, 1.01)
            * trans(-0.15 * sign, -0.975, 0.);
        let foot = scale(1.16, 0.70, 1.07);
        bones[2 + i] = arm * hand;
        bones[4 + i] = arm * elbow * hand;
        bones[6 + i] = leg * foot;
        bones[8 + i] = leg * knee * foot;
        if imported {
            continue;
        }
        let mut first = a.parts.len();
        let limb = leg * trans(x, 0., 0.);
        if short || skirt {
            form(
                a,
                "skin",
                skin,
                limb,
                &[
                    [0.09, 0.068, 0.079, 0.],
                    [0.2, 0.081, 0.091, 0.],
                    [0.27, 0.077, 0.09, 0.006],
                    [0.418, 0.096, 0.114, 0.],
                ],
            );
            if short {
                let hem = match cut {
                    9 => 0.354,
                    1 => 0.32,
                    _ => 0.235,
                };
                form(
                    a,
                    "pants",
                    pants,
                    limb,
                    &[
                        [hem, 0.104, 0.125, 0.],
                        [0.42, 0.119, 0.14, 0.],
                        [0.51, 0.1, 0.11, 0.],
                    ],
                );
                band(a, "pants", trim, limb, hem - 0.003, 0.026, 0.119, 0.133);
            }
            if a.o("shoe") != 9 {
                band(a, "shoes", WHITE, limb, 0.1, 0.09, 0.085, 0.099);
            }
        } else {
            let ankle = match cut {
                10 => 0.082,
                7 => 0.118,
                _ => 0.107,
            };
            form(
                a,
                "pants",
                pants,
                limb,
                &[
                    [0.092, ankle, ankle * 1.14, 0.],
                    [0.17, ankle, ankle * 1.14, 0.],
                    [0.225, 0.105, 0.114, -0.002],
                    [0.286, 0.105, 0.116, 0.001],
                    [0.35, 0.11, 0.13, 0.],
                    [0.426, 0.123, 0.15, 0.],
                    [0.49, 0.12, 0.153, 0.],
                ],
            );
            if cut == 3 || cut == 11 {
                band(a, "pants", trim, limb, 0.12, 0.046, 0.11, 0.13);
            }
            if cut == 6 {
                ball(
                    a,
                    "pants",
                    pants,
                    limb * trans(sign * 0.046, 0.33, 0.1),
                    vec3(0.07, 0.07, 0.045),
                );
            }
        }
        let shoe = limb * rotate(0., 4. * sign, 0.) * scale(0.94, 0.9 / legs, 1.);
        let id = a.o("shoe");
        let sole = a.dye("sole", if id == 0 { rgb(0x1e222b) } else { trim });
        form(a, "shoes", feet, shoe, SHOE);
        form(
            a,
            "shoes",
            sole,
            shoe * scale(1., 1. + 0.49 * a.o("lift").min(2) as f32, 1.),
            SOLE,
        );
        if matches!(id, 2 | 4 | 8 | 10) {
            let h = [0., 0., 0.287, 0., 0.193, 0., 0., 0., 0.221, 0., 0.337][id];
            band(a, "shoes", feet, shoe, 0.068, h - 0.068, 0.118, 0.143);
            band(a, "shoes", trim, shoe, h - 0.04, 0.041, 0.121, 0.15);
        }
        if matches!(id, 1 | 3 | 5 | 7 | 8 | 11) {
            let laces = a.dye("lace", trim);
            for j in 0..3 {
                let t = j as f32;
                ball(
                    a,
                    "shoes",
                    laces,
                    shoe * trans(0., 0.134 - t * 0.019, 0.105 + t * 0.036),
                    vec3(0.064, 0.011, 0.017),
                );
            }
        }
        if v[34 + i] != 0. {
            flex(a, first, leg, vec3(x, 0.23, 0.), knee);
        }
        first = a.parts.len();
        let short_sleeve =
            a.o("sleeve") == 1 || (a.o("sleeve") == 0 && matches!(a.n("shirt"), 2 | 5 | 7 | 9));
        if short_sleeve {
            form(
                a,
                "skin",
                skin,
                arm,
                &[
                    [-0.42, 0.056, 0.062, 0.036],
                    [-0.342, 0.064, 0.068, 0.028],
                    [-0.275, 0.069, 0.072, 0.022],
                    [-0.18, 0.064, 0.068, 0.023],
                ],
            );
            form(a, "shirt", shirt, arm * scale(1.05, 0.51, 1.05), SLEEVE);
            band(
                a,
                "shirt",
                trim,
                arm * trans(0., 0., 0.032),
                -0.214,
                0.032,
                0.084,
                0.091,
            );
        } else {
            form(
                a,
                "shirt",
                if a.n("shirt") == 4 { trim } else { shirt },
                arm,
                SLEEVE,
            );
            band(
                a,
                "shirt",
                if a.n("shirt") >= 6 { trim } else { shirt },
                arm * trans(0., 0., 0.033),
                -0.403,
                0.05,
                0.077,
                0.081,
            );
        }
        if a.o("layer") > 0 {
            form(
                a,
                "shirt",
                a.dye("outer", rgb(0x36539e)),
                arm * scale(1.11, 1., 1.12),
                SLEEVE,
            );
        }
        let palm = arm * trans(0., -0.448, 0.032) * scale(1. / ax, 1. / ay, 1. / ax);
        ball(
            a,
            "skin",
            skin,
            palm,
            Vec3::splat(0.082 * (ax / 0.88).sqrt()),
        );
        if v[32 + i] != 0. {
            flex(a, first, arm, vec3(0., -0.224, 0.), elbow);
        }
    }
    if imported {
        clothes(a, &bones, shirt, pants, feet, skin);
    } else {
        if skirt {
            let hem = if cut == 8 { 0.103 } else { 0.242 };
            form(
                a,
                "pants",
                pants,
                lower,
                &[
                    [hem, 0.01, 0.01, 0.],
                    [hem + 0.01, 0.31, 0.205, 0.],
                    [0.427, 0.24, 0.167, 0.],
                    [0.479, 0.214, 0.151, 0.],
                ],
            );
            band(a, "pants", trim, lower, hem + 0.01, 0.025, 0.313, 0.208);
        } else {
            form(
                a,
                "pants",
                pants,
                lower,
                &[
                    [0.362, 0.034, 0.045, 0.],
                    [0.383, 0.16, 0.116, 0.],
                    [0.411, 0.216, 0.15, 0.],
                    [0.45, 0.24, 0.168, 0.],
                    [0.49, 0.235, 0.16, 0.],
                ],
            );
        }
        form(a, "shirt", shirt, jersey, TOP);
        band(
            a,
            "shirt",
            if a.n("shirt") >= 4 { trim } else { shirt },
            jersey,
            0.97,
            0.033,
            0.132,
            0.121,
        );
        decoration(a, jersey, shirt, trim);
        jacket(a, jersey, trim);
        stamp(a, jersey);
        let roughness = [0.88, 0.76, 0.95, 0.43][a.o("weave").min(3)];
        for part in &mut a.parts {
            if part.name == "shirt" {
                part.roughness = roughness;
            }
        }
    }
    accessories::body(a, jersey);
    piece::attach(a, head, jersey);
    head
}

fn decoration(a: &mut Avatar, m: Mat4, shirt: Color, trim: Color) {
    let style = a.n("shirt");
    match style {
        1 | 9 => {
            let lines: &[f32] = if style == 1 {
                &[0.55, 0.66, 0.77]
            } else {
                &[0.544, 0.752]
            };
            for &y in lines {
                let end = y + if style == 1 { 0.042 } else { 0.102 };
                form(
                    a,
                    "shirt",
                    trim,
                    m,
                    &[
                        [y, 0.316 - 0.123 * y, 0.227 - 0.079 * y, 0.],
                        [end, 0.316 - 0.123 * end, 0.227 - 0.079 * end, 0.],
                    ],
                );
            }
        }
        3 => {
            for s in [-1., 1.] {
                ball(
                    a,
                    "shirt",
                    trim,
                    m * trans(s * 0.035, 0.74, 0.175) * rotate(0., 0., s * -37.),
                    vec3(0.047, 0.075, 0.016),
                );
            }
        }
        4 | 8 => {
            ball(
                a,
                "shirt",
                trim,
                m * trans(0., 0.718, 0.17),
                vec3(0.011, 0.248, 0.009),
            );
            for j in 0..4 {
                ball(
                    a,
                    "shirt",
                    trim,
                    m * trans(-0.035, 0.572 + j as f32 * 0.092, 0.173),
                    Vec3::splat(0.013),
                );
            }
        }
        6 => {
            ball(
                a,
                "shirt",
                shirt,
                m * trans(0., 0.91, -0.133),
                vec3(0.241, 0.144, 0.129),
            );
            ball(
                a,
                "shirt",
                shirt,
                m * trans(0., 0.555, 0.144),
                vec3(0.164, 0.078, 0.04),
            );
            for s in [-1., 1.] {
                ball(
                    a,
                    "shirt",
                    trim,
                    m * trans(s * 0.053, 0.884, 0.177) * rotate(0., 0., s * 8.),
                    vec3(0.009, 0.091, 0.009),
                );
            }
        }
        7 => {
            band(a, "shirt", trim, m, 0.44, 0.19, 0.252, 0.178);
            ball(
                a,
                "shirt",
                trim,
                m * trans(0., 0.685, 0.142),
                vec3(0.175, 0.158, 0.041),
            );
            for s in [-1., 1.] {
                ball(
                    a,
                    "shirt",
                    trim,
                    m * trans(s * 0.123, 0.841, 0.143),
                    vec3(0.034, 0.139, 0.026),
                );
            }
        }
        10 => {
            for j in 0..4 {
                let y = 0.455 + j as f32 * 0.12;
                form(
                    a,
                    "shirt",
                    shirt,
                    m,
                    &[
                        [y, 0.234, 0.17, 0.],
                        [y + 0.064, 0.266, 0.194, 0.],
                        [y + 0.122, 0.23, 0.169, 0.],
                    ],
                );
            }
        }
        11 => band(a, "shirt", trim, m, 0.475, 0.105, 0.252, 0.181),
        _ => {}
    }
    if matches!(style, 2 | 8 | 9 | 11) {
        for s in [-1., 1.] {
            ball(
                a,
                "shirt",
                trim,
                m * trans(s * 0.066, 0.914, 0.163) * rotate(0., 0., -s * 29.),
                vec3(0.052, 0.079, 0.029),
            );
        }
    }
    if a.o("collar") > 0 {
        band(
            a,
            "shirt",
            trim,
            m,
            0.995,
            if a.o("collar") == 1 { 0.042 } else { 0.146 },
            0.144,
            0.129,
        );
    }
}

fn clothes(a: &mut Avatar, bones: &[Mat4], shirt: Color, pants: Color, feet: Color, skin: Color) {
    let mut parts: Vec<(&str, &str, Color)> = Vec::new();
    let top = a.o("island_top").saturating_sub(1).min(23);
    let bottom = a.o("island_bottom").saturating_sub(1).min(4);
    let shoes = a.o("island_shoes").saturating_sub(1).min(10);
    let suit = a.o("island_suit");
    if suit == 8 {
        for (c, keys) in [
            (shirt, "Shoulder Chest Waist Arm"),
            (pants, "Hip Briefs Thigh"),
            (feet, "Sole Foot"),
            (skin, "Hand Elbow Knee Leg"),
        ] {
            for key in keys.split_ascii_whitespace() {
                parts.push((key, "skin", c));
            }
        }
    } else if (1..=7).contains(&suit) {
        parts.push((STYLES[3][suit - 1], "shirt", shirt));
    } else {
        let style = STYLES[0][top];
        parts.push((style, "shirt", shirt));
        if top < 14 {
            parts.push((STYLES[1][bottom], "pants", pants));
        }
        parts.push((STYLES[2][shoes], "shoes", feet));
        parts.push(("Hand", "skin", skin));
        if style.contains("Half") || style.contains("Puff") || style.contains("Sleeveless") {
            parts.push(("Elbow", "skin", skin));
        }
        if style.contains("Sleeveless") {
            parts.push(("Arm", "skin", skin));
        }
        if bottom > 1 || top >= 14 {
            for k in ["Thigh", "Knee", "Leg"] {
                parts.push((k, "skin", skin));
            }
        }
        if (5..=8).contains(&shoes) {
            for k in ["Foot", "Sole"] {
                parts.push((k, "skin", skin));
            }
        }
    }
    for (key, name, tint) in parts {
        let path = if key.starts_with("Cloth") {
            format!("art/collection/island/{key}.geo")
        } else {
            format!("art/collection/hair/Body{key}.geo")
        };
        let Some(data) = (a.read)(&path) else {
            continue;
        };
        let weights = if a.detail == Detail::Walking {
            a.weights.resize_with(a.parts.len(), Vec::new);
            Some(&mut a.weights)
        } else {
            None
        };
        let Some(mut meshes) = geo_rigged(&data, name, tint, bones, weights) else {
            continue;
        };
        if [STYLES[0][0], STYLES[1][0], STYLES[2][0]].contains(&key) {
            let prefix = format!("art/collection/island/{key}TexDefault_Body_");
            let id = a.o("island_print");
            for mesh in &mut meshes {
                mesh.normal = a.png(&format!("{prefix}Nrm")).map(texture);
                // All three original roughness and metalness maps are
                // constant white and black respectively, only AO varies.
                if let Some(mut map) = a.png(&format!("{prefix}Ocl")) {
                    for pixel in map.pixels_mut() {
                        pixel.0 = [pixel[0], 255, 0, 255];
                    }
                    mesh.orm = Some(texture(map));
                }
                if id > 0 {
                    mesh.albedo = a.png(&format!("{prefix}Alb.{:02}", id - 1)).map(texture);
                }
            }
        }
        a.parts.extend(meshes);
    }
}

// Both lapels use the same local shirt coordinates. Keep the centre open on
// the jacket variant so the outfit and the user's print remain independent.
fn jacket(a: &mut Avatar, m: Mat4, trim: Color) {
    let layer = a.o("layer");
    if layer == 0 {
        return;
    }
    let dye = a.dye("outer", rgb(0x36539e));
    let opening = if layer == 1 { 0.53 } else { 0. };
    let rows = [
        [0.432, 0.276, 0.224],
        [0.477, 0.278, 0.225],
        [0.73, 0.257, 0.215],
        [0.9, 0.233, 0.19],
        [0.973, 0.17, 0.153],
        [1.0, 0.105, 0.119],
    ];
    for sign in [-1., 1.] {
        let mut p = blank("shirt", dye);
        for j in 0..=16 {
            let u = j as f32 / 16.;
            let t = if sign > 0. { u } else { 1. - u };
            let (s, c) = (sign * (opening + (std::f32::consts::PI - opening) * t)).sin_cos();
            for (i, &[y, x, z]) in rows.iter().enumerate() {
                let lo = rows[i.saturating_sub(1)];
                let hi = rows[(i + 1).min(rows.len() - 1)];
                let n = vec3(x * c, 0., -z * s)
                    .cross(vec3(
                        (hi[1] - lo[1]) * s,
                        hi[0] - lo[0],
                        (hi[2] - lo[2]) * c,
                    ))
                    .normalize_or_zero();
                p.vertices
                    .extend_from_slice(&[s * x, y, c * z, n.x, n.y, n.z, u, 1. - y]);
                if j > 0 && i < 5 {
                    let v = (j * 6 + i) as u32;
                    p.indices
                        .extend_from_slice(&[v - 6, v, v + 1, v + 1, v - 5, v - 6]);
                }
            }
        }
        transformed(&mut p, 0, m);
        a.parts.push(p);
        ball(
            a,
            "shirt",
            dye.map(|c| 0.28 + c * 0.72),
            m * trans(sign * 0.12, 0.844, 0.185) * rotate(0., 0., -sign * 20.6),
            vec3(0.047, 0.142, 0.014),
        );
    }
    if layer == 2 {
        for i in 0..4 {
            ball(
                a,
                "shirt",
                trim,
                m * trans(0., 0.53 + i as f32 * 0.099, 0.223),
                Vec3::splat(0.018),
            );
        }
    }
}

// One curved quilt per ink keeps the 12×12 print sharp even in GLB
// viewers which ignore the sampling mode of transparent decals.
fn stamp(a: &mut Avatar, m: Mat4) {
    let Some(pixels) = a.data["outfit"]["art"]
        .as_str()
        .map(str::as_bytes)
        .filter(|s| s.len() == 144)
    else {
        return;
    };
    let depth = if a.o("layer") > 0 {
        0.228
    } else if a.n("shirt") == 10 {
        0.209
    } else {
        0.193
    };
    for (i, base) in [0xffffff, 0xffcd39, 0xf04b59, 0x243458]
        .into_iter()
        .enumerate()
    {
        let mut part = blank("shirt", a.dye(&format!("ink{}", i + 1), rgb(base)));
        for (j, &id) in pixels.iter().enumerate() {
            if id != b'1' + i as u8 {
                continue;
            }
            let first = (part.vertices.len() / 8) as u32;
            for (u, v) in [(0, 0), (0, 1), (1, 0), (1, 1)] {
                let u = (j % 12 + u) as f32 / 12.;
                let v = (j / 12 + v) as f32 / 12.;
                let x = (u - 0.5) * 0.322;
                let z = depth * (1. - (x / 0.268).powi(2)).sqrt();
                let n = vec3(x / 0.268, 0., z / 0.193).normalize_or_zero();
                part.vertices
                    .extend_from_slice(&[x, 0.841 - v * 0.322, z, n.x, n.y, n.z, u, v]);
            }
            part.indices.extend([0, 1, 2, 2, 1, 3].map(|n| first + n));
        }
        if !part.indices.is_empty() {
            transformed(&mut part, 0, m);
            a.parts.push(part);
        }
    }
}
