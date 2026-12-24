//! A single immutable, indexed mesh for all the masonry, paving, planting,
//! shopfronts and fountain. The sun shadow map does not follow the camera.
use super::*;
use glam::vec3;
use std::f32::consts::TAU;

const PAVING: u32 = 1 << 24;
const WATER: u32 = 2 << 24;
const LAMP: u32 = 3 << 24 | 0xffedb5;
const ROOF: u32 = 4 << 24;
const BRASS: u32 = 0xf5b858;
const STONE: u32 = 0xffe6bc;
const IRON: u32 = 0x28455a;
const FLOWERS: [u32; 6] = [0xe5435c, 0xffcb43, 0xf2889e, 0x68dccc, 0xffffff, 0x865ed3];
struct Builder {
    part: Part,
    rtx: bool,
}
impl Builder {
    fn new(rtx: bool) -> Self {
        Self {
            part: Part {
                name: "town".into(),
                vertices: Vec::new(),
                indices: Vec::new(),
                color: [1.; 4],
                roughness: 1.,
                metallic: 0.,
                albedo: None,
                normal: None,
                orm: None,
            },
            rtx,
        }
    }
    fn vertex(&mut self, v: Vec3, n: Vec3, c: u32) {
        // Material tags share the high byte of the existing packed colour.
        let c = if self.rtx {
            let material = match c {
                0xde8751 | 0xce713f => 7,
                0x965839 => 8,
                0x3baa74 | 0x52bb6d | 0x52b998 | 0x8dc849 | 0x329e68 | 0x4ea156 | 0x53b36a
                | 0x339d67 => 9,
                IRON => 10,
                0x44baba => 11,
                _ => 0,
            };
            c | material << 24
        } else {
            c
        };
        self.part.vertices.extend([
            v.x,
            v.y,
            v.z,
            n.x,
            n.y,
            n.z,
            ((c >> 8) & 65535) as f32,
            ((c & 255) + (c >> 24) * 256) as f32,
        ]);
    }
    fn quad(&mut self, o: Vec3, a: Vec3, b: Vec3, c: u32) {
        let s = (self.part.vertices.len() / 8) as u32;
        let n = a.cross(b).normalize_or_zero();
        for p in [o - a - b, o + a - b, o + a + b, o - a + b] {
            self.vertex(p, n, c)
        }
        self.part.indices.extend([s, s + 1, s + 2, s, s + 2, s + 3]);
    }
    fn block(&mut self, o: Vec3, size: Vec3, c: u32) {
        let mut a = Vec3::X * size.x * 0.5;
        let mut b = Vec3::Y * size.y * 0.5;
        let mut d = Vec3::Z * size.z * 0.5;
        for _ in 0..3 {
            self.quad(o + d, a, b, c);
            self.quad(o - d, b, a, c);
            (a, b, d) = (b, d, a);
        }
    }
    fn band(&mut self, count: u32, rows: u32, point: impl Fn(f32, f32) -> (Vec3, Vec3), c: u32) {
        let start = (self.part.vertices.len() / 8) as u32;
        for j in 0..=rows {
            let y = j as f32 / rows as f32;
            for i in 0..count {
                let t = i as f32 * TAU / count as f32;
                let (p, n) = point(y, t);
                self.vertex(p, n, c);
                if j < rows {
                    let a = start + j * count + i;
                    let b = start + j * count + ((i + 1) % count);
                    self.part
                        .indices
                        .extend([a, b, a + count, a + count, b, b + count]);
                }
            }
        }
    }
    fn cone(&mut self, o: Vec3, bottom: f32, top: f32, height: f32, n: u32, c: u32) {
        let n = if self.rtx { n * 2 } else { n };
        self.band(
            n,
            1,
            |y, t| {
                let side = vec3(t.sin(), 0., t.cos());
                let normal = (side * height + Vec3::Y * (bottom - top)).normalize_or_zero();
                (
                    o + side * (bottom + y * (top - bottom)) + Vec3::Y * y * height,
                    normal,
                )
            },
            c,
        );
        if top > 0. {
            let a = (self.part.vertices.len() / 8) as u32;
            for i in 0..n {
                let t = i as f32 * TAU / n as f32;
                self.vertex(o + vec3(t.sin() * top, height, t.cos() * top), Vec3::Y, c);
                if i >= 2 {
                    self.part.indices.extend([a, a + i - 1, a + i]);
                }
            }
        }
    }
    fn orb(&mut self, o: Vec3, r: Vec3, n: u32, c: u32) {
        self.band(
            n,
            n / 2,
            |y, t| {
                let a = TAU * (y * 0.5 - 0.25);
                let dir = vec3(t.sin() * a.cos(), a.sin(), t.cos() * a.cos());
                (o + dir * r, (dir / r).normalize_or_zero())
            },
            c,
        );
    }
    fn line(&mut self, a: Vec3, b: Vec3, r: f32, c: u32) {
        let along = (b - a).normalize_or_zero();
        let (u, v) = along.any_orthonormal_pair();
        self.band(
            5,
            1,
            |y, t| {
                let n = u * t.cos() + v * t.sin();
                (a.lerp(b, y) + n * r, n)
            },
            c,
        );
    }

    fn square(radius: f32, rtx: bool) -> Part {
        let mut m = Self::new(rtx);
        let span = radius * 3. + 30.;
        m.quad(Vec3::ZERO, Vec3::Z * span, Vec3::X * span, PAVING);
        m.scenery(radius);
        m.part
    }
    fn fountain(&mut self, o: Vec3) {
        const TILE: u32 = 0x44baba;
        const FOAM: u32 = WATER | 0x8cf5ff;
        const POOL: u32 = WATER | 0x26c8e5;
        for (height, base, top, thickness, c) in [
            (0., 1.61, 1.58, 0.10, 0xdfa669),
            (0.10, 1.58, 1.47, 0.08, STONE),
            (0.18, 1.42, 1.43, 0.30, TILE),
            (0.25, 1.44, 1.44, 0.055, BRASS),
            (0.48, 1.43, 1.52, 0.08, STONE),
            (0.56, 1.52, 1.50, 0.095, 0xfff4dd),
            (0.655, 1.33, 1.33, 0.01, POOL),
            (0.66, 0.43, 0.28, 0.15, STONE),
            (0.81, 0.28, 0.21, 0.5, TILE),
            (1.31, 0.21, 0.80, 0.25, STONE),
            (1.56, 0.8, 0.8, 0.09, BRASS),
            (1.65, 0.76, 0.76, 0.03, POOL),
            (1.68, 0.30, 0.14, 0.35, TILE),
            (2.03, 0.14, 0.3, 0.08, STONE),
            (2.11, 0.3, 0.3, 0.1, BRASS),
        ] {
            self.cone(o + Vec3::Y * height, base, top, thickness, 36, c)
        }
        for i in 0..24 {
            let t = i as f32 * TAU / 24.;
            let dir = vec3(t.sin(), 0., t.cos());
            self.orb(
                o + dir * 1.436 + Vec3::Y * 0.382,
                Vec3::splat(0.048),
                6,
                STONE,
            );
            if i % 2 == 0 {
                let stream = |s: f32| {
                    o + dir * (0.62 + 0.58 * s) + Vec3::Y * (1.68 + 0.43 * s - 1.42 * s * s)
                };
                for j in 0..5 {
                    self.line(
                        stream(j as f32 * 0.2),
                        stream((j + 1) as f32 * 0.2),
                        0.025,
                        FOAM,
                    );
                }
                self.orb(stream(1.), vec3(0.12, 0.075, 0.11), 6, FOAM);
                if self.rtx {
                    // The high byte indexes three independent spray phases.
                    let across = vec3(dir.z, 0., -dir.x);
                    for j in 0..3 {
                        let drop = stream(1.) + across * ((j as f32 - 1.) * 0.095)
                            - dir * (0.10 * j as f32);
                        self.orb(
                            drop,
                            vec3(0.023, 0.036, 0.023),
                            6,
                            ((12 + (j + i) % 3) << 24) | 0xb9f9ff,
                        );
                    }
                }
            }
            if i % 4 == 0 {
                let plume = |s: f32| {
                    o + dir * (0.09 + 0.42 * s) + Vec3::Y * (2.18 + 0.69 * s - 1.18 * s * s)
                };
                for j in 0..5 {
                    self.line(
                        plume(j as f32 * 0.2),
                        plume((j + 1) as f32 * 0.2),
                        0.021,
                        POOL,
                    );
                }
            }
        }
        self.cone(o + Vec3::Y * 2.21, 0.08, 0.037, 0.42, 8, FOAM);
        self.orb(o + Vec3::Y * 2.66, Vec3::splat(0.10), 8, FOAM);
    }
    fn bench(&mut self, o: Vec3) {
        for side in [-0.74, 0.74] {
            for z in [-0.16, 0.18] {
                self.block(o + vec3(side, 0.21, z), vec3(0.077, 0.42, 0.07), IRON);
            }
            self.block(o + vec3(side, 0.7, -0.23), vec3(0.077, 0.62, 0.078), IRON);
            self.block(o + vec3(side, 0.42, 0.), vec3(0.11, 0.08, 0.65), IRON);
            if self.rtx {
                for j in 0..3 {
                    self.orb(
                        o + vec3(side, 0.64 + 0.16 * j as f32, -0.144),
                        vec3(0.022, 0.022, 0.009),
                        6,
                        BRASS,
                    );
                }
                self.orb(
                    o + vec3(side, 0.72, 0.19),
                    vec3(0.070, 0.058, 0.062),
                    8,
                    BRASS,
                );
            }
            self.line(
                o + vec3(side, 0.72, -0.23),
                o + vec3(side, 0.72, 0.19),
                0.044,
                IRON,
            );
            self.line(
                o + vec3(side, 0.72, 0.19),
                o + vec3(side, 0.42, 0.28),
                0.044,
                IRON,
            );
        }
        for i in 0..3 {
            let t = i as f32;
            self.block(
                o + vec3(0., 0.49, -0.12 + t * 0.17),
                vec3(1.86, 0.065, 0.155),
                0xce713f,
            );
            self.block(
                o + vec3(0., 0.64 + t * 0.16, -0.18),
                vec3(1.86, 0.133, 0.065),
                0xde8751,
            );
        }
    }
    fn lamp(&mut self, o: Vec3) {
        for (y, r, b, h, c) in [
            (0., 0.23, 0.17, 0.17, IRON),
            (0.17, 0.13, 0.08, 0.64, IRON),
            (0.81, 0.11, 0.11, 0.05, BRASS),
            (0.86, 0.064, 0.05, 1.86, IRON),
            (2.72, 0.13, 0.11, 0.11, BRASS),
            (2.83, 0.09, 0.22, 0.085, IRON),
            (2.91, 0.17, 0.245, 0.43, LAMP),
            (3.34, 0.32, 0.08, 0.19, IRON),
            (3.53, 0.08, 0., 0.15, BRASS),
        ] {
            self.cone(o + Vec3::Y * y, r, b, h, 8, c);
        }
        for i in [-1., 1.] {
            for z in [-1., 1.] {
                self.line(
                    o + vec3(0.11 * i, 2.88, 0.11 * z),
                    o + vec3(0.17 * i, 3.35, 0.17 * z),
                    0.016,
                    IRON,
                );
            }
        }
    }
    fn tree(&mut self, o: Vec3, index: usize) {
        let size = 0.93 + (index % 4) as f32 * 0.085;
        let leaves = [0x3baa74, 0x52bb6d, 0x52b998, 0x8dc849][index % 4];
        self.cone(o, 0.22, 0.117, size * 2.45, 8, 0x965839);
        for (x, y, z, scale, c) in [
            (-0.54, 2.35, 0.12, 0.72, 0x329e68),
            (0.51, 2.65, -0.05, 0.87, leaves),
            (0., 3.12, -0.2, 0.99, leaves),
            (0., 2.46, 0.58, 0.62, leaves),
        ] {
            let branch = o + vec3(x, y, z) * size;
            self.line(o + Vec3::Y * size * 1.34, branch, 0.077, 0x965839);
            self.orb(
                branch,
                vec3(1., 1.09, 1.) * size * scale,
                if self.rtx { 12 } else { 8 },
                c,
            );
            if self.rtx {
                // Smaller crowns soften silhouettes without adding draw calls.
                for j in 0..5 {
                    let a = TAU * j as f32 / 5. + index as f32 + y;
                    let tuft = branch + vec3(a.sin(), a.cos(), 0.55) * scale * size * 0.78;
                    self.orb(tuft, vec3(0.39, 0.42, 0.43) * scale * size, 8, c);
                }
            }
        }
    }
    fn pot(&mut self, o: Vec3, index: usize) {
        self.cone(o, 0.237, 0.32, 0.39, 10, 0xc46642);
        self.cone(o + Vec3::Y * 0.32, 0.359, 0.36, 0.095, 10, 0xffb889);
        self.orb(o + Vec3::Y * 0.46, vec3(0.38, 0.21, 0.38), 8, 0x339d67);
        for i in 0..7 {
            let t = TAU * i as f32 / 7.;
            let p = o + vec3(
                t.sin() * 0.22,
                0.62 + 0.067 * (i % 2) as f32,
                t.cos() * 0.22,
            );
            let flower = FLOWERS[(index + i) % FLOWERS.len()];
            if self.rtx && o.x.abs() < 5. {
                for j in 0..5 {
                    let a = TAU * j as f32 / 5. + t;
                    let petal = vec3(a.sin(), a.cos(), 0.) * 0.065;
                    self.orb(p + petal, vec3(0.064, 0.062, 0.038), 6, flower);
                }
                self.orb(p + Vec3::Z * 0.040, Vec3::splat(0.052), 6, 0xffd05c);
            } else {
                self.orb(p, Vec3::splat(0.113), 6, flower);
            }
        }
    }
    fn bunting(&mut self, l: Vec3, r: Vec3) {
        let pieces = ((l - r).length() * 2.75).round() as usize;
        let curve = |t: f32| l.lerp(r, t) - Vec3::Y * t * (1. - t) * 2.;
        for i in 0..pieces {
            let a = curve(i as f32 / pieces as f32);
            let b = curve((i + 1) as f32 / pieces as f32);
            self.line(a, b, 0.013, IRON);
            let p = (a + b) * 0.5 - Vec3::Y * 0.315;
            let c = FLOWERS[i % FLOWERS.len()];
            let start = (self.part.vertices.len() / 8) as u32;
            for x in [a.lerp(b, 0.13), p, a.lerp(b, 0.87)] {
                self.vertex(x, Vec3::Z, c)
            }
            self.part.indices.extend([start, start + 1, start + 2]);
        }
    }
    fn shop(&mut self, o: Vec3, i: usize) {
        let wall = [0xffd489, 0x8ddfcd, 0xffaa8e, 0x97c6eb, 0xe5bcde, 0xffecb2][i % 6];
        let roof = [0xc05543, 0x2b797b, 0x594e73, 0x377392, 0xa54a62][i % 5];
        let h = 4.23 + (i % 4) as f32 * 0.49;
        self.block(o + vec3(0., h * 0.5, -1.3), vec3(3.82, h, 2.6), wall);
        for y in [0.24, 2.36, h - 0.18] {
            self.block(o + vec3(0., y, -1.28), vec3(3.90, 0.14, 2.78), STONE);
        }
        for side in [-1., 1.] {
            self.block(
                o + vec3(1.80 * side, h * 0.5, 0.04),
                vec3(0.14, h, 0.11),
                STONE,
            );
        }
        for x in [-1.17, 0., 1.17] {
            for y in [1.18, 3.23] {
                let height = if x == 0. && y < 2. {
                    2.17
                } else if y < 2. {
                    1.52
                } else {
                    1.01
                };
                self.block(
                    o + vec3(x, y, 0.038),
                    vec3(0.92, height + 0.18, 0.09),
                    STONE,
                );
                if self.rtx && x == 0. && y < 2. {
                    for side in [-1., 1.] {
                        let base = o + vec3(side * 0.111, 1.01, 0.19);
                        self.line(base - Vec3::Y * 0.135, base + Vec3::Y * 0.135, 0.021, BRASS);
                        for y in [-0.11, 0.11] {
                            self.line(base + Vec3::Y * y, base + vec3(0., y, -0.070), 0.027, BRASS);
                        }
                    }
                }
                if self.rtx && y > 2. {
                    for side in [-1., 1.] {
                        self.block(
                            o + vec3(x + side * 0.50, y, 0.092),
                            vec3(0.095, 1.08, 0.10),
                            roof,
                        );
                    }
                    // Window flower boxes, filled beyond the edge of the sill.
                    let box_pos = o + vec3(x, y - 0.46, 0.253);
                    self.block(box_pos, vec3(0.87, 0.16, 0.23), 0xc46642);
                    self.block(box_pos + Vec3::Y * 0.077, vec3(0.90, 0.04, 0.25), STONE);
                    for j in 0..5 {
                        let sprig = box_pos + vec3((j as f32 - 2.) * 0.16, 0.16, 0.03);
                        self.orb(sprig, vec3(0.121, 0.11, 0.14), 6, 0x339d67);
                        self.orb(
                            sprig + vec3(0., 0.056, 0.112),
                            Vec3::splat(0.059),
                            6,
                            FLOWERS[(i + j) % 6],
                        );
                    }
                }
                let glass = if y > 2. && i.is_multiple_of(2) {
                    LAMP
                } else {
                    0x3e7994
                };
                self.block(o + vec3(x, y, 0.101), vec3(0.77, height, 0.054), glass);
                self.block(o + vec3(x, y + 0.12, 0.149), vec3(0.81, 0.05, 0.047), STONE);
                self.block(
                    o + vec3(x, y, 0.148),
                    vec3(0.052, height + 0.07, 0.052),
                    STONE,
                );
                self.block(
                    o + vec3(x, y - height * 0.5, 0.137),
                    vec3(0.98, 0.112, 0.25),
                    STONE,
                );
            }
        }
        self.block(o + vec3(0., h, -1.3), vec3(4., 0.16, 2.96), roof);
        for dir in [-1., 1.] {
            self.quad(
                o + vec3(0., h + 0.64, -1.3 + 0.77 * dir),
                vec3(0., -0.64, 0.77 * dir),
                Vec3::X * 2.0 * dir,
                ROOF | roof,
            );
        }
        self.block(o + vec3(0., h + 1.23, -1.3), vec3(4., 0.15, 0.19), roof);
        self.block(
            o + vec3(1.34, h + 0.94, -1.28),
            vec3(0.38, 1.67, 0.36),
            wall,
        );
        self.block(
            o + vec3(1.34, h + 1.78, -1.28),
            vec3(0.47, 0.16, 0.45),
            roof,
        );
        for j in 0..13 {
            let pos = (j as f32 - 6.) * 0.278;
            let c = if j % 2 == 1 { 0xfff3d9 } else { roof };
            self.quad(
                o + vec3(pos, 2.21, 0.43),
                vec3(0., -0.18, 0.39),
                Vec3::X * 0.139,
                c,
            );
            self.block(o + vec3(pos, 1.93, 0.819), vec3(0.278, 0.2, 0.03), c);
            if self.rtx {
                self.orb(o + vec3(pos, 1.836, 0.819), vec3(0.139, 0.095, 0.015), 8, c);
            }
        }
    }
    fn scenery(&mut self, r: f32) {
        self.fountain(vec3(0., 0., -r - 1.6));
        let z = |x: f32, offset: f32| -((r + offset).powi(2) - x * x).max(0.).sqrt();
        let fronts = ((r + 5.9) / 4.).floor() as i32;
        for j in -fronts..=fronts {
            let x = j as f32 * 4.;
            self.shop(vec3(x, 0., z(x, 5.2)), (j + fronts) as usize);
        }
        // Keep tall scenery on the sides and at the back. A low approach
        // angle must never put a tree or lamp in front of the active Mii.
        for side in [-1., 1.] {
            self.bench(vec3(side * 3.48, 0., z(3.48, 1.56)));
            self.pot(vec3(side * 1.85, 0., z(1.85, 1.12)), 3);
            self.pot(vec3(side * 4.74, 0., z(4.74, 1.85)), 4);
        }
        let count = ((r + 1.) / 5.).ceil() as usize;
        let mut last = None;
        for i in 0..=2 * count + 1 {
            let x = (i as f32 - (count as f32 + 0.5)) * 4.86;
            if x.abs() >= r + 1. {
                continue;
            }
            let o = vec3(x, 0., z(x, 1.34));
            self.lamp(o);
            let hook = o + Vec3::Y * 3.30;
            if let Some(prev) = last {
                self.bunting(prev, hook);
            }
            last = Some(hook);
        }
        let n = ((r + 3.) * 1.11).round() as usize;
        for i in 0..=n {
            let t = TAU * (i as f32 / n as f32 - 0.5) * 0.54;
            let dir = vec3(t.sin(), 0., -t.cos());
            if (t * (r + 3.)).abs() > 1.55 {
                self.tree(dir * (r + 3. + (i % 2) as f32 * 0.45), i);
            }
            if (dir.x * r).abs() > 6.2 {
                self.pot(dir * (r + 1.27), i);
            }
        }
        for j in 0..(2 * n) {
            let t = (j as f32 + 0.33) * TAU / (2 * n) as f32;
            let dir = vec3(t.sin(), 0., -t.cos());
            self.orb(
                dir * (r + 6.85),
                vec3(1.87, 0.57, 1.13),
                8,
                if j % 2 == 0 { 0x4ea156 } else { 0x53b36a },
            );
        }
    }
}
pub(super) struct Town {
    pipeline: Pipeline,
    shadow: Pipeline,
    mesh: Geometry,
    depth: Option<Target>,
    baked: i32,
    mirror: Option<Target>,
    reflected: Option<(Mat4, i32, i32, bool)>,
}
impl Town {
    pub(super) unsafe fn new(ctx: &gl::Context, radius: f32, rtx: bool) -> Result<Self, String> {
        // Keep the larger material program out of the other themes entirely.
        let fragment = include_str!("town.frag");
        let enhanced =
            rtx.then(|| fragment.replacen("#version 300 es", "#version 300 es\n#define RTX", 1));
        let pipeline = Pipeline::new(
            ctx,
            include_str!("town.vert"),
            enhanced.as_deref().unwrap_or(fragment),
        )?;
        let shadow = Pipeline::new(
            ctx,
            include_str!("shadow.vert"),
            include_str!("shadow.frag"),
        )
        .inspect_err(|_| ctx.delete_program(pipeline.id))?;
        let mesh = Geometry::new(ctx, &Builder::square(radius, rtx), 0).inspect_err(|_| {
            ctx.delete_program(pipeline.id);
            ctx.delete_program(shadow.id)
        })?;
        Ok(Self {
            pipeline,
            shadow,
            mesh,
            depth: None,
            baked: -1,
            mirror: None,
            reflected: None,
        })
    }
    pub(super) unsafe fn release(self, ctx: &gl::Context) {
        self.mesh.release(ctx);
        ctx.delete_program(self.pipeline.id);
        ctx.delete_program(self.shadow.id);
        if let Some(depth) = self.depth {
            depth.release(ctx)
        }
        if let Some(mirror) = self.mirror {
            mirror.release(ctx)
        }
    }
    #[allow(clippy::too_many_arguments)]
    pub(super) unsafe fn draw(
        &mut self,
        ctx: &gl::Context,
        sun: Sun,
        vp: Mat4,
        target: Option<gl::Framebuffer>,
        sw: i32,
        sh: i32,
        clock: f32,
        weather: i32,
        radius: f32,
        pitch: f32,
        cast: Cast,
    ) {
        let extent = radius + 10.;
        let lamp =
            Mat4::orthographic_rh_gl(-extent, extent, -extent, extent, -extent * 2., extent * 2.)
                * Mat4::look_at_rh(sun.light, Vec3::ZERO, Vec3::Y);
        let rtx = sun.style == 12;
        let side = if sun.shadows && rtx {
            [0, 768, 1536][sun.quality as usize]
        } else if sun.shadows && sun.style < 7 && sun.style != 2 {
            [0, 512, 1024][sun.quality as usize]
        } else {
            0
        };
        if self.depth.as_ref().map_or(0, |t| t.size[0]) != side {
            Renderer::prepare(ctx, &mut self.depth, [side, side], true);
            self.baked = -1;
        }
        if rtx {
            // Half-resolution planar reflection capped at 768². Reproject only
            // when the camera or lighting changes. Moving residents are drawn
            // separately from the live atlas.
            let size = if sun.quality == 2 && weather != 3 {
                [(sw / 2).clamp(1, 768), (sh / 2).clamp(1, 768)]
            } else {
                [0, 0]
            };
            if self.mirror.as_ref().map(|t| t.size) != Some(size) {
                Renderer::prepare(ctx, &mut self.mirror, size, false);
                self.reflected = None;
            }
        }
        ctx.bind_vertex_array(Some(self.mesh.vao));
        if let Some(depth) = &self.depth {
            if self.baked != sun.key {
                ctx.use_program(Some(self.shadow.id));
                ctx.bind_framebuffer(gl::FRAMEBUFFER, Some(depth.fbo));
                ctx.viewport(0, 0, side, side);
                ctx.clear(gl::DEPTH_BUFFER_BIT);
                ctx.uniform_matrix_4_f32_slice(
                    self.shadow.loc("lamp_mvp"),
                    false,
                    &lamp.to_cols_array(),
                );
                // The first six indices are the floor, receiver only.
                ctx.draw_elements(gl::TRIANGLES, self.mesh.count - 6, gl::UNSIGNED_INT, 24);
                self.baked = sun.key;
            }
        }
        ctx.bind_framebuffer(gl::FRAMEBUFFER, target);
        ctx.viewport(0, 0, sw, sh);
        let sky = match sun.key {
            2 => [1., 0.74, 0.65],
            3 => [0.14, 0.18, 0.35],
            _ => [0.60, 0.88, 0.97],
        };
        ctx.clear_color(sky[0], sky[1], sky[2], 1.);
        ctx.clear(gl::COLOR_BUFFER_BIT | gl::DEPTH_BUFFER_BIT);
        let p = &self.pipeline;
        ctx.use_program(Some(p.id));
        ctx.uniform_matrix_4_f32_slice(p.loc("vp"), false, &vp.to_cols_array());
        ctx.uniform_matrix_4_f32_slice(p.loc("lamp"), false, &lamp.to_cols_array());
        ctx.uniform_3_f32_slice(p.loc("key_dir"), &sun.light.to_array());
        ctx.uniform_1_i32(p.loc("light_id"), sun.key);
        ctx.uniform_1_i32(p.loc("style"), sun.style);
        ctx.uniform_1_i32(p.loc("quality"), sun.quality);
        ctx.uniform_1_i32(p.loc("weather"), weather);
        ctx.uniform_1_f32(p.loc("time"), clock);
        ctx.uniform_1_f32(p.loc("exposure"), sun.exposure);
        ctx.uniform_1_f32(p.loc("radius"), radius);
        unit(ctx, 3, self.depth.as_ref().map(|t| t.depth));
        ctx.uniform_1_i32(p.loc("shadow_map"), 3);
        ctx.uniform_1_i32(p.loc("shadows"), self.depth.is_some() as i32);
        if rtx {
            ctx.uniform_3_f32(p.loc("eye"), 0., pitch.sin(), pitch.cos());
            ctx.uniform_2_f32(p.loc("pixel"), 1. / sw as f32, 1. / sh as f32);
            ctx.uniform_1_i32(p.loc("cast_map"), 1);
            ctx.uniform_1_i32(p.loc("has_cast"), cast.is_some() as i32);
            unit(ctx, 1, cast.map(|s| s.0));
            if let Some((_, light_view)) = cast {
                ctx.uniform_matrix_4_f32_slice(
                    p.loc("light_view"),
                    false,
                    &light_view.to_cols_array(),
                );
            }
            ctx.uniform_1_i32(p.loc("mirror_map"), 2);
            ctx.uniform_1_i32(p.loc("has_mirror"), self.mirror.is_some() as i32);
            if let Some(mirror) = &self.mirror {
                let key = (vp, sun.key, weather, self.depth.is_some());
                if self.reflected != Some(key) {
                    unit(ctx, 2, None);
                    ctx.bind_framebuffer(gl::FRAMEBUFFER, Some(mirror.fbo));
                    ctx.viewport(0, 0, mirror.size[0], mirror.size[1]);
                    ctx.clear_color(0., 0., 0., 0.);
                    ctx.clear(gl::COLOR_BUFFER_BIT | gl::DEPTH_BUFFER_BIT);
                    ctx.uniform_1_i32(p.loc("mirrored"), 1);
                    let reflected = vp * Mat4::from_scale(vec3(1., -1., 1.));
                    ctx.uniform_matrix_4_f32_slice(p.loc("vp"), false, &reflected.to_cols_array());
                    ctx.draw_elements(gl::TRIANGLES, self.mesh.count - 6, gl::UNSIGNED_INT, 24);
                    ctx.uniform_1_i32(p.loc("mirrored"), 0);
                    ctx.uniform_matrix_4_f32_slice(p.loc("vp"), false, &vp.to_cols_array());
                    ctx.bind_framebuffer(gl::FRAMEBUFFER, target);
                    ctx.viewport(0, 0, sw, sh);
                    self.reflected = Some(key);
                }
                unit(ctx, 2, mirror.color);
            }
        }
        ctx.draw_elements(gl::TRIANGLES, self.mesh.count, gl::UNSIGNED_INT, 0);
        if rtx {
            unit(ctx, 1, None);
            unit(ctx, 2, None);
        }
        ctx.bind_vertex_array(None);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reflected_mesh_excludes_ground_and_keeps_materials_separate() {
        for rtx in [false, true] {
            let town = Builder::square(3.6, rtx);
            let mut tags = std::collections::BTreeSet::new();
            for (i, &vertex) in town.indices.iter().enumerate() {
                let tag = town.vertices[vertex as usize * 8 + 7] as u32 >> 8;
                assert_eq!(tag == PAVING >> 24, i < 6);
                tags.insert(tag);
            }
            assert_eq!(tags.contains(&7), rtx); // timber
            assert_eq!(tags.contains(&9), rtx); // foliage
            assert_eq!(tags.contains(&12), rtx); // spray
            assert!(tags.contains(&(WATER >> 24)));
        }
    }
}
