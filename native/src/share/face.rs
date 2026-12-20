//! Map on-device Face2Mii landmarks to editor controls. Never persist an image.
use super::{
    console::nearest,
    num,
    tables::{ALL_COLORS, NX_SKIN},
    text,
};
use crate::app::{
    data::{BROW_ZERO, EYE_ZERO, SKIN},
    fresh, valid_avatar,
};
use serde_json::{json, Value};

pub fn from_observation(v: &Value) -> Option<Value> {
    let mut d = fresh(4);
    let measure = |k: &str| v[k].as_f64().unwrap_or(0.0);
    for k in [
        "ratio", "jaw", "eyes", "opening", "gap", "brow", "nose", "mouth", "smile", "teeth",
    ] {
        if !v[k].is_number() {
            return None;
        }
    }
    d["name"] = json!("Mon Mii");
    let ratio = measure("ratio");
    let jaw = measure("jaw");
    d["face"] = json!(if measure("chin") < 0.22 && jaw < 0.69 {
        9
    } else if measure("temple") > 0.91 && jaw > 0.79 && ratio > 1.17 {
        3
    } else if ratio < 1.17 {
        7
    } else if jaw < 0.63 {
        9
    } else if ratio > 1.36 {
        4
    } else {
        1
    });
    d["hair"] = json!(match text(&v["hairStyle"]) {
        "long" => 85,
        "fringe" => 33,
        "volume" => 5,
        "crop" => 67,
        "quiff" => 68,
        "short" => 45,
        "bare" => 30,
        _ => 62,
    });
    for (key, source) in [
        ("skin", "skin"),
        ("hair_color", "hair"),
        ("brow_color", "browColor"),
        ("beard_color", "beardColor"),
        ("frame", "frameColor"),
        ("iris", "iris"),
    ] {
        let hex = v[source].as_str()?.trim_start_matches('#');
        if hex.len() != 6 || !hex.bytes().all(|b| b.is_ascii_hexdigit()) {
            return None;
        }
        let slot = nearest(key, hex, if key == "skin" { &NX_SKIN } else { &ALL_COLORS });
        d[key] = json!(slot);
        let mut value = hex.to_string();
        if key == "skin" {
            let calibrated = SKIN[slot as usize];
            value.clear();
            for offset in [0, 2, 4] {
                let rgb = u8::from_str_radix(&hex[offset..offset + 2], 16).ok()? as f32;
                let reference =
                    u8::from_str_radix(&calibrated[offset..offset + 2], 16).ok()? as f32;
                let adjusted = (0.88 * rgb + 0.12 * reference).round() as u8;
                value.push_str(&format!("{adjusted:02x}"))
            }
        }
        d["custom"][key] = json!(value);
    }
    d["beard"] = json!(num(&v["beard"]).clamp(0, 5));
    d["stache"] = json!(num(&v["stache"]).clamp(0, 5));
    d["stache_size"] = json!(3);
    d["stache_y"] = json!(9);
    d["mouth_y"] = json!(13);
    d["glasses"] = json!(if v["glasses"] == true {
        num(&v["frameShape"]).clamp(1, 19)
    } else {
        0
    });
    d["glass_size"] = json!(num(&v["frameSize"]).clamp(0, 7));
    d["glass_y"] = json!(11);
    let brow = if measure("brow") > 0.095 { 7 } else { 17 };
    let opening = measure("opening");
    let smile = measure("smile");
    let eye = if opening < 0.044 {
        18
    } else if opening < 0.068 {
        2
    } else if opening < 0.076 && smile > 0.015 {
        25
    } else {
        32
    };
    d["brow"] = json!(brow);
    d["eye"] = json!(eye);
    let scaled =
        |field: &str, factor: f64| (measure(field) * factor).round().clamp(-1000., 1000.) as i32;
    d["brow_rot"] = json!((BROW_ZERO[brow] as i32 + scaled("browTilt", 26.)).clamp(0, 11));
    d["eye_rot"] = json!((EYE_ZERO[eye] as i32 + scaled("eyeTilt", 19.)).clamp(0, 7));
    d["eye_size"] = json!((scaled("eyes", 19.) - 1).clamp(2, 5));
    d["eye_gap"] = json!(scaled("gap", 13.).clamp(2, 5));
    d["eye_tall"] = json!(scaled("opening", 45.).clamp(1, 5));
    d["brow_y"] = json!((14 - scaled("brow", 32.)).clamp(7, 12));
    d["brow_gap"] = d["eye_gap"].clone();
    d["nose"] = json!(if measure("nose") > 0.29 { 5 } else { 1 });
    d["nose_size"] = json!((scaled("nose", 21.) - 3).clamp(1, 5));
    let teeth = measure("teeth");
    d["mouth"] = json!(if teeth > 0.033 && smile > 0.003 {
        22
    } else if teeth > 0.05 {
        2
    } else if smile > 0.012 {
        19
    } else {
        23
    });
    d["mouth_tall"] = json!((2 + scaled("teeth", 16.)).clamp(2, 5));
    d["mouth_size"] = json!((scaled("mouth", 11.) - 1).clamp(2, 5));
    valid_avatar(&d).then_some(d)
}

const METRICS: [&str; 6] = [
    "lightQuality",
    "hairQuality",
    "eyeQuality",
    "frameQuality",
    "beardQuality",
    "jawQuality",
];
const GROUPS: [(&str, &[&str]); 6] = [
    ("Teint", &["skin", "face", "lines"]),
    ("Cheveux", &["hair", "hair_color", "brow_color"]),
    (
        "Regard",
        &[
            "eye", "eye_rot", "eye_size", "eye_tall", "eye_gap", "iris", "brow", "brow_y",
            "brow_rot",
        ],
    ),
    ("Lunettes", &["glasses", "frame", "glass_size"]),
    ("Pilosité", &["stache", "beard", "beard_color"]),
    (
        "Contours",
        &["mouth", "mouth_size", "mouth_tall", "nose", "nose_size"],
    ),
];

fn quality(sample: &Value, i: usize) -> f64 {
    sample[METRICS[i]].as_f64().unwrap_or(0.62).clamp(0.08, 1.0)
}

// Match colors using evidence from the corresponding region. A bright,
// front-facing portrait can carry more weight than a shadowed side view.
fn combine(samples: &[Value]) -> Option<Value> {
    let mut result = samples.last()?.clone();
    if samples.len() < 2 {
        return Some(result);
    }
    for (field, v) in result.as_object_mut()? {
        if !v.is_number() {
            continue;
        }
        let mut values = samples
            .iter()
            .filter_map(|s| s[field].as_f64())
            .collect::<Vec<_>>();
        values.sort_by(f64::total_cmp);
        let x = if values.len() == 2
            && !matches!(
                field.as_str(),
                "frameSize" | "frameShape" | "beard" | "stache"
            ) {
            (values[0] + values[1]) / 2.0
        } else {
            values[values.len() / 2]
        };
        *v = json!(x);
    }
    for (key, group) in [
        ("skin", 0),
        ("hair", 1),
        ("browColor", 1),
        ("iris", 2),
        ("beardColor", 4),
    ] {
        let mut sum = [0.0; 3];
        let mut weights = 0.0;
        for photo in samples {
            let weight = quality(photo, group);
            let hex = photo[key].as_str()?.trim_start_matches('#');
            for (i, total) in sum.iter_mut().enumerate() {
                *total +=
                    weight * (u8::from_str_radix(hex.get(i * 2..i * 2 + 2)?, 16).ok()? as f64);
            }
            weights += weight;
        }
        let rgb = sum
            .iter()
            .map(|n| format!("{:02x}", (n / weights).round() as u8))
            .collect::<String>();
        result[key] = json!(rgb);
    }
    for (key, group) in [
        ("glasses", 3),
        ("hairStyle", 1),
        ("beard", 4),
        ("stache", 4),
    ] {
        let mut best = 0.;
        for sample in samples.iter().rev() {
            let score = samples
                .iter()
                .filter(|v| v[key] == sample[key])
                .map(|v| quality(v, group))
                .sum::<f64>();
            if score > best {
                best = score;
                result[key] = sample[key].clone()
            }
        }
    }
    if result["glasses"] == true {
        let best = samples
            .iter()
            .filter(|s| s["glasses"] == true)
            .max_by(|a, b| quality(a, 3).total_cmp(&quality(b, 3)))?;
        for key in ["frameShape", "frameSize", "frameColor"] {
            result[key] = best[key].clone()
        }
    }
    Some(result)
}

fn variant(s: &mut Value, id: usize) {
    let mut d = s["face_base"].clone();
    if !d.is_object() {
        return;
    }
    if id == 1 {
        d["eye_tall"] = json!((num(&d["eye_tall"]) + 1).min(6));
        d["mouth"] = json!(if d["mouth"] != 19 { 19 } else { 22 });
        d["brow_y"] = json!((num(&d["brow_y"]) - 1).max(0));
    } else if id == 2 {
        d["hair"] = json!(match num(&d["hair"]) {
            67 => 51,
            33 => 76,
            45 => 67,
            85 => 96,
            5 => 21,
            68 => 55,
            62 => 45,
            30 => 30,
            _ => 62,
        });
        d["eye"] = json!(if d["eye"] != 2 { 2 } else { 32 });
        d["face"] = json!(if d["face"] != 0 { 0 } else { 1 });
    }
    for (i, (_, group)) in GROUPS.iter().enumerate() {
        if s["face_locks"][i] == true && s["face_result"].is_object() {
            for &key in *group {
                d[key] = s["face_result"][key].clone();
                if let Some(color) = s["face_result"]["custom"].get(key) {
                    d["custom"][key] = color.clone()
                }
            }
        }
    }
    s["face_variant"] = json!(id);
    s["face_result"] = d;
}
pub fn receive(s: &mut Value, raw: &str) -> Option<()> {
    let mut v = serde_json::from_str::<Value>(raw).ok()?;
    from_observation(&v)?;
    // Keep at most one temporary comparison thumbnail, and never embed it
    // in the landmarks, the Mii, a backup or an outbound transfer.
    s["face_compare"] = v.as_object_mut()?.remove("compare").unwrap_or(Value::Null);
    s["face_show"] = json!(false);
    if s["face_add"] != true || !s["face_samples"].is_array() {
        s["face_samples"] = json!([]);
        s["face_locks"] = json!([false, false, false, false, false, false]);
    }
    s["face_add"] = json!(false);
    let list = s["face_samples"].as_array_mut()?;
    if list.len() >= 5 {
        return None;
    }
    list.push(v);
    s["face_base"] = from_observation(&combine(list)?)?;
    variant(s, 0);
    Some(())
}
pub fn controls(s: &Value, items: &mut Vec<Value>) {
    let samples = super::list(&s["face_samples"]);
    if samples.is_empty() {
        return;
    }
    items.push(super::tabs(
        &["Fidèle", "Doux", "Variante"],
        num(&s["face_variant"]) as usize,
        "share.face.variant",
    ));
    if s["face_compare"].is_string() {
        items.push(super::btn(
            if s["face_show"] == true {
                "Masquer la photo"
            } else {
                "Comparer avec la photo"
            },
            "share.face.compare",
            "",
            "portrait",
        ));
        if s["face_show"] == true {
            items.push(
                json!({"type":"image","label":"Portrait de référence","base64":s["face_compare"]}),
            );
        }
    }
    if samples.len() < 5 {
        items.push(super::btn(
            &format!("Combiner une autre photo · {}/5", samples.len()),
            "share.face.add",
            "",
            "plus",
        ))
    }
    items.push(super::section("Verrouiller des traits"));
    items.push(super::line(
        "Les traits verrouillés restent identiques entre les variantes et les photos combinées.",
    ));
    let buttons = GROUPS
        .iter()
        .enumerate()
        .map(|(i, (name, _))| {
            let mut b = super::btn(name, "share.face.lock", &i.to_string(), "");
            let confidence =
                samples.iter().map(|v| quality(v, i)).sum::<f64>() / samples.len() as f64;
            b["detail"] = json!(if confidence > 0.76 {
                "Mesure solide"
            } else if confidence > 0.49 {
                "Mesure moyenne"
            } else {
                "À vérifier"
            });
            b["selected"] = json!(s["face_locks"][i] == true);
            b
        })
        .collect();
    items.push(super::grid(buttons));
}
pub fn update(s: &mut Value, action: &str, arg: &str) {
    match action {
        "share.face.compare" => s["face_show"] = json!(s["face_show"] != true),
        "share.face.variant" => variant(s, arg.parse::<usize>().unwrap_or(0).min(2)),
        "share.face.lock" => {
            if let Some(i) = arg.parse::<usize>().ok().filter(|n| *n < GROUPS.len()) {
                if let Some(lock) = s["face_locks"].get_mut(i) {
                    *lock = json!(*lock != true)
                }
            }
        }
        "share.face.add" if super::list(&s["face_samples"]).len() < 5 => {
            s["face_add"] = json!(true);
            super::effect(s, "pick", "face")
        }
        _ => {}
    }
}
