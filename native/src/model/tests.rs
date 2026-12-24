use super::*;
use serde_json::json;

fn validate(parts: &[Part]) {
    assert!(!parts.is_empty());
    for part in parts {
        assert!(
            !part.vertices.is_empty() && !part.indices.is_empty(),
            "{}",
            part.name
        );
        assert!(part.vertices.iter().all(|v| v.is_finite()));
        assert_eq!(part.vertices.len() % 8, 0);
        assert_eq!(part.indices.len() % 3, 0);
        assert!(part
            .indices
            .iter()
            .all(|&i| (i as usize) < part.vertices.len() / 8));
        for tex in [&part.albedo, &part.normal, &part.orm]
            .into_iter()
            .flatten()
        {
            assert_eq!(tex.rgba.len(), (tex.width * tex.height * 4) as usize);
        }
    }
}

fn inspect_glb(parts: &[Part]) -> Value {
    let b = glb(parts);
    let read = |k: usize| u32::from_le_bytes(b[k..k + 4].try_into().unwrap()) as usize;
    assert_eq!(&b[..4], b"glTF");
    assert_eq!(read(4), 2);
    assert_eq!(read(8), b.len());
    assert_eq!(&b[16..20], b"JSON");
    let end = 20 + read(12);
    let doc: Value = serde_json::from_slice(&b[20..end]).unwrap();
    assert_eq!(&b[end + 4..end + 8], b"BIN\0");
    assert_eq!(end + 8 + read(end), b.len());
    assert_eq!(doc["meshes"].as_array().unwrap().len(), parts.len());
    assert!(doc["buffers"][0]["uri"].is_null());
    for view in doc["bufferViews"].as_array().unwrap() {
        let start = view["byteOffset"].as_u64().unwrap() as usize;
        assert_eq!(start % 4, 0);
        assert!(start + view["byteLength"].as_u64().unwrap() as usize <= read(end));
    }
    doc
}

#[test]
fn posture_tall_thin_and_layered() {
    let avatar = json!({"height":127,"weight":0,"shirt":6,"accessory":2,
        "outfit":{"layer":1,"cut":5,"art":"13".repeat(72),"ink1":"e9ab3a","shoe":7}});
    let mut arms = avatar.clone();
    arms["pose"] = json!(2);
    let p = build(&avatar, &|_| None);
    let raised = build(&arms, &|_| None);
    validate(&p);
    validate(&raised);
    let high = |v: &[Part]| {
        v.iter()
            .filter(|p| p.name == "skin")
            .flat_map(|p| p.vertices.chunks_exact(8))
            .filter(|v| v[0].abs() > 0.21) // Hands, excluding the neck.
            .map(|v| v[1])
            .fold(0., f32::max)
    };
    assert!(high(&raised) > high(&p) + 0.55);
    assert!(p.iter().any(|p| p.color == rgb(0xe9ab3a)));
    inspect_glb(&p);
}

#[test]
fn rtx_retains_seams_artwork_and_group_budget() {
    let avatar = json!({"height":127,"weight":0,"pose":2,
        "outfit":{"art":"1".repeat(144),"ink1":"e9ab3a"}});
    let mut parts: Vec<Part> = (0..5).flat_map(|_| build(&avatar, &|_| None)).collect();
    let count = |v: &[Part]| v.iter().map(|p| p.indices.len() / 3).sum::<usize>();
    let original = count(&parts);
    let stamp = parts.iter().position(|p| p.color == rgb(0xe9ab3a)).unwrap();
    let pixels = parts[stamp].vertices.clone();
    refine_rtx(&mut parts);
    validate(&parts);
    assert!((1..=64_000).contains(&(count(&parts) - original)));
    assert!(pixels == parts[stamp].vertices);
    let jersey = parts
        .iter()
        .find(|p| p.name == "shirt" && p.vertices.len() == ((TOP.len() - 1) * 3 + 1) * 49 * 8)
        .unwrap();
    for row in jersey.vertices.chunks_exact(49 * 8) {
        let last = &row[48 * 8..];
        assert_eq!(&row[..6], &last[..6]);
        assert_eq!((row[6], last[6]), (0., 1.));
        for v in row.chunks_exact(8) {
            assert!(Vec3::from_slice(&v[3..]).is_normalized());
        }
    }
}

#[test]
fn malformed_geometry_is_rejected() {
    let bytes = [1, 3, u32::MAX, 0]
        .into_iter()
        .flat_map(u32::to_le_bytes)
        .collect::<Vec<_>>();
    for size in 0..=bytes.len() {
        assert!(geo(&bytes[..size], "hair", WHITE, &[Mat4::IDENTITY]).is_none());
    }
    let mut p = build(&json!({}), &|_| None);
    p[0].indices[0] = u32::MAX;
    assert!(glb(&p).is_empty());
    p[0].indices[0] = 0;
    p[0].vertices[3] = f32::NAN;
    assert!(glb(&p).is_empty());
}

#[test]
fn packed_portrait_and_island_glb() {
    // The test stages real archives in a private scratch directory when no
    // external build tree is available. The Android runtime never invokes Python.
    let mut generated = false;
    let root = std::env::var_os("PLAZA_MODEL_ASSETS")
        .map(std::path::PathBuf::from)
        .unwrap_or_else(|| {
            let scratch = std::env::temp_dir().join(format!(
                "plaza-test-model-{}-{}",
                std::process::id(),
                std::time::SystemTime::now()
                    .duration_since(std::time::UNIX_EPOCH)
                    .unwrap()
                    .as_nanos()
            ));
            std::fs::create_dir(&scratch).unwrap();
            generated = true;
            let script = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("pack.py");
            assert!(std::process::Command::new("python3")
                .arg(script)
                .arg(&scratch)
                .status()
                .unwrap()
                .success());
            scratch
        });
    let read = |s: &str| std::fs::read(root.join(s)).ok();
    let mut d = json!({"hair":62,"eye":2,"nose":1,"mouth":0,"fringe":1,"back_hair":4,"hair_tone":2,
        "outfit":{"neck":3,"bag":4,"hat":6}});
    let p = build(&d, &read);
    validate(&p);
    assert!(p.iter().filter(|p| p.name == "hair").count() >= 3);
    assert!(p.iter().any(|p| p.name == "hat" && p.metallic > 0.));
    let mask = |p: &[Part]| {
        p.iter()
            .find(|p| p.name == "mask")
            .unwrap()
            .albedo
            .as_ref()
            .unwrap()
            .rgba
            .chunks_exact(4)
            .filter(|pixel| pixel[3] > 0)
            .count()
    };
    let full = mask(&p);
    d["hide_lipstick"] = json!(1);
    let bare = mask(&build(&d, &read));
    assert!(bare > 500 && bare < full);
    let mut island = json!({"island_face":3,"island_hair":3,"island_nose":1,"glasses3d":2,"island_beard":3,"island_eye":3,
        "island_mouth":20,"outfit":{"island_top":1,"island_bottom":1,"island_shoes":1},"ears":1});
    let island_parts = build(&island, &read);
    validate(&island_parts);
    for (name, check_normal) in [("beard", false), ("frame", true)] {
        let part = island_parts.iter().find(|p| p.name == name).unwrap();
        let map = if check_normal {
            &part.normal
        } else {
            &part.albedo
        };
        assert!(map.is_some(), "missing material map for {name}");
    }
    let cache = Cache::default();
    let mut animated = island.clone();
    animated["channels"] = json!([12, 12, 0, 0, 0, 0, 0]);
    let painted = |v: &Value, cache: Option<&Cache>| {
        build_cached(v, &read, cache)
            .into_iter()
            .find(|p| p.name == "mask")
            .unwrap()
            .albedo
            .unwrap()
            .rgba
    };
    let open = painted(&animated, Some(&cache));
    animated["channels"][1] = json!(60);
    assert!(painted(&animated, Some(&cache)) == open);
    animated["channels"][5] = json!(94);
    let blink = painted(&animated, Some(&cache));
    assert!(blink != open && blink == painted(&animated, None));
    animated["hide_eyeshadow"] = json!(1);
    assert!(painted(&animated, Some(&cache)) == painted(&animated, None));
    island["hide_eyeshadow"] = json!(1);
    assert!(mask(&build(&island, &read)) < mask(&island_parts));
    for name in ["hair", "mask", "frame", "beard", "shirt", "pants", "shoes"] {
        assert!(island_parts.iter().any(|p| p.name == name), "{name}");
    }
    let doc = inspect_glb(&island_parts);
    assert!(doc["images"]
        .as_array()
        .unwrap()
        .iter()
        .all(|i| i["mimeType"] == "image/png" && i["uri"].is_null()));
    for (i, p) in island_parts.iter().enumerate() {
        if p.normal.is_some() {
            assert!(doc["meshes"][i]["primitives"][0]["attributes"]["TANGENT"].is_number());
        }
    }
    island.as_object_mut().unwrap().remove("hide_eyeshadow");
    let mut polished = build(&island, &read);
    let unchanged = island_parts;
    refine_rtx(&mut polished);
    validate(&polished);
    assert_eq!(polished.len(), unchanged.len());
    let mut enhanced = false;
    for (before, after) in unchanged.iter().zip(&polished) {
        assert_eq!(before.name, after.name);
        match before.name.as_str() {
            "mask" | "noseline" | "frame" | "lens" => {
                assert!(before.vertices == after.vertices && before.indices == after.indices);
            }
            "hair" if after.indices.len() > before.indices.len() => enhanced = true,
            _ => {}
        }
    }
    assert!(enhanced);
    if generated {
        std::fs::remove_dir_all(&root).unwrap();
    }
}

fn triangle() -> Vec<u8> {
    let mut p = blank("piece", WHITE);
    p.vertices = vec![
        -1., -1., 0., 0., 0., 1., 0., 0., 1., -1., 0., 0., 0., 1., 1., 0., 0., 1., 0., 0., 0., 1.,
        0.5, 1.,
    ];
    p.indices = vec![0, 1, 2];
    p.albedo = Some(texture(RgbaImage::from_pixel(
        2,
        2,
        image::Rgba([22, 88, 123, 255]),
    )));
    glb(&[p])
}

fn replace_json(data: &[u8], edit: impl FnOnce(&mut Value)) -> Vec<u8> {
    let end = 20 + u32::from_le_bytes(data[12..16].try_into().unwrap()) as usize;
    let mut doc: Value = serde_json::from_slice(&data[20..end]).unwrap();
    edit(&mut doc);
    let mut text = serde_json::to_vec(&doc).unwrap();
    while text.len() % 4 != 0 {
        text.push(b' ');
    }
    let mut out = data[..20].to_vec();
    out.extend_from_slice(&text);
    out.extend_from_slice(&data[end..]);
    let len = out.len() as u32;
    out[8..12].copy_from_slice(&len.to_le_bytes());
    out[12..16].copy_from_slice(&(text.len() as u32).to_le_bytes());
    out
}

#[test]
fn glb_accessory_rejects_external_resources_and_invalid_structure() {
    let raw = triangle();
    assert!(valid_glb(&raw));
    for size in [0, 1, 12, 24, 48, raw.len() - 1] {
        assert!(!valid_glb(&raw[..size]));
    }
    for edit in [
        (|v: &mut Value| v["buffers"][0]["uri"] = json!("a.bin")) as fn(&mut Value),
        |v| v["images"][0]["uri"] = json!("outside.png"),
        |v| v["animations"] = json!([]),
        |v| v["nodes"][1]["children"] = json!([0]),
        |v| v["nodes"][1]["scale"] = json!([0, 0, 0]),
        |v| v["bufferViews"][0]["byteOffset"] = json!(u64::MAX),
        |v| v["accessors"][0]["count"] = json!(60001),
        |v| v["meshes"][0]["primitives"][0]["indices"] = json!(0),
        |v| v["images"][0]["bufferView"] = json!(999),
        |v| v["accessors"][1]["byteOffset"] = json!(128),
    ] {
        assert!(!valid_glb(&replace_json(&raw, edit)));
    }
}

#[test]
fn private_accessory_requires_matching_digest_and_follows_anchor() {
    use sha2::{Digest, Sha256};
    let raw = triangle();
    let id = format!("{:x}", Sha256::digest(&raw));
    let path = format!("pieces/{id}.glb");
    let read = |s: &str| (s == path).then(|| raw.clone());
    let mut d = json!({"outfit":{"model":id,"anchor":0}});
    let hat = build(&d, &read);
    let y = |kind: &str, parts: &[Part]| {
        let p = parts.iter().find(|p| p.name == kind).unwrap();
        p.vertices.chunks_exact(8).map(|p| p[1]).sum::<f32>() / (p.vertices.len() / 8) as f32
    };
    assert!(y("hat", &hat) > 2.);
    d["outfit"]["anchor"] = json!(1);
    let badge = build(&d, &read);
    assert!(y("piece", &badge) < 1.2);
    d["outfit"]["rise3d"] = json!(90);
    let higher = build(&d, &read);
    assert!((y("piece", &higher) - y("piece", &badge) - 0.262).abs() < 0.005);
    d["outfit"]["model"] = json!("0".repeat(64));
    let mismatch = build(&d, &|s| s.starts_with("pieces/").then(|| raw.clone()));
    assert!(!mismatch.iter().any(|p| p.name == "piece"));
    d["outfit"]["model"] = json!("../private");
    let _ = build(&d, &|s| {
        assert!(!s.starts_with("pieces/"));
        None
    });
}
