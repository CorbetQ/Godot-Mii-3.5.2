//! Bake the independent face layers on the original 512×512 authoring grid.
//! Preserve straight alpha: the GPU performs the final blend over the head.
use super::*;
use image::Rgba;

fn blend(dst: &mut Rgba<u8>, c: Color) {
    let a = c[3];
    let b = (1. - a) * dst[3] as f32 / 255.;
    if a <= 0.0 {
        return;
    }
    for i in 0..3 {
        dst[i] = ((255. * c[i] * a + dst[i] as f32 * b) / (a + b) + 0.5) as u8;
    }
    dst[3] = ((a + b) * 255. + 0.5) as u8;
}
fn turn(p: Vec2, r: f32) -> Vec2 {
    Vec2::from_angle(r).rotate(p)
}
fn sprite(
    dst: &mut RgbaImage,
    im: &RgbaImage,
    pos: Vec2,
    scale: Vec2,
    r: f32,
    ink: impl Fn([f32; 4], Vec2) -> Color,
) {
    if scale.x.abs() < 0.01 || scale.y.abs() < 0.01 {
        return;
    }
    // Paint directly at the distant portrait's sample rate, preserving
    // positions, UVs and custom colors in the original authoring units.
    let resolution = dst.width() as f32 / 512.;
    let pos = pos * resolution;
    let scale = scale * resolution;
    let size = vec2(im.width() as f32, im.height() as f32);
    let extent = (size * scale).length() * 0.5 + 1.;
    let start = (pos - extent).max(Vec2::ZERO).as_uvec2();
    let end = (pos + extent)
        .ceil()
        .min(Vec2::splat(dst.width() as f32))
        .as_uvec2();
    let inv = Vec2::from_angle(-r);
    let row = inv.rotate(Vec2::Y) / scale;
    let col = inv.rotate(Vec2::X) / scale;
    let base = size * 0.5 - 0.5 - inv.rotate(pos - 0.5) / scale;
    for y in start.y..end.y {
        let q = base + row * (y as f32);
        for x in start.x..end.x {
            let at = q + col * (x as f32);
            if at.min_element() < 0. || at.x >= size.x - 1. || at.y >= size.y - 1. {
                continue;
            }
            let i = at.x as u32;
            let j = at.y as u32;
            let f = at.fract();
            let a = im.get_pixel(i, j);
            let b = im.get_pixel(i + 1, j);
            let c = im.get_pixel(i, j + 1);
            let d = im.get_pixel(i + 1, j + 1);
            let rgba = std::array::from_fn(|k| {
                let t = a[k] as f32 * (1. - f.x) + b[k] as f32 * f.x;
                let u = c[k] as f32 * (1. - f.x) + d[k] as f32 * f.x;
                (t * (1. - f.y) + u * f.y) / 255.
            });
            blend(dst.get_pixel_mut(x, y), ink(rgba, at));
        }
    }
}
fn solid(mut c: Color, alpha: f32) -> Color {
    c[3] *= alpha;
    c
}
// Deterministic micro-grain in the source artwork's UVs. Keep the existing
// coverage, including custom transparent colours and feathered edges.
fn fibres(mut c: Color, alpha: f32, q: Vec2, height: u32) -> Color {
    if alpha > 0. {
        let seed = ((q.y as u32) << 16 | q.x as u32).wrapping_mul(0x9e37_79b9);
        let grain = (seed >> 24) as f32 * (1. / 255.) - 0.5;
        let value = 0.5 - q.y / height as f32;
        for channel in &mut c[..3] {
            *channel =
                (*channel * (1. + 0.13 * value) + grain * (0.019 + 0.045 * *channel)).clamp(0., 1.);
        }
    }
    solid(c, alpha)
}
fn feature(
    a: &Avatar,
    key: &str,
    classic: &str,
    other: &str,
    id: usize,
    digits: usize,
) -> (Option<RgbaImage>, bool) {
    if a.n(key) > 0 {
        if let Some(im) = a.png(&format!(
            "art/collection/face/{other}{:0digits$}",
            a.n(key) - 1
        )) {
            return (Some(im), true);
        }
    }
    (a.png(&format!("portraits/{classic}_{id}")), false)
}
fn face_key(data: &Value, channels: &[f32; 36]) -> u64 {
    use std::hash::{DefaultHasher, Hash, Hasher};
    let mut key = DefaultHasher::new();
    for (name, value) in data.as_object().into_iter().flatten() {
        if !matches!(name.as_str(), "channels" | "pose" | "outfit" | "guests") {
            name.hash(&mut key);
            value.hash(&mut key);
        }
    }
    // Eyelids, brows, mouth and eye overrides. A moving arm, head tilt or
    // camera gesture does not change the pixels of the painted face.
    for v in channels[5..13].iter().chain(&channels[22..31]) {
        key.write_u32(v.to_bits());
    }
    key.finish()
}

pub(super) fn mask(a: &Avatar) -> Texture {
    if let Some(cache) = a
        .cache
        .filter(|_| a.detail != Detail::Portrait && a.data["channels"].is_array())
    {
        return cache.face(face_key(a.data, &a.v), || paint(a));
    }
    paint(a)
}

fn paint(a: &Avatar) -> Texture {
    let side = if a.detail == Detail::Portrait {
        128
    } else {
        512
    };
    let mut dst = RgbaImage::new(side, side);
    let v = &a.v;
    let mood = a.n("mood");
    let eye_id = a.n("eye").min(79);
    let brow_id = a.n("brow").min(27);
    let iris = a.color("iris");
    let shadow = a.color("eyeshadow");
    let painted = a.n("hide_eyeshadow") == 0;
    let beard = a.color("beard_color");
    let brow = a.color("brow_color");
    let x = (1. + a.f("eye_size") * 0.4) * 5.34375 / 20.8;
    let y = x * (0.64 + a.f("eye_tall") * 0.12);
    let bx = (1. + a.f("brow_size") * 0.4) * 5.0625 / 20.8;
    let by = bx * (0.64 + a.f("brow_tall") * 0.12) * 1.05556;
    let er = (11.25 * (a.f("eye_rot") - EYE_ZERO[eye_id] as f32)).to_radians();
    let br = (11.25 * (a.f("brow_rot") - BROW_ZERO[brow_id] as f32)).to_radians();
    for j in 0..2 {
        let side = j as f32 * 2. - 1.;
        let blink = (v[5 + j] * 0.01).clamp(0., 1.);
        let external = v[10 + j] >= 0.;
        let style = if blink >= 0.76 {
            79
        } else if external {
            v[10 + j] as usize
        } else if mood == 1 || (mood == 4 && j == 1) {
            60
        } else {
            eye_id
        };
        let (im, custom) = if style == eye_id {
            feature(a, "island_eye", "Eye", "Eye", eye_id, 3)
        } else {
            (a.png(&format!("portraits/Eye_{style}")), false)
        };
        let p = vec2(
            256. + side * (a.f("eye_gap") * 7.1169 - 1. + v[30]),
            147.61 + 8.60875 * a.f("eye_y") - v[29],
        ) + turn(vec2(side * 76. * x, 0.), -side * er);
        let angle = -side * (er + v[28].to_radians());
        if let Some(im) = im {
            let s =
                vec2(-side * x, y * if blink >= 0.76 { 0.78 } else { 1. - blink }) * v[27] * 0.01;
            let shine = match style {
                2 => Some(vec2(93., 70.)),
                18 => Some(vec2(120., 64.)),
                25 => Some(vec2(103., 67.)),
                32 => Some(vec2(97., 69.)),
                _ => None,
            };
            let glint = if a.n("sparkle") > 0 {
                a.png(&format!(
                    "art/collection/face/Highlight{:02}",
                    a.n("sparkle") - 1
                ))
            } else {
                None
            };
            sprite(&mut dst, &im, p, s, angle, |[r, g, b, alpha], q| {
                let mut out = WHITE;
                let mut highlight = 0.;
                if let Some(pattern) = &glint {
                    let st = (q / vec2(152., 128.) - vec2(0.58, 0.44)) * 4. + 0.5;
                    if st.min_element() >= 0. && st.max_element() < 1. {
                        highlight = pattern.get_pixel(
                            (st.x * pattern.width() as f32) as u32,
                            (st.y * pattern.height() as f32) as u32,
                        )[0] as f32
                            / 255.;
                    }
                } else if let Some(center) = shine {
                    highlight = ((7. - q.distance(center + vec2(side * 8., -9.))) / 3.)
                        .clamp(0., 1.)
                        * 0.88;
                }
                let iris_light = 1. + (q.y / im.height() as f32 - 0.55) * 0.38;
                for k in 0..3 {
                    let tint = if custom || style == 20 {
                        shadow[k]
                    } else {
                        [0., 1., 1.][k]
                    };
                    out[k] = ((tint * r * (1. - g) + g) * (1. - b) + iris[k] * b * iris_light)
                        * (1. - highlight)
                        + highlight;
                }
                out[3] = alpha
                    * if !painted && (custom || style == 20) {
                        1. - r * (1. - g.max(b))
                    } else {
                        1.
                    };
                out
            });
            if blink < 0.45 && !external {
                for (id, lash) in [(a.n("lash"), true), (a.n("lid"), false)] {
                    if id == 0 {
                        continue;
                    }
                    let above = if lash { id < 6 } else { id <= 2 };
                    let kind = if lash { "Eyelash" } else { "Eyelid" };
                    let place = if above { "Upper" } else { "Lower" };
                    let idx = if lash {
                        if above {
                            id - 1
                        } else {
                            0
                        }
                    } else {
                        (id - 1) % 2
                    };
                    let Some(detail) = a.png(&format!("art/collection/face/{kind}{place}{idx:02}"))
                    else {
                        continue;
                    };
                    let mut lo = vec2(im.width() as f32, im.height() as f32);
                    let mut hi = Vec2::ZERO;
                    for (xx, yy, pixel) in im.enumerate_pixels() {
                        if pixel[3] > 0 {
                            let q = vec2(xx as f32, yy as f32);
                            lo = lo.min(q);
                            hi = hi.max(q);
                        }
                    }
                    let f = ((hi.x - lo.x) / 115.).clamp(0.55, 1.05);
                    let dy = (hi.y - lo.y) * 0.5 + f * if lash { 24. } else { 12. };
                    let local =
                        (lo + hi) * 0.5 - vec2(76., 64.) + vec2(0., if above { -dy } else { dy });
                    let shade = if lash {
                        rgb(0x291b18)
                    } else {
                        solid(rgb(0x6d3d30), 0.6)
                    };
                    sprite(
                        &mut dst,
                        &detail,
                        p + turn(local * s, angle),
                        s * vec2(f, if lash && !above { -f } else { f }),
                        angle,
                        |z, _| solid(shade, z[0]),
                    );
                }
            }
        }
        let (im, custom) = if v[12] >= 0. {
            (
                a.png(&format!("portraits/Eyebrow_{}", v[12] as usize)),
                false,
            )
        } else {
            feature(a, "island_brow", "Eyebrow", "Eyebrow", brow_id, 2)
        };
        if let Some(im) = im {
            let at = vec2(
                256. + side * a.f("brow_gap") * 7.1169,
                132.4 + 8.60875 * a.f("brow_y") - v[7] + side * v[23],
            ) + turn(vec2(side * 72. * bx, 0.), -side * br);
            sprite(
                &mut dst,
                &im,
                at,
                vec2(-side * bx, by),
                -side * (br + v[22].to_radians()),
                |z, q| fibres(brow, z[if custom { 0 } else { 3 }], q, im.height()),
            );
        }
        if a.n("island_stache") > 0 || a.n("stache") > 0 {
            let (im, custom) =
                feature(a, "island_stache", "Mustache", "Mustache", a.n("stache"), 2);
            if let Some(im) = im {
                let k = (1. + a.f("stache_size") * 0.4) * if custom { 0.148 } else { 4.5 / 16. };
                let at = vec2(
                    256. + side * k * if custom { 128. } else { 64. },
                    254.11 + 8.60875 * a.f("stache_y"),
                );
                sprite(&mut dst, &im, at, vec2(-side * k, k), 0., |z, q| {
                    fibres(beard, z[if custom { 0 } else { 3 }], q, im.height())
                });
            }
        }
    }
    let lip = a.color("lip");
    let upper = if a.data["custom"]["lip"].is_string() {
        lip.map(|x| x * 0.65)
    } else {
        rgb(UPPER[a.n("lip").min(99)])
    };
    let mouth = if v[8] >= 0. {
        v[8] as usize
    } else {
        [a.n("mouth"), 22, 2, 23, a.n("mouth")][mood.min(4)]
    };
    let island = if v[8] < 0. && matches!(mood, 0 | 4) {
        a.n("island_mouth").min(63)
    } else {
        0
    };
    const NO_LIP: [usize; 8] = [0, 1, 4, 5, 7, 11, 27, 29];
    let hide = a.n("hide_lipstick") != 0 || island > 55;
    let idx = if island > 55 {
        NO_LIP[island - 56]
    } else if island != 0 {
        island - 1
    } else {
        mouth
    };
    let src = if hide && NO_LIP.contains(&idx) {
        format!("art/collection/face/Mouth{idx:03}_NoLip")
    } else if island > 0 {
        format!("art/collection/face/Mouth{idx:03}")
    } else {
        format!("portraits/Mouth_{mouth}")
    };
    if let Some(im) = a.png(&src) {
        let size = (1. + a.f("mouth_size") * 0.4) * 6.1875 / 24.;
        let stretch = vec2(v[24], v[9] * (0.64 + a.f("mouth_tall") * 0.12)) * size * 0.01;
        sprite(
            &mut dst,
            &im,
            vec2(256., 234.07 + 8.60875 * a.f("mouth_y") - v[25]),
            stretch,
            v[26].to_radians(),
            |[r, g, b, alpha], _| {
                if hide {
                    return [b, b, b, alpha * (1. - (r + g).min(1.) * (1. - b))];
                }
                let mut out = WHITE;
                for k in 0..3 {
                    let pigment = lip[k] * r * (1. - g) + upper[k] * g;
                    out[k] = pigment * (1. + 0.062 * (r - g)) * (1. - b) + b;
                }
                out[3] = alpha;
                out
            },
        );
    }
    if a.n("mole") != 0 {
        if let Some(im) = a.png("portraits/Mole_1") {
            let at = vec2(
                142.13 + 14.234 * a.f("mole_x"),
                143.68 + 8.60875 * a.f("mole_y"),
            );
            sprite(
                &mut dst,
                &im,
                at,
                Vec2::splat((2. + a.f("mole_size") * 0.4) / 16.),
                0.,
                |z, _| solid(rgb(0), z[3]),
            );
        }
    }
    texture(dst)
}
