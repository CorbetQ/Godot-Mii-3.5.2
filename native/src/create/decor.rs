//! Compact static dioramas. Batch by material rather than by object, so a
//! window, tree, petal or floor tile never adds another draw call.
use super::*;
use glam::{vec3, Vec3};
use std::collections::BTreeMap;
use std::f32::consts::TAU;

const CREAM: u32 = 0xfff0d4;
const NAVY: u32 = 0x304362;
const GOLD: u32 = 0xfeb743;
const WOOD: u32 = 0xa46346;
const CORAL: u32 = 0xe55452;
const MINT: u32 = 0x349977;
const LEAF: u32 = 0x8dc54a;
const CYAN: u32 = 0x82cddd;

#[derive(Default)]
struct Set(BTreeMap<u32, Part>);

fn vertex(part: &mut Part, p: Vec3, n: Vec3) {
    part.vertices
        .extend_from_slice(&[p.x, p.y, p.z, n.x, n.y, n.z, 0., 0.]);
}
impl Set {
    fn paint(&mut self, c: u32) -> &mut Part {
        self.0.entry(c).or_insert_with(|| Part {
            name: "decor".to_string(),
            vertices: vec![],
            indices: vec![],
            color: [
                ((c >> 16) & 255) as f32 / 255.,
                ((c >> 8) & 255) as f32 / 255.,
                (c & 255) as f32 / 255.,
                1.,
            ],
            roughness: if c == CYAN { 0.22 } else { 0.73 },
            metallic: if c == GOLD { 0.35 } else { 0. },
            albedo: None,
            normal: None,
            orm: None,
        })
    }
    fn cube(&mut self, c: u32, center: [f32; 3], size: [f32; 3]) {
        let m = self.paint(c);
        let half = 0.5 * Vec3::from_array(size);
        for n in [
            Vec3::X,
            Vec3::Y,
            Vec3::Z,
            Vec3::NEG_X,
            Vec3::NEG_Y,
            Vec3::NEG_Z,
        ] {
            let u = vec3(n.z.abs(), n.x.abs(), n.y.abs());
            let v = n.cross(u);
            let start = (m.vertices.len() / 8) as u32;
            for dir in [n - u - v, n + u - v, n + u + v, n - u + v] {
                vertex(m, Vec3::from_array(center) + dir * half, n);
            }
            m.indices.extend([0, 1, 2, 0, 2, 3].map(|i| start + i));
        }
    }
    fn round(&mut self, c: u32, center: [f32; 3], size: [f32; 3], flat: bool) {
        let m = self.paint(c);
        let steps = if flat { 3 } else { 7 };
        let count = if size[0] > 0.5 { 20 } else { 10 };
        let radii = Vec3::from_array(size);
        let origin = Vec3::from_array(center);
        let start = (m.vertices.len() / 8) as u32;
        for row in 0..=steps {
            let (y, r) = if flat {
                if row == 0 {
                    (-1., 0.)
                } else if row == 3 {
                    (1., 0.)
                } else if row == 1 {
                    (-1., 1.)
                } else {
                    (1., 1.)
                }
            } else {
                ((row as f32 / steps as f32 - 0.5) * TAU * 0.5).sin_cos()
            };
            for col in 0..count {
                let (x, z) = (TAU * col as f32 / count as f32).sin_cos();
                let p = vec3(r * x, y, r * z);
                let normal = if flat && r == 1. {
                    vec3(x, 0., z)
                } else {
                    (p / radii).normalize_or_zero()
                };
                vertex(m, origin + p * radii, normal);
                if row < steps {
                    let a = start + row * count + col;
                    let b = start + row * count + (col + 1) % count;
                    m.indices.extend([a, b, a + count, a + count, b, b + count]);
                }
            }
        }
    }
    fn globe(&mut self, c: u32, center: [f32; 3], r: f32) {
        self.round(c, center, [r; 3], false)
    }
    fn pot(&mut self, x: f32, y: f32, z: f32) {
        self.round(CORAL, [x, y + 0.12, z], [0.155, 0.12, 0.155], true);
        self.round(CREAM, [x, y + 0.21, z], [0.17, 0.03, 0.17], true);
        for i in -1..=1 {
            let d = i as f32;
            self.round(
                if i == 0 { MINT } else { LEAF },
                [x + 0.12 * d, y + 0.34 + (1. - d.abs()) * 0.085, z],
                [0.08, 0.16, 0.08],
                false,
            );
        }
    }
    fn room(&mut self, d: &Value, trophies: usize) {
        let wall = [0xffc7aa, 0xc0e8cd, 0xd3c3ed, 0xaccfe8][idx(&d[0]) % 4];
        let floor = [0xa46346, 0xe89d56, 0xbe8a5c, 0x5c6983][idx(&d[1]) % 4];
        let fabric = [CORAL, 0x337ad8, GOLD, MINT][idx(&d[2]) % 4];
        self.cube(wall, [0., 1.55, -1.45], [5.3, 3.2, 0.12]);
        self.cube(CREAM, [0., 0.1, -1.37], [5.3, 0.19, 0.1]);
        self.cube(CREAM, [0., 3.12, -1.37], [5.3, 0.1, 0.14]);
        self.cube(WOOD, [0., -0.15, 0.], [5.3, 0.21, 3.]);
        for i in 0..15 {
            self.cube(
                floor,
                [0., -0.07, -1.4 + 0.2 * i as f32],
                [5.3, 0.12, 0.194],
            );
        }
        for (c, y, r) in [(CREAM, 0.0, 1.42), (fabric, 0.009, 1.31)] {
            self.round(c, [0., y, 0.2], [r, 0.01, r * 0.76], true);
        }
        self.cube(CREAM, [1.43, 2.1, -1.31], [1.68, 1.64, 0.12]);
        self.cube(CYAN, [1.43, 2.1, -1.24], [1.53, 1.5, 0.03]);
        self.globe(GOLD, [1.84, 2.51, -1.19], 0.19);
        self.cube(CREAM, [1.43, 2.1, -1.15], [1.69, 0.06, 0.05]);
        self.cube(CREAM, [1.43, 2.1, -1.15], [0.06, 1.64, 0.05]);
        self.cube(CREAM, [1.43, 1.29, -1.16], [1.82, 0.08, 0.34]);
        self.pot(1., 1.32, -1.07);
        self.cube(WOOD, [-1.54, 1.89, -1.2], [1.68, 0.09, 0.48]);
        for i in 0..(6usize.saturating_sub(2 * trophies)) {
            let h = [0.49, 0.39, 0.55][i % 3];
            self.cube(
                [NAVY, CORAL, CREAM, MINT][i % 4],
                [-2.2 + i as f32 * 0.14, 1.935 + h * 0.5, -1.12],
                [0.123, h, 0.27],
            );
        }
        if trophies == 0 {
            self.globe(GOLD, [-1.01, 2.13, -1.15], 0.19);
        }
        // Replace the books as the bronze, silver and gold cups are earned.
        // Reuse the shelf's existing materials and batches.
        for (i, &c) in [WOOD, CREAM, GOLD].iter().take(trophies).enumerate() {
            let x = -1.05 - i as f32 * 0.49;
            let pedestal = 2.015 + i as f32 * 0.025;
            self.cube(NAVY, [x, 1.975, -1.08], [0.29, 0.08, 0.24]);
            self.round(c, [x, pedestal + 0.07, -1.08], [0.058, 0.12, 0.058], true);
            self.round(c, [x, pedestal + 0.23, -1.08], [0.155, 0.15, 0.155], false);
            self.round(c, [x, pedestal + 0.30, -1.08], [0.166, 0.036, 0.166], true);
            for side in [-1., 1.] {
                self.round(
                    c,
                    [x + side * 0.148, pedestal + 0.22, -1.08],
                    [0.066, 0.073, 0.034],
                    false,
                );
            }
        }
        for x in [-2.27, -1.02] {
            self.cube(NAVY, [x, 0.18, -0.5], [0.09, 0.36, 0.09]);
            self.round(fabric, [x, 0.56, -0.54], [0.16, 0.19, 0.53], false);
        }
        self.cube(fabric, [-1.65, 0.37, -0.54], [1.45, 0.3, 0.9]);
        self.cube(fabric, [-1.65, 0.81, -0.94], [1.45, 0.64, 0.26]);
        self.round(CREAM, [-2., 0.74, -0.66], [0.24, 0.25, 0.19], false);
        match idx(&d[3]) {
            1 => {
                for i in 0..3 {
                    self.pot(1.45 + 0.34 * i as f32, 0., -0.33);
                }
            }
            2 => {
                self.round(fabric, [1.93, 0.22, -0.39], [0.57, 0.22, 0.5], true);
                self.round(CREAM, [1.93, 0.48, -0.39], [0.58, 0.15, 0.5], false);
            }
            _ => {
                self.round(NAVY, [1.9, 0.07, -0.29], [0.31, 0.07, 0.31], true);
                self.round(GOLD, [1.9, 0.71, -0.29], [0.024, 0.7, 0.024], true);
                self.round(fabric, [1.9, 1.48, -0.29], [0.37, 0.24, 0.37], true);
                self.globe(CREAM, [1.9, 1.26, -0.29], 0.12);
            }
        }
    }
    fn square(&mut self) {
        self.round(WOOD, [0., -0.18, -0.3], [3.55, 0.17, 2.32], true);
        for (c, y, r) in [
            (CREAM, 0., 3.49),
            (0xe3aa70, 0.006, 2.81),
            (CREAM, 0.012, 2.72),
            (0xfad4a9, 0.018, 2.08),
        ] {
            self.round(c, [0., y, -0.26], [r, 0.011, r * 0.6], true);
        }
        for side in [-1., 1.] {
            let x = 2.86 * side;
            self.round(WOOD, [x, 0.68, -0.92], [0.098, 0.69, 0.098], true);
            for (dx, y, r, c) in [
                (-0.25, 1.69, 0.41, MINT),
                (0.14, 1.86, 0.47, MINT),
                (0., 2.25, 0.41, LEAF),
            ] {
                self.globe(c, [x + dx * side, y, -0.96], r);
            }
            self.pot(x, 0., 0.);
            let x = 1.96 * side;
            self.cube(NAVY, [x, 1.37, -1.66], [0.06, 2.74, 0.06]);
            self.round(GOLD, [x, 2.73, -1.66], [0.17, 0.08, 0.17], true);
            self.globe(CREAM, [x, 2.98, -1.66], 0.21);
            for dx in [-0.51, 0.51] {
                self.cube(NAVY, [x + dx, 0.28, -1.26], [0.08, 0.57, 0.24]);
            }
            for y in [0.61, 0.77, 0.93] {
                self.cube(WOOD, [x, y, -1.49], [1.23, 0.132, 0.056]);
            }
            self.cube(WOOD, [x, 0.5, -1.26], [1.22, 0.08, 0.52]);
        }
        for (color, y, r, h) in [
            (GOLD, 0.21, 0.88, 0.19),
            (CYAN, 0.42, 0.81, 0.03),
            (CREAM, 0.88, 0.13, 0.49),
            (GOLD, 1.32, 0.49, 0.08),
            (CYAN, 1.41, 0.47, 0.04),
        ] {
            self.round(color, [0., y, -1.63], [r, h, r], true);
        }
        for i in -2i32..=2 {
            self.round(
                CYAN,
                [i as f32 * 0.14, 1.49, -1.63],
                [0.048, 0.59 - i.abs() as f32 * 0.2, 0.048],
                false,
            );
        }
        for i in -7..=7 {
            let x = i as f32 * 0.381;
            let y = 2.85 + 0.055 * x * x;
            if i < 7 {
                let end = x + 0.381;
                let slope = 0.055 * (x + end);
                let before = self.paint(NAVY).vertices.len();
                self.cube(NAVY, [x + 0.1905, y, -2.14], [0.386, 0.024, 0.024]);
                for p in self.paint(NAVY).vertices[before..].chunks_exact_mut(8) {
                    p[1] += slope * (p[0] - x);
                }
            }
            self.round(
                [CORAL, GOLD, CREAM, MINT][(i + 8) as usize % 4],
                [x, y - 0.075, -2.14],
                [0.08, 0.108, 0.08],
                false,
            );
        }
    }
}

pub(super) fn append(parts: &mut Vec<Part>, actor: &Value, floor: f32) {
    let mut set = Set::default();
    match actor["diorama"].as_str() {
        Some("room") => set.room(&actor["room"], idx(&actor["trophies"]).min(3)),
        Some("square") => set.square(),
        _ => return,
    }
    for mut mesh in set.0.into_values() {
        for p in mesh.vertices.chunks_exact_mut(8) {
            p[1] += floor - 0.036;
        }
        parts.push(mesh);
    }
}
