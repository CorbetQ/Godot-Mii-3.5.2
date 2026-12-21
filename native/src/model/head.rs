use super::accessories::smooth;
use super::*;
const HEAD_HEIGHT: [f32; 16] = [
    0., 0., 3., 0., 0., 0., 3., 3., 1.5, -2., 1.5, 3., -2., -1., -2., -2.,
];
const CHIN_Y: [f32; 16] = [
    0., 0.5, -0.5, -3.1, 0., -0.5, -2.7, -1., 0.2, 0., 0.2, -4.5, 0., 0., -0.7, -3.3,
];
const CHIN_Z: [f32; 16] = [
    0., 0., 0., 0., 1.8, 3., 0., 0., 0., 0., 0., 0.7, 0., 0.3, 1.3, 0.,
];
const HAIR: &str = "art/collection/hair";
const FACE: &str = "art/collection/face";
const ISLAND: &str = "art/collection/island";

fn bridge(a: &Avatar, face: usize, y: f32) -> f32 {
    if face == 0 {
        return 25.14;
    }
    let Some(im) = a.png(&format!("{HAIR}/MiiFaceline{:02}_Pos", face - 1)) else {
        return 25.14;
    };
    if im.dimensions() != (32, 32) {
        return 25.14;
    }
    let mut depths = [0.; 32];
    let mut prev = im.get_pixel(15, 0)[3];
    for i in 1..32 {
        let cur = im.get_pixel(15, i as u32)[3];
        depths[i] = depths[i - 1] + cur.wrapping_sub(prev) as i8 as f32 / 82.;
        prev = cur;
    }
    let row = ((80.594 - y) * 32. / 100.237 - 0.5).clamp(0., 31.);
    let i = row as usize;
    25.14 + depths[i] * (1. - row.fract()) + depths[(i + 1).min(31)] * row.fract() - depths[15]
}
fn tone(
    part: &mut Part,
    root: Mat4,
    style: usize,
    base: Color,
    accent: Color,
    front: bool,
    shorten: bool,
) {
    if style == 0 && !shorten {
        return;
    }
    let to_local = root.inverse();
    for v in part.vertices.chunks_exact_mut(8) {
        let mut p = to_local.transform_point3(Vec3::from_slice(v));
        if style > 0 {
            // Gradient UV is affine on the lock, so the narrow two-tone seam
            // remains sharp even on large triangles. All five modes share a ramp.
            v[6] = match style {
                1 => (51. - p.y) / 39.,
                2 if front => 1.,
                2 => (p.z - 13.) / 16.,
                3 => (p.x + 1.) * 0.5,
                4 => (p.y - 39.) / 24.,
                5 => (-10. - p.z) / 17.,
                _ => 0.,
            };
            v[7] = 0.5;
        }
        if shorten {
            let fringe =
                smooth(12., 24., p.z) * smooth(25., 37., p.y) * (1. - smooth(38., 55., p.y));
            p.y += 5.5 * fringe;
            p.z -= 1.4 * fringe;
            v[..3].copy_from_slice(&root.transform_point3(p).to_array());
        }
    }
    if style > 0 {
        part.normal = None;
        part.color = WHITE;
        part.albedo = Some(texture(RgbaImage::from_fn(128, 1, |x, _| {
            let f = smooth(0., 127., x as f32);
            image::Rgba(std::array::from_fn(|k| {
                ((base[k] * (1. - f) + accent[k] * f) * 255.).round() as u8
            }))
        })));
    }
}

fn hair(a: &mut Avatar, head: Mat4, offset: f32, face: usize) {
    let dye = a.color("hair_color");
    let skin = a.color("skin");
    let top = a.shirt();
    let style = a.n("hair_tone");
    let accent = a.color("tips");
    let shorten = a.n("fringe") > 0;
    let mirror = if a.n("flip") == 1 { -1. } else { 1. };
    let root = head * trans(0., offset, 0.);
    let alt =
        a.n("island_hair") + a.n("legacy_hair") + a.n("island_front") + a.n("island_back") > 0;
    let mut wearing = a.n("island_hair") == 116;
    if alt && !wearing {
        let catalog: Value = (a.read)("art/collection/hair/catalog.json")
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_default();
        let groups = if a.n("island_hair") > 0 {
            vec![("All", a.n("island_hair"))]
        } else if a.n("legacy_hair") > 0 {
            vec![("AllLegacy", a.n("legacy_hair"))]
        } else {
            vec![
                ("Back", a.n("island_back").max(1)),
                ("Parts", a.n("hair_part")),
                ("Front", a.n("island_front").max(1)),
            ]
        };
        let pin = [
            "",
            "UpperCenter",
            "UpperLeft",
            "UpperRight",
            "UpperLeftRight",
            "MiddleCenter",
            "MiddleLeft",
            "MiddleRight",
            "MiddleLeftRight",
            "LowerCenter",
            "LowerLeft",
            "LowerRight",
            "LowerLeftRight",
        ][a.n("hair_pin").min(12)];
        let hat = matches!(a.o("hat"), 1..=6 | 11) || a.n("accessory") >= 4;
        for (group, id) in groups {
            if id == 0 {
                continue;
            }
            let Some(number) = catalog[group][id - 1].as_u64() else {
                continue;
            };
            let base = format!("{HAIR}/MiiHair{group}{number:03}");
            let mut candidates = vec![];
            if hat {
                candidates.push(format!("{HAIR}/MiiHair{group}Hat{number:03}"));
            }
            if !hat || group != "Parts" {
                candidates.push(base.clone());
            }
            'piece: for prefix in candidates {
                let mut options = vec![];
                if !pin.is_empty() && matches!(group, "Parts" | "Back") {
                    options.push(format!("{prefix}_{pin}"));
                }
                if group != "Parts" {
                    options.push(prefix);
                }
                for key in options {
                    let mut paths = Vec::new();
                    if mirror < 0. {
                        paths.push((format!("{key}_Flip"), root));
                    }
                    paths.push((key.clone(), root * scale(mirror, 1., 1.)));
                    for (path, transform) in paths {
                        if a.model(&path, "hair", dye, transform).is_none() {
                            continue;
                        }
                        if style == 0 {
                            let maps =
                                a.png(&key)
                                    .or_else(|| if key != base { a.png(&base) } else { None });
                            let normal = a.png(&format!("{key}_Nrm")).map(texture);
                            let part = a.parts.last_mut().unwrap();
                            part.normal = normal;
                            if let Some(mut map) = maps {
                                // The island pack stores ambient shade, painted
                                // sheen, secondary sheen and lock variation in
                                // RGBA. Fold them into a single opaque albedo.
                                let pale = smooth(0.65, 1., dye[0].max(dye[1]).max(dye[2]));
                                for p in map.pixels_mut() {
                                    let shadow = 0.77
                                        + 0.23 * p[0] as f32 / 255.
                                        + 0.035 * (p[3] as f32 / 255. - 0.5);
                                    let glint = (0.046 * p[1] as f32 + 0.019 * p[2] as f32)
                                        * (1. - 0.65 * pale);
                                    for k in 0..3 {
                                        p[k] = (255. * dye[k] * shadow
                                            + glint * [1., 0.91, 0.84][k])
                                            .round()
                                            as u8;
                                    }
                                    p[3] = 255;
                                }
                                part.albedo = Some(texture(map));
                                part.color = WHITE;
                            }
                        } else {
                            tone(
                                a.parts.last_mut().unwrap(),
                                root,
                                style,
                                dye,
                                accent,
                                group == "Front",
                                false,
                            );
                        }
                        a.model(&format!("{path}_Deco"), "hat", top, transform);
                        wearing = true;
                        break 'piece;
                    }
                }
            }
        }
    }
    if wearing && face == 0 {
        a.model(
            "portraits/Forehead1_30",
            "skin",
            skin,
            root * trans(0., 0.4, 0.) * scale(0.979, 0.989, 0.966),
        );
    }
    if !wearing {
        let id = a.n("hair").min(131);
        for (key, name, tint) in [
            ("Hair1", "hair", dye),
            ("Forehead1", "skin", skin),
            ("Cap1", "hat", top),
        ] {
            let cap = if key == "Cap1" {
                a.png(&format!("portraits/Cap_{id}")).map(texture)
            } else {
                None
            };
            if let Some(part) = a.model(
                &format!("portraits/{key}_{id}"),
                name,
                tint,
                root * scale(mirror, 1., 1.),
            ) {
                part.albedo = cap;
                if name == "hair" {
                    tone(part, root, style, dye, accent, false, shorten);
                }
            }
        }
        for key in ["fringe", "back_hair"] {
            let id = a.n(key);
            if id > 0 {
                if let Some(part) = a.model(
                    &format!("art/collection/wardrobe/{key}{id}"),
                    "hair",
                    dye,
                    root * scale(mirror, 1., 1.),
                ) {
                    tone(part, root, style, dye, accent, key == "fringe", false);
                }
            }
        }
    }
}

pub(super) fn build(a: &mut Avatar, head: Mat4) {
    let h = head * trans(0., -0.59, 0.) * uniform(0.021);
    let skin = a.color("skin");
    let face = a.n("island_face").min(16);
    let classic = a.n("face").min(11);
    let i = if face > 0 { face - 1 } else { classic };
    let offset = HEAD_HEIGHT[i];
    let (key, mask_key, base) = if face > 0 {
        (
            format!("{FACE}/MiiHead{i:02}"),
            format!("{FACE}/MiiHead{i:02}Mask"),
            h * uniform(100.),
        )
    } else {
        (
            format!("portraits/Faceline_{i}"),
            format!("portraits/Mask_{i}"),
            h,
        )
    };
    let start = a.parts.len();
    let tint = complexion(a, skin);
    if let Some(part) = a.model(&key, "skin", skin, base) {
        if let Some(im) = tint {
            part.albedo = Some(im);
            part.color = WHITE;
        }
    }
    hair(a, h, offset, face);
    if a.n("ears") == 5 {
        for sign in [-1., 1.] {
            let at = h * trans(sign * 28.472, 21. + offset, 1.6);
            body::ball(a, "ear", skin, at, vec3(6.8, 7.616, 3.8));
            let inner = std::array::from_fn(|k| skin[k] * 0.74 + rgb(0x9a4f3a)[k] * 0.26);
            body::ball(
                a,
                "ear",
                inner,
                at * trans(0.75 * sign, 0., 3.05),
                vec3(4.216, 4.148, 1.03),
            );
            body::ball(
                a,
                "hat",
                rgb(0xffe7aa),
                at * trans(0., -5., 3.),
                Vec3::splat(2.35),
            );
            let gold = a.parts.last_mut().unwrap();
            gold.roughness = 0.32;
            gold.metallic = 0.65;
        }
    } else if a.n("ears") > 0 {
        for s in [-1., 1.] {
            let at = h
                * trans(24.1 * s, 22.9 + offset, 3.3)
                * Mat4::from_rotation_y(-0.5 * s)
                * Mat4::from_rotation_z(-0.28 * s)
                * scale(s * 100., 100., 100.);
            a.model(
                &format!("{ISLAND}/MiiEar{:02}", a.n("ears") - 1),
                "ear",
                skin,
                at,
            );
        }
    }
    accessories::head(a, head, start, offset * 0.021);
    let beard = a.color("beard_color");
    if a.n("island_beard") > 0 {
        let at = if face > 0 {
            trans(0., CHIN_Y[i], CHIN_Z[i])
        } else {
            trans(0., -offset, 0.12)
        };
        let key = format!("{ISLAND}/MiiBeard{:02}", a.n("island_beard") - 1);
        if a.model(&key, "beard", beard, h * at * uniform(100.))
            .is_some()
        {
            if let Some(mut shade) = a.png(&format!("{key}_Mim")) {
                // Some beards have two authored masks, others three.
                // Bake once rather than fetching all three on each frame.
                let layer = |suffix: &str| {
                    a.png(&format!("{key}_Mim_{suffix}"))
                        .filter(|m| m.dimensions() == shade.dimensions())
                };
                let shine = layer("2");
                let detail = layer("3");
                for (x, y, p) in shade.enumerate_pixels_mut() {
                    let glint = shine.as_ref().map_or(0, |m| m.get_pixel(x, y)[0]);
                    let detail = detail.as_ref().map_or(128, |m| m.get_pixel(x, y)[0]);
                    let dye = 0.84 * 255. + 0.12 * p[0] as f32 + 0.08 * detail as f32;
                    for k in 0..3 {
                        p[k] = (dye * beard[k] + 0.035 * glint as f32).round() as u8;
                    }
                    p[3] = 255;
                }
                let part = a.parts.last_mut().unwrap();
                part.albedo = Some(texture(shade));
                part.color = WHITE;
                part.roughness = 0.87;
            }
        }
    } else if matches!(a.n("beard"), 1..=3) {
        a.model(
            &format!("portraits/Beard_{}", a.n("beard")),
            "beard",
            beard,
            h * trans(0., -offset, 0.),
        );
    }
    let y = 36.5 - 1.5 * a.f("nose_y");
    let nose = h
        * trans(0., offset + y, bridge(a, face, y) + 0.86)
        * uniform(0.4 + 0.17 * a.f("nose_size"));
    let (key, line, map, nose) = if a.n("island_nose") > 0 {
        let key = format!("{FACE}/MiiNose{:02}", a.n("island_nose") - 1);
        (
            key.clone(),
            format!("{key}Line"),
            format!("{key}_NoseLine_Msk"),
            nose * uniform(100.),
        )
    } else {
        let id = a.n("nose");
        let line = format!("portraits/Noseline_{id}");
        (format!("portraits/Nose_{id}"), line.clone(), line, nose)
    };
    a.model(&key, "nose", skin, nose);
    let mask = decals::mask(a);
    if let Some(p) = a.model(&mask_key, "mask", WHITE, base) {
        p.albedo = Some(mask);
    }
    if let Some(mut im) = a.png(&map) {
        for pixel in im.pixels_mut() {
            pixel.0 = [255, 255, 255, pixel[3]];
        }
        if let Some(p) = a.model(&line, "noseline", rgb(0x422520), nose) {
            p.albedo = Some(texture(im));
        }
    }
    let y = 46. - 1.5 * a.f("glass_y");
    let at = h
        * trans(0., offset + y, bridge(a, face, y) + 2.36)
        * uniform(0.4 + 0.15 * a.f("glass_size"));
    let frame = a.color("frame");
    if a.n("glasses3d") > 0 {
        let key = format!("{ISLAND}/MiiGlass{:02}", a.n("glasses3d") - 1);
        let path = format!("{key}.geo");
        if let Some(parts) =
            (a.read)(&path).and_then(|bytes| geo(&bytes, "frame", frame, &[at * uniform(100.)]))
        {
            let shade = a.n("glass_tint").min(3);
            for (j, mut p) in parts.into_iter().enumerate() {
                if j == 0 {
                    p.normal = a.png(&format!("{key}_Nrm")).map(texture);
                    p.roughness = 0.33;
                } else {
                    if (j == 1) != (shade == 3) {
                        continue;
                    }
                    p.name = "lens".into();
                    p.roughness = 0.26;
                    p.color[3] = [0.035, 0.28, 0.63, 1.][shade];
                }
                a.parts.push(p);
            }
        }
    } else if a.n("glasses") > 0 {
        if let Some(im) = a.png(&format!("portraits/Glass_{}", a.n("glasses"))) {
            let pair = RgbaImage::from_fn(im.width() * 2, im.height(), |x, y| {
                *im.get_pixel(x.min(im.width() * 2 - 1 - x), y)
            });
            if let Some(p) = a.model("portraits/Glass_0", "glasses", frame, at) {
                p.albedo = Some(texture(pair));
            }
        }
    }
}

fn complexion(a: &Avatar, skin: Color) -> Option<Texture> {
    let makeup = a.n("makeup");
    let marks = a.n("lines");
    let beard = a.n("beard");
    let blush = a.n("blush3d");
    let layers = [
        ("FaceMake", makeup),
        ("Faceline", marks),
        (
            if blush > 7 { "MakeUpper" } else { "MakeLower" },
            if blush > 7 { blush - 7 } else { blush },
        ),
        ("WrinkleUpper", a.n("wrinkle_up")),
        ("WrinkleLower", a.n("wrinkle_low")),
        ("BeardShort", a.n("stubble3d")),
        ("Beard", beard.saturating_sub(3)),
    ];
    if layers.iter().all(|l| l.1 == 0) {
        return None;
    }
    let mut surface = RgbaImage::from_pixel(
        512,
        512,
        image::Rgba(skin.map(|v| (v * 255.).round() as u8)),
    );
    let dye = a.color("beard_color");
    let paint = a.color("eyeshadow");
    let transparent = a.n("hide_eyeshadow") != 0;
    let original = a.n("eyeshadow") == 100 && hex(&a.data["custom"]["eyeshadow"]).is_none();
    for (key, id) in layers {
        if id == 0 || key == "MakeUpper" && transparent {
            continue;
        }
        let classic = matches!(key, "FaceMake" | "Faceline" | "Beard");
        let file = if classic {
            format!("portraits/{key}_{id}")
        } else {
            format!("{FACE}/{key}{:02}", id - 1)
        };
        let Some(im) = a.png(&file) else {
            continue;
        };
        let (y0, n) = if key.ends_with("Upper") {
            (0, 256)
        } else if key.ends_with("Lower") {
            (256, 256)
        } else {
            (0, 512)
        };
        for y in 0..n {
            for x in 0..256 {
                let q = im.get_pixel(x * im.width() / 256, y * im.height() / n);
                let mut alpha = if classic {
                    q[3]
                } else {
                    q[0].max(q[1]).max(q[2])
                } as f32
                    / 255.;
                if alpha == 0. {
                    continue;
                }
                let color = match key {
                    "Beard" | "BeardShort" => dye,
                    "WrinkleUpper" | "WrinkleLower" => {
                        alpha *= 0.22;
                        rgb(0)
                    }
                    "MakeUpper" | "MakeLower" => {
                        alpha *= 0.35;
                        if key == "MakeUpper" && !original {
                            paint
                        } else {
                            rgb(0xf7827d)
                        }
                    }
                    "FaceMake" if matches!(makeup, 3 | 6 | 7 | 8) && y < 174 && q[0] < 240 => {
                        if transparent {
                            continue;
                        }
                        if original {
                            q.0.map(|k| k as f32 / 255.)
                        } else {
                            paint
                        }
                    }
                    _ => q.0.map(|k| k as f32 / 255.),
                };
                let p = surface.get_pixel_mut(x, y + y0);
                for k in 0..3 {
                    p[k] = (p[k] as f32 * (1. - alpha) + color[k] * 255. * alpha).round() as u8;
                }
            }
        }
    }
    for y in 0..512 {
        for x in 0..256 {
            surface.put_pixel(511 - x, y, *surface.get_pixel(x, y));
        }
    }
    Some(texture(surface))
}
