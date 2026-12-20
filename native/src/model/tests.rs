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
    if generated {
        std::fs::remove_dir_all(&root).unwrap();
    }
}
