//! Numeric CharInfo and RFL fields. Android handles the existing console QR
//! codecs. Here we only map editor palettes and silhouettes for each target.
use super::{num, tables::*, text};
use crate::app::{data::*, fresh, valid_avatar};
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use serde_json::{json, Value};
use std::io::Read;

pub const TARGETS: [&str; 5] = ["Wii", "Wii U", "3DS", "Switch", "Switch 2"];
fn random<const N: usize>() -> Option<[u8; N]> {
    let mut raw = [0; N];
    std::fs::File::open("/dev/urandom")
        .ok()?
        .read_exact(&mut raw)
        .ok()?;
    Some(raw)
}
pub fn char_bytes(d: &Value, sex: Option<u8>) -> Option<[u8; 88]> {
    if !valid_avatar(d) {
        return None;
    }
    let mut b = [0; 88];
    if let Some(raw) = B64.decode(text(&d["raw"])).ok().filter(|v| v.len() == 88) {
        b.copy_from_slice(&raw)
    } else {
        b[..16].copy_from_slice(&random::<16>()?);
        b[6] = (b[6] & 15) | 64;
        b[8] = (b[8] & 63) | 128;
    }
    b[16..38].fill(0);
    for (i, u) in text(&d["name"]).encode_utf16().take(10).enumerate() {
        if i == 9 && (0xd800..0xdc00).contains(&u) {
            break;
        }
        b[16 + i * 2..18 + i * 2].copy_from_slice(&u.to_le_bytes());
    }
    b[39] = num(&d["color"]) as u8;
    if let Some(sex) = sex {
        b[40] = sex
    }
    b[41] = num(&d["height"]) as u8;
    b[42] = num(&d["weight"]) as u8;
    for (i, k) in KEYS.iter().enumerate() {
        b[45 + i] = num(&d[*k]) as u8
    }
    Some(b)
}
pub fn read_char(b: &[u8]) -> Option<Value> {
    if b.len() != 88 || b[39] > 11 || b[40] > 1 || b[41] > 127 || b[42] > 127 {
        return None;
    }
    let mut d = fresh(0);
    let name = String::from_utf16(
        &b[16..36]
            .chunks_exact(2)
            .map(|pair| u16::from_le_bytes([pair[0], pair[1]]))
            .take_while(|u| *u != 0)
            .collect::<Vec<_>>(),
    )
    .ok()?;
    d["name"] = json!(if name.trim().is_empty() {
        "Invité"
    } else {
        name.trim()
    });
    d["raw"] = json!(B64.encode(b));
    d["color"] = json!(b[39]);
    d["height"] = json!(b[41]);
    d["weight"] = json!(b[42]);
    d["pose"] = json!(0);
    for (i, k) in KEYS.iter().enumerate() {
        if b[45 + i] > MAX_VALUES[i] {
            return None;
        }
        d[*k] = json!(b[45 + i]);
    }
    valid_avatar(&d).then_some(d)
}
pub fn slots(key: &str) -> &'static [i32] {
    match key {
        "skin" => &[0, 1, 2, 3, 4, 5],
        "hair_color" | "beard_color" | "brow_color" => &[8, 1, 2, 3, 4, 5, 6, 7],
        "iris" => &[8, 9, 10, 11, 12, 13],
        "lip" => &[19, 20, 21, 22, 23],
        "frame" => &[8, 14, 15, 16, 17, 18],
        "color" => &[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
        _ => &[],
    }
}
pub fn swatch(key: &str, i: i32) -> &'static str {
    let palette: &[&str] = match key {
        "skin" => &SKIN,
        "color" => &FAVORITE,
        _ => &COMMON,
    };
    if key.ends_with("_color") && i == 8 {
        return "1e1a18";
    }
    palette.get(i as usize).copied().unwrap_or("000000")
}
fn rgb(hex: &str) -> [f32; 3] {
    let n = u32::from_str_radix(hex.trim_start_matches('#'), 16).unwrap_or(0);
    [
        (n >> 16 & 255) as f32,
        (n >> 8 & 255) as f32,
        (n & 255) as f32,
    ]
}
fn saturation(c: [f32; 3]) -> f32 {
    let max = c[0].max(c[1]).max(c[2]);
    (max - c[0].min(c[1]).min(c[2])) / max.max(1.0)
}
pub fn nearest(key: &str, hex: &str, options: &[i32]) -> i32 {
    let c = rgb(hex);
    let mut best = f32::MAX;
    let mut chosen = 0;
    for &i in options {
        let v = rgb(swatch(key, i));
        let mut diff = 0.30 * (v[0] - c[0]).powi(2)
            + 0.59 * (v[1] - c[1]).powi(2)
            + 0.11 * (v[2] - c[2]).powi(2);
        if key.ends_with("_color") && saturation(c) < 0.17 {
            diff += 0.12 * 255.0 * 255.0 * saturation(v).powi(2)
        }
        if diff < best {
            best = diff;
            chosen = i
        }
    }
    chosen
}
fn adjust(d: &mut Value, key: &str, new: i32) {
    let old = num(&d[key]) as usize;
    if key == "eye" || key == "brow" {
        let (table, max): (&[u8], i32) = if key == "eye" {
            (&EYE_ZERO, 7)
        } else {
            (&BROW_ZERO, 11)
        };
        let k = format!("{key}_rot");
        d[&k] = json!((num(&d[&k]) + table[new as usize] as i32 - table[old] as i32).clamp(0, max))
    }
    d[key] = json!(new)
}
pub fn convert(source: &Value, target: usize) -> Value {
    let mut d = source.clone();
    let wii = target == 0;
    let nx = target >= 3;
    let name = text(&source["name"])
        .trim()
        .chars()
        .filter(|&c| !c.is_control() && c != '%' && c != '\\' && c.len_utf16() == 1)
        .take(10)
        .collect::<String>();
    d["name"] = json!(if name.trim().is_empty() {
        "Mii"
    } else {
        name.trim()
    });
    if num(&d["glasses3d"]) > 0 {
        d["glasses"] = d["glasses3d"].clone()
    }
    if d["island_hair"] == 116 {
        d["hair"] = json!(30)
    } else if let Some(h) = LEGACY_CUTS.get((num(&d["legacy_hair"]) - 1) as usize) {
        d["hair"] = json!(h)
    }
    for k in ["face", "nose", "eye", "mouth", "stache", "brow"] {
        let mut id = num(&d[format!("island_{k}")]);
        if id == 0 {
            continue;
        }
        if k == "mouth" && (56..=63).contains(&id) {
            id = 1 + [0, 1, 4, 5, 7, 11, 27, 29][(id - 56) as usize]
        }
        if k == "stache" {
            d[k] = json!(id.min(5))
        } else if id <= 1 + MAX_VALUES[KEYS.iter().position(|v| *v == k).unwrap()] as i32 {
            d[k] = json!(id - 1)
        }
    }
    if num(&d["stubble3d"]) > 0 {
        d["beard"] = json!(4)
    }
    for k in [
        "skin",
        "hair_color",
        "brow_color",
        "beard_color",
        "iris",
        "lip",
        "frame",
        "color",
    ] {
        let choices: &[i32] = if wii && k == "lip" {
            &slots(k)[..3]
        } else if !nx || k == "color" {
            slots(k)
        } else if k == "skin" {
            &NX_SKIN
        } else {
            &ALL_COLORS
        };
        let old = num(&d[k]);
        if !choices.contains(&old) || d["custom"][k].is_string() {
            let hex = d["custom"][k].as_str().unwrap_or_else(|| swatch(k, old));
            d[k] = json!(nearest(k, hex, choices));
        }
    }
    for &(k, map) in SHAPES {
        if nx && k == "glasses" {
            continue;
        }
        let first = MAX_VALUES[KEYS.iter().position(|v| *v == k).unwrap()] as usize + 1 - map.len();
        if let Some(&v) = map.get((num(&d[k]) - first as i32) as usize) {
            adjust(&mut d, k, v)
        }
    }
    d["eye_size"] = json!(num(&d["eye_size"]).min(7));
    d["brow_y"] = json!(num(&d["brow_y"]).max(3));
    d["stache_y"] = json!(num(&d["stache_y"]).min(16));
    if let Some(n) =
        [1, 2, 3, 3, 3, 3, 3, 3, 1, 2, 1, 2, 3].get((num(&d["island_beard"]) - 1) as usize)
    {
        d["beard"] = json!(n)
    }
    for &(k, default, _) in EXTRA {
        d[k] = json!(default)
    }
    d["custom"] = json!({});
    d["raw"] = json!("");
    d["outfit"] = outfit();
    for k in ["mood", "pose", "shirt", "accessory", "snout"] {
        d[k] = json!(0)
    }
    if wii {
        for &(k, map) in REPLACE {
            let first = FIELDS.iter().find(|f| f.0 == k).unwrap().3 as i32 + 1;
            if let Some(&v) = map.get((num(&d[k]) - first) as usize) {
                adjust(&mut d, k, v)
            }
        }
        if !TEXTURES.contains(&[num(&d["lines"]), 0]) {
            d["lines"] = json!(0)
        }
        if d["lines"] != 0 || !TEXTURES.contains(&[0, num(&d["makeup"])]) {
            d["makeup"] = json!(0)
        }
        for k in ["eye_tall", "brow_tall", "mouth_tall"] {
            d[k] = json!(3)
        }
    }
    d
}
pub fn wii_write(d: &Value, sex: u8) -> Option<[u8; 74]> {
    let mut raw = [0; 74];
    raw[0] = sex << 6;
    for (i, u) in text(&d["name"]).encode_utf16().take(10).enumerate() {
        raw[2 + 2 * i..4 + 2 * i].copy_from_slice(&u.to_be_bytes());
    }
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .ok()?
        .as_secs();
    let stamp = (now.saturating_sub(1136073600) >> 2) as u32 & 0x0fff_ffff | 0x8000_0000;
    raw[24..28].copy_from_slice(&stamp.to_be_bytes());
    raw[28..32].copy_from_slice(&random::<4>()?);
    raw[28] &= 127;
    raw[33] = 4;
    for (key, at, shift, max) in FIELDS {
        let mut v = num(&d[key]);
        if key == "texture" {
            v = TEXTURES
                .iter()
                .position(|t| *t == [num(&d["lines"]), num(&d["makeup"])])? as i32
        }
        if !slots(key).is_empty() {
            v = slots(key).iter().position(|x| *x == v)? as i32
        }
        if !(0..=max as i32).contains(&v) {
            return None;
        }
        let bytes = ((v as u16) << shift).to_be_bytes();
        raw[at] |= bytes[0];
        raw[at + 1] |= bytes[1];
    }
    Some(raw)
}
pub fn wii_read(raw: &[u8]) -> Option<Value> {
    if !matches!(raw.len(), 74 | 76) {
        return None;
    }
    if raw.len() == 76 {
        let mut crc = 0u16;
        for b in raw {
            crc ^= (*b as u16) << 8;
            for _ in 0..8 {
                crc = (crc << 1) ^ if crc & 0x8000 != 0 { 0x1021 } else { 0 }
            }
        }
        if crc != 0 {
            return None;
        }
    }
    if raw[22] > 128
        || raw[23] > 128
        || raw[36] & 4 != 0
        || raw[40] & 3 != 0
        || raw[42] & 16 != 0
        || raw[48] & 1 != 0
    {
        return None;
    }
    let name = raw[2..22]
        .chunks_exact(2)
        .map(|p| u16::from_be_bytes([p[0], p[1]]))
        .take_while(|v| *v != 0)
        .collect::<Vec<_>>();
    if name
        .iter()
        .any(|u| *u < 32 || (0xd800..=0xdfff).contains(u))
    {
        return None;
    }
    let mut d = fresh(0);
    d["name"] = json!(String::from_utf16(&name).ok()?.trim());
    for (k, i, s, max) in FIELDS {
        let mask = (max as u16 + 1).next_power_of_two() - 1;
        let mut value = ((u16::from_be_bytes([raw[i], raw[i + 1]]) >> s) & mask) as usize;
        if matches!(k, "height" | "weight") {
            value = (raw[i + usize::from(k == "weight")] as usize).min(127)
        }
        if value > max as usize || (k == "brow_y" && value < 3) {
            return None;
        }
        if k == "texture" {
            d["lines"] = json!(TEXTURES[value][0]);
            d["makeup"] = json!(TEXTURES[value][1])
        } else {
            d[k] = json!(slots(k).get(value).copied().unwrap_or(value as i32))
        }
    }
    d["brow_tall"] = json!(3);
    read_char(&char_bytes(&d, Some((raw[0] >> 6) & 1))?)
}
