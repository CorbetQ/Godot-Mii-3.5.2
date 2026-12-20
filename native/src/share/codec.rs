//! Plaza 1 envelopes: the same, bounded JSON is used by files and the QR reader.
//! A local transfer has a stricter allow-list: no personal notes or local files.
use super::{console, num, text};
use crate::app::{
    data::{EXTRA, FAVORITE},
    fresh, prepare, valid_avatar,
};
use crate::create::pose::{self, CHANNELS, REST};
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use flate2::{write::ZlibEncoder, Compression, Decompress, FlushDecompress, Status};
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::io::{Read, Write};

pub const LOCAL: [&str; 6] = ["model", "anchor", "size3d", "rise3d", "depth3d", "turn3d"];
fn prune_local(outfit: &mut Value) {
    if let Some(obj) = outfit.as_object_mut() {
        obj.retain(|key, value| {
            !LOCAL.contains(&key.as_str())
                && !(key.starts_with("island_") && *value == 0)
                && !(key.ends_with("_dye") && *value == "")
                && !(matches!(key.as_str(), "hat_size" | "hat_depth") && *value == 20)
                && !(key == "hat_lift" && *value == 25)
        });
    }
}

pub fn card(d: &Value, local: bool) -> Value {
    // Whitelist the avatar schema. Do not copy arbitrary DB keys into an export.
    let mut profile = fresh(0);
    for (key, v) in profile.as_object_mut().unwrap() {
        if let Some(val) = d.get(key) {
            *v = val.clone()
        }
    }
    for k in ["raw", "nick", "birthday"] {
        if k == "raw" || local {
            profile[k] = json!("")
        }
    }
    if !local {
        if let Some(meme) = d.get("meme_id") {
            profile["meme_id"] = meme.clone()
        }
        for &(key, default, _) in EXTRA {
            if num(&profile[key]) == default as i32 {
                profile.as_object_mut().unwrap().remove(key);
            }
        }
    }
    prune_local(&mut profile["outfit"]);
    profile
}
pub fn file(d: &Value) -> Value {
    json!({"version":1,"avatar":card(d,false)})
}

pub fn look(d: &Value) -> Value {
    let mut out = json!({"shirt":d["shirt"],"accessory":d["accessory"],"outfit":d["outfit"]});
    if out["outfit"]["top"] == "" {
        let c = d["custom"]["color"]
            .as_str()
            .unwrap_or(FAVORITE[(num(&d["color"]) as usize).min(11)]);
        out["outfit"]["top"] = json!(c.trim_start_matches('#'));
    }
    prune_local(&mut out["outfit"]);
    out
}
pub fn apply_look(d: &Value, value: &Value) -> Option<Value> {
    let mut preview = d.clone();
    if !value["outfit"].is_object() || value["outfit"]["top"].as_str()?.is_empty() {
        return None;
    }
    for k in ["shirt", "accessory", "outfit"] {
        preview[k] = value[k].clone()
    }
    if preview["accessory"].is_null() {
        preview["accessory"] = json!(0)
    }
    if !valid_avatar(&preview) {
        return None;
    }
    Some(prepare(&preview))
}

fn unpack(value: &str, prefix: &str, limit: usize) -> Option<Value> {
    if value.len() > 4096 {
        return None;
    }
    let bytes = B64.decode(value.strip_prefix(prefix)?).ok()?;
    let mut decoder = Decompress::new(true);
    let mut buffer = vec![0u8; limit + 1];
    let status = decoder
        .decompress(&bytes, &mut buffer, FlushDecompress::Finish)
        .ok()?;
    if status != Status::StreamEnd
        || decoder.total_out() > limit as u64
        || decoder.total_in() != bytes.len() as u64
    {
        return None;
    }
    buffer.truncate(decoder.total_out() as usize);
    serde_json::from_slice(&buffer).ok()
}
pub fn pack(prefix: &str, value: &Value) -> Option<String> {
    let mut encoder = ZlibEncoder::new(Vec::new(), Compression::default());
    encoder.write_all(value.to_string().as_bytes()).ok()?;
    Some(format!("{prefix}{}", B64.encode(encoder.finish().ok()?)))
}

pub fn incoming(kind: &str, value: &str) -> Option<Value> {
    let envelope = match kind {
        "extra_animation" => return Some(json!({"kind":"clip","items":[decode_clip(value)?]})),
        "extra_look" => {
            return validate_bundle(
                &json!({"version":1,"kind":"look","items":[unpack(value,"LOOK1:",2048)?]}),
            )
        }
        "code" => unpack(value, "MP1:", 8192)?,
        "avatar" | "switch2" | "ver3" | "uds" => {
            if value.len() > 32768 {
                return None;
            }
            let raw = B64.decode(value).ok()?;
            let d = match raw.len() {
                74 | 76 if kind == "avatar" => Some(console::wii_read(&raw)?),
                88 => Some(console::read_char(&raw)?),
                _ => None,
            };
            if let Some(avatar) = d {
                return Some(json!({"kind":"mii","items":[avatar]}));
            }
            if kind != "avatar" {
                return None;
            }
            serde_json::from_slice(&raw).ok()?
        }
        _ => return None,
    };
    let avatar = &envelope["avatar"];
    if envelope["version"] != 1 || !valid_avatar(avatar) {
        return None;
    }
    let d = prepare(&card(avatar, false));
    Some(json!({"kind":"mii","items":[d]}))
}
pub fn validate_bundle(b: &Value) -> Option<Value> {
    let kind = b["kind"].as_str()?;
    let items = b["items"].as_array()?;
    if b["version"] != 1 || items.is_empty() || items.len() > if kind == "mii" { 30 } else { 1 } {
        return None;
    }
    let mut clean = Vec::new();
    for d in items {
        if LOCAL.iter().any(|k| d["outfit"].get(*k).is_some()) {
            return None;
        }
        clean.push(match kind {
            "mii" if valid_avatar(d) => prepare(&card(d, true)),
            "look" => {
                let v = apply_look(&fresh(0), d)?;
                json!({"shirt": v["shirt"],"accessory": v["accessory"],"outfit":v["outfit"]})
            }
            "clip" => decode_clip(&encode_clip(d)?)?,
            _ => return None,
        });
    }
    Some(json!({"kind":kind,"items":clean}))
}

// ANIM1 stores a sparse delta to the previous pose, followed by the original
// six-byte checksum. Keep bounds before slicing, including the optional hinges.
pub fn encode_clip(track: &Value) -> Option<String> {
    if !pose::valid(track) {
        return None;
    }
    let name = text(&track["name"]);
    if name.chars().count() > 24 || name.chars().any(|c| c.is_control()) {
        return None;
    }
    let frames = track["frames"].as_array()?;
    let mut raw = vec![
        name.len() as u8,
        num(&track["duration"]) as u8 | if track["loop"] == true { 128 } else { 0 },
        frames.len() as u8,
    ];
    raw.extend(name.as_bytes());
    let mut prev = REST;
    for frame in frames {
        let mut pose = REST;
        let mut mask = 0u32;
        for (i, v) in frame["v"].as_array()?.iter().enumerate() {
            pose[i] = num(v);
            if i < 32 && prev[i] != pose[i] {
                mask |= 1 << i
            }
        }
        if mask.count_ones() >= 28 {
            mask = u32::MAX
        }
        let hinges = pose[32..] != prev[32..];
        let curve = num(&frame["curve"]) as u16;
        let mut header = num(&frame["at"]) as u16 | (curve << 10);
        if hinges {
            header |= 1 << 14
        }
        if mask == u32::MAX {
            header |= 1 << 15
        }
        raw.extend(header.to_le_bytes());
        if mask != u32::MAX {
            raw.extend(mask.to_le_bytes())
        }
        for i in 0..32 {
            if mask & (1 << i) != 0 {
                raw.push((pose[i] - CHANNELS[i].1) as u8)
            }
        }
        if hinges {
            raw.extend(pose[32..].iter().map(|n| (n + 125) as u8))
        }
        if curve == 5 {
            raw.extend(frame["ease"].as_array()?.iter().map(|v| num(v) as u8))
        }
        prev = pose;
    }
    raw.extend(&Sha256::digest(&raw)[..6]);
    Some(format!("ANIM1:{}", B64.encode(raw)))
}
fn decode_clip(code: &str) -> Option<Value> {
    if code.len() > 2706 {
        return None;
    }
    let enc = code.strip_prefix("ANIM1:")?;
    let raw = B64.decode(enc).ok()?;
    if raw.len() < 15 || B64.encode(&raw) != enc {
        return None;
    }
    let (data, hash) = raw.split_at(raw.len() - 6);
    if &Sha256::digest(data)[..6] != hash || data[0] > 96 || data[2] > 48 {
        return None;
    }
    let start = 3 + data[0] as usize;
    let name = std::str::from_utf8(data.get(3..start)?).ok()?;
    if name.chars().count() > 24 || name.chars().any(|c| c.is_control()) {
        return None;
    }
    let mut rest = data.get(start..)?;
    let mut values = REST;
    let mut frames = Vec::new();
    for _ in 0..data[2] {
        let mut pair = [0; 2];
        rest.read_exact(&mut pair).ok()?;
        let header = u16::from_le_bytes(pair);
        let mask = if header & 0x8000 != 0 {
            u32::MAX
        } else {
            let mut array = [0; 4];
            rest.read_exact(&mut array).ok()?;
            u32::from_le_bytes(array)
        };
        for i in 0..36 {
            if if i < 32 {
                mask & (1 << i) != 0
            } else {
                header & 0x4000 != 0
            } {
                let (v, tail) = rest.split_first()?;
                rest = tail;
                values[i] = CHANNELS[i].1 + *v as i32;
            }
        }
        let curve = (header >> 10) & 15;
        let mut frame = json!({"at":header&1023,"curve":curve,"v":values.as_slice()});
        if curve == 5 {
            rest.read_exact(&mut pair).ok()?;
            frame["ease"] = json!(pair)
        }
        frames.push(frame);
    }
    let track = json!({"name":name,"duration":data[1]&127,"loop":data[1]&128!=0,"frames":frames});
    (rest.is_empty() && pose::valid(&track)).then_some(track)
}
