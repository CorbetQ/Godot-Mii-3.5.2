use super::{catalogue::*, data::*, *};
use std::time::{SystemTime, UNIX_EPOCH};

pub(super) fn screen(s: &Value) -> Value {
    super::catalogue::page(s)
}
fn snapshot(s: &mut Value, d: Value) {
    if d == s["avatar"] {
        return;
    }
    let old = std::mem::replace(&mut s["avatar"], d);
    let list = s["undo"].as_array_mut().expect("initial undo stack");
    if list.len() >= 60 {
        list.remove(0);
    }
    list.push(old);
    s["redo"] = json!([]);
    draft(s);
}
fn rewind(s: &mut Value, reverse: bool) {
    let (from, to) = if reverse {
        ("redo", "undo")
    } else {
        ("undo", "redo")
    };
    if let Some(d) = s[from].as_array_mut().and_then(Vec::pop) {
        let old = std::mem::replace(&mut s["avatar"], d);
        s[to].as_array_mut().unwrap().push(old);
        draft(s);
        jump(s);
    } else {
        toast(
            s,
            if reverse {
                "Rien à rétablir"
            } else {
                "Rien à annuler"
            },
        )
    }
}
pub(super) fn jump(s: &mut Value) {
    let k = text(&s["feature"]);
    s["edit_page"] = json!(selected_page(&s["avatar"], k));
}
// Switching modes is part of the same edit. Keep the two camera positions,
// active tabs and catalogue pages independent, without touching the draft.
pub(super) fn switch(s: &mut Value, target: &str) {
    let old = text(&s["route"]).to_string();
    for key in ["feature", "edit_page", "yaw", "zoom"] {
        s["editor_views"][&old][key] = s[key].clone();
    }
    s["route"] = json!(target);
    s["fabric_pending"] = json!(false);
    if s["editor_views"][target].is_object() {
        for key in ["feature", "edit_page", "yaw", "zoom"] {
            s[key] = s["editor_views"][target][key].clone();
        }
    } else {
        s["feature"] = json!(if target == "dressing" {
            "look"
        } else {
            "island_face"
        });
        s["yaw"] = json!(0);
        s["zoom"] = json!(1.);
        jump(s);
    }
}
fn head(d: &mut Value, n: i64) {
    d["accessory"] = json!((n - 11).max(0));
    d["outfit"]["hat"] = json!(if n <= 11 { n } else { 0 });
    for (k, v) in [("hat_size", 20), ("hat_lift", 25), ("hat_depth", 20)] {
        d["outfit"][k] = json!(v);
    }
}
fn hair(d: &mut Value, key: &str, v: i64) {
    if matches!(key, "legacy_hair" | "island_hair") {
        if v == 0 {
            return;
        }
        d["island_hair"] = json!(0);
        d["legacy_hair"] = json!(0);
        d[key] = json!(v);
        d["saved_cut"] = json!(0);
        return;
    }
    if v == 0 {
        if matches!(key, "hair_pin" | "hair_part") {
            d["hair_part"] = json!(0);
            d["hair_pin"] = json!(0);
        }
        return;
    }
    let old_pin = num(&d["hair_pin"]).clamp(0, 12);
    let part = if key == "hair_part" {
        v
    } else {
        num(&d["hair_part"])
    };
    let allowed = HAIR_PINS
        .get(part.saturating_sub(1) as usize)
        .copied()
        .unwrap_or_default();
    if key == "hair_pin" && (part == 0 || allowed & (1 << v) == 0) {
        return;
    }
    if num(&d["island_hair"]) > 0 {
        d["saved_cut"] = d["island_hair"].clone();
    } else if num(&d["legacy_hair"]) > 0 {
        d["saved_cut"] = json!(116 + num(&d["legacy_hair"]));
    }
    d["island_hair"] = json!(0);
    d["legacy_hair"] = json!(0);
    for k in ["island_front", "island_back"] {
        if num(&d[k]) == 0 {
            d[k] = json!(1)
        }
    }
    d[key] = json!(v);
    if key == "hair_part" && allowed & (1 << old_pin) == 0 {
        let closest = (1..=12_i64)
            .filter(|p| allowed & (1 << p) != 0)
            .min_by_key(|&p| {
                (
                    if old_pin == 0 || (p - 1) % 4 == (old_pin - 1) % 4 {
                        0
                    } else {
                        1
                    },
                    (p - old_pin).abs(),
                )
            });
        d["hair_pin"] = json!(closest.unwrap_or(0));
    }
}
const ISLAND_PARTS: [&str; 5] = [
    "island_top",
    "island_bottom",
    "island_shoes",
    "island_suit",
    "island_print",
];
fn classics(d: &mut Value) {
    for k in ISLAND_PARTS {
        d["outfit"][k] = json!(0);
    }
}
fn garment(d: &mut Value, k: &str, v: i64) {
    if k == "hat" {
        head(d, v);
        return;
    }
    if ISLAND_PARTS.contains(&k) {
        let o = &mut d["outfit"];
        if v == 0 && ISLAND_PARTS[..3].contains(&k) {
            classics(d);
            return;
        }
        if num(&o["island_top"]) == 0 {
            for &part in &ISLAND_PARTS[..3] {
                o[part] = json!(1);
            }
        }
        if k != "island_suit" {
            o["island_suit"] = json!(0)
        }
        if k == "island_bottom" && num(&o["island_top"]) >= 15 {
            o["island_top"] = json!(1);
        }
        if k == "island_print" && v > 0 {
            for &part in &ISLAND_PARTS[..3] {
                o[part] = json!(1);
            }
        }
    } else if matches!(
        k,
        "cut" | "shoe" | "sleeve" | "collar" | "layer" | "weave" | "lift"
    ) {
        classics(d);
    }
    d["outfit"][k] = json!(v);
}
pub(super) fn apply(d: &mut Value, k: &str, v: i64) {
    let Some(max) = limit(k) else { return };
    if v < 0 || v > if k == "outfit.hat" { 16 } else { max } {
        return;
    }
    if let Some(k) = k.strip_prefix("outfit.") {
        garment(d, k, v);
        return;
    }
    match k {
        "island_hair" | "legacy_hair" | "island_front" | "island_back" | "hair_part"
        | "hair_pin" => return hair(d, k, v),
        "accessory" => return head(d, if v == 0 { 0 } else { v + 11 }),
        "hair" => {
            for key in [
                "island_hair",
                "legacy_hair",
                "island_front",
                "island_back",
                "saved_cut",
            ] {
                d[key] = json!(0)
            }
        }
        "eyeshadow" => d["hide_eyeshadow"] = json!(0),
        "tips" if d["hair_tone"] == 0 => d["hair_tone"] = json!(1),
        "hide_lipstick" if num(&d["island_mouth"]) > 55 => {
            let n = (num(&d["island_mouth"]) - 56) as usize;
            if let Some(shape) = [1, 2, 5, 6, 8, 12, 28, 30].get(n) {
                d["island_mouth"] = json!(shape);
            }
        }
        "island_mouth" if num(&d["island_mouth"]) > 55 => d["hide_lipstick"] = json!(1),
        "island_stache" => d["stache"] = json!(0),
        "island_beard" | "stubble3d" => d["beard"] = json!(0),
        "glasses3d" => d["glasses"] = json!(0),
        "glass_tint" if d["glasses3d"] == 0 && num(&d["glasses"]) > 0 => {
            d["glasses3d"] = d["glasses"].clone();
            d["glasses"] = json!(0);
        }
        "glasses" => d["glasses3d"] = json!(0),
        "face" | "brow" | "eye" | "nose" | "mouth" | "beard" | "stache" => {
            d[format!("island_{k}")] = json!(0)
        }
        "shirt" => classics(d),
        _ => {}
    }
    d[k] = json!(v);
    if let Some(m) = d["custom"].as_object_mut() {
        m.remove(k);
    }
}
pub(super) fn preset(d: &mut Value, i: usize) {
    let Some(&(_, trio, colors, extras)) = LOOKS.get(i) else {
        return;
    };
    classics(d);
    d["shirt"] = json!(trio[0]);
    d["outfit"]["cut"] = json!(trio[1]);
    d["outfit"]["shoe"] = json!(trio[2]);
    for (k, hex) in ["top", "trim", "pants", "feet"].into_iter().zip(colors) {
        d["outfit"][k] = json!(hex);
    }
    if let Some((a, c)) = extras {
        head(d, a[0].into());
        let o = &mut d["outfit"];
        o["neck"] = json!(a[1]);
        o["bag"] = json!(a[2]);
        o["hat_dye"] = json!(c[0]);
        o["bag_dye"] = json!(c[1]);
        for k in ["neck_dye", "edge_dye", "hat_edge_dye"] {
            o[k] = json!("");
        }
    }
}
fn dye(d: &mut Value, k: &str, arg: &str) -> bool {
    let value = arg.trim().trim_start_matches('#').to_ascii_lowercase();
    if TINTS.contains(&k) {
        if value.is_empty() {
            if let Some(m) = d["custom"].as_object_mut() {
                m.remove(k);
            }
            return true;
        }
        if !hex(&value) {
            return false;
        }
        d["custom"][k] = json!(value);
        if k == "eyeshadow" {
            d["hide_eyeshadow"] = json!(0);
        }
        if k == "tips" && d["hair_tone"] == 0 {
            d["hair_tone"] = json!(1);
        }
    } else if let Some(k) = k.strip_prefix("outfit.") {
        let defaults = outfit();
        if !defaults[k].is_string() || matches!(k, "model" | "art") {
            return false;
        }
        if value.is_empty() {
            d["outfit"][k] = defaults[k].clone();
        } else if hex(&value) {
            d["outfit"][k] = json!(value);
        } else {
            return false;
        }
    } else {
        return false;
    }
    true
}
fn roll(d: &mut Value, locks: &Value) {
    let mut x = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos() as u64;
    let mut rand = |m: u64| {
        x = x.wrapping_mul(6364136223846793005).wrapping_add(1);
        ((x >> 32) % m) as i64
    };
    for (i, key, col) in [
        (0, "island_face", "skin"),
        (1, "island_hair", "hair_color"),
        (2, "island_brow", "brow_color"),
        (3, "island_eye", "iris"),
        (4, "island_nose", ""),
        (5, "island_mouth", "lip"),
        (6, "", "beard_color"),
        (7, "height", "color"),
        (8, "personality", ""),
    ] {
        if locks[i.to_string()] == true {
            continue;
        }
        if i == 1 && num(&d["island_front"]) > 0 && d["island_hair"] == 0 && d["legacy_hair"] == 0 {
            apply(d, "island_front", 1 + rand(83));
            apply(d, "island_back", 1 + rand(58));
        } else if let Some(max) = limit(key) {
            let v = match key {
                "height" => 32 + rand(64),
                "personality" => rand(6),
                "island_mouth" => 1 + rand(55),
                _ => 1 + rand(max as u64),
            };
            apply(d, key, v);
        }
        if i == 7 {
            apply(d, "weight", 32 + rand(64));
            apply(d, "pose", rand(4));
        }
        if !col.is_empty() {
            let size = match col {
                "skin" => 10,
                "color" => 12,
                "iris" => 14,
                "lip" => 3,
                _ => 8,
            };
            apply(d, col, rand(size));
        }
    }
}
fn save_look(s: &mut Value, d: &Value) {
    let mut look = json!({"outfit":d["outfit"],"shirt":d["shirt"],"accessory":d["accessory"]});
    if text(&look["outfit"]["top"]).is_empty() {
        let own = text(&d["custom"]["color"]).trim_start_matches('#');
        let fallback = FAVORITE.get(num(&d["color"]) as usize).unwrap_or(&"0a48b4");
        look["outfit"]["top"] = json!(if hex(own) { own } else { *fallback });
    }
    let Some(list) = s["db"]["looks"].as_array_mut() else {
        return;
    };
    if list.contains(&look) {
        return toast(s, "Cette tenue figure déjà dans Mes tenues.");
    }
    if list.len() >= 12 {
        return toast(s, "Retire une tenue avant d’en ajouter une autre.");
    }
    list.push(look);
    dirty(s);
    toast(s, "Tenue enregistrée");
}
// A tab remembers where the user was browsing, even if no thumbnail was chosen.
// Repeating the current category recentres its catalogue on the selected item.
fn change_tab(s: &mut Value, key: &str, i: usize) -> bool {
    let old = idx(&s[key]).unwrap_or_default();
    if old == i {
        jump(s);
        return true;
    }
    for field in ["feature", "edit_page", "yaw", "zoom"] {
        s["tab_views"][key][old.to_string()][field] = s[field].clone();
    }
    s[key] = json!(i);
    if !s["tab_views"][key][i.to_string()].is_object() {
        return false;
    }
    for field in ["feature", "edit_page", "yaw", "zoom"] {
        s[field] = s["tab_views"][key][i.to_string()][field].clone();
    }
    true
}
pub(super) fn update(s: &mut Value, action: &str, arg: &str) {
    let mut d = s["avatar"].clone();
    let number = arg.parse::<i64>().ok();
    let i = arg.parse::<usize>().unwrap_or(usize::MAX);
    match action {
        "undo" | "redo" => return rewind(s, action == "redo"),
        "category" if i < CATS.len() => {
            if change_tab(s, "tab", i) {
                return;
            }
            let default = match i {
                1 if d["island_hair"] == 0 && num(&d["legacy_hair"]) > 0 => "legacy_hair",
                1 if d["island_hair"] == 0 && num(&d["island_front"]) > 0 => "island_front",
                _ => PARTS[i][0].0,
            };
            s["feature"] = json!(default);
            s["yaw"] = json!(0);
            s["zoom"] = json!(1.);
            jump(s);
            return;
        }
        "ward" if i < WARD.len() => {
            if change_tab(s, "ward", i) {
                return;
            }
            s["feature"] = json!(WARD_PARTS[i][0].0);
            s["yaw"] = json!(if i == 5 { 160 } else { 0 });
            jump(s);
            return;
        }
        "feature"
            if PARTS
                .iter()
                .chain(WARD_PARTS.iter())
                .flat_map(|group| group.iter())
                .any(|x| x.0 == arg) =>
        {
            s["feature"] = json!(arg);
            s["yaw"] = json!(if matches!(
                arg,
                "island_back" | "hair_part" | "hair_pin" | "outfit.bag"
            ) {
                165
            } else {
                0
            });
            jump(s);
            return;
        }
        "edit.jump" if (1..=50).contains(&i) => {
            s["edit_page"] = json!(i - 1);
            return;
        }
        "edit.page" if i <= 50 => {
            s["edit_page"] = json!(i);
            return;
        }
        "angle" if matches!(arg, "0" | "90" | "180") => {
            s["yaw"] = json!(number);
            return;
        }
        "turn" => {
            s["yaw"] =
                json!((num(&s["yaw"]) + number.unwrap_or(0).clamp(-180, 180)).rem_euclid(360));
            return;
        }
        "zoom" => {
            s["zoom"] = json!((s["zoom"].as_f64().unwrap_or(1.)
                + if arg == "+" { 0.15 } else { -0.15 })
            .clamp(0.7, 1.8));
            return;
        }
        "lock" => {
            let key = num(&s["tab"]).to_string();
            s["locks"][&key] = json!(s["locks"][&key] != true);
            return;
        }
        "random" => roll(&mut d, &s["locks"]),
        "cut.resume" => {
            let n = num(&d["saved_cut"]);
            if n == 0 {
                return;
            }
            let (k, v) = if n > 116 {
                ("legacy_hair", n - 116)
            } else {
                ("island_hair", n)
            };
            apply(&mut d, k, v);
            s["feature"] = json!(k);
            snapshot(s, d);
            return jump(s);
        }
        "cut.compose" => {
            let n = num(&d["island_front"]).max(1);
            apply(&mut d, "island_front", n);
            s["feature"] = json!("island_front");
            snapshot(s, d);
            return jump(s);
        }
        "adjust.reset" => {
            let defaults = fresh(0);
            for &(k, _) in sliders(text(&s["feature"])) {
                if let Some(key) = k.strip_prefix("outfit.") {
                    d["outfit"][key] = defaults["outfit"][key].clone();
                } else {
                    d[k] = defaults[k].clone();
                }
            }
        }
        "reset.all" => {
            s["confirm"] = json!("reset.all");
            return;
        }
        "reset.confirm" if s["confirm"] == "reset.all" => {
            s["confirm"] = Value::Null;
            d = starter(4);
            d["name"] = json!("Mon Mii");
            s["tab_views"] = json!({});
            s["editor_views"] = json!({});
            s["tab"] = json!(0);
            s["ward"] = json!(0);
            s["feature"] = json!("island_face");
            s["yaw"] = json!(0);
            s["zoom"] = json!(1.0);
            snapshot(s, d);
            return jump(s);
        }
        "reset" => {
            let defaults = fresh(0);
            if let Some(group) = PARTS.get(num(&s["tab"]) as usize) {
                for &(k, _) in *group {
                    if defaults.get(k).is_some() {
                        d[k] = defaults[k].clone();
                    }
                    if let Some(m) = d["custom"].as_object_mut() {
                        m.remove(k);
                    }
                }
                if s["tab"] == 1 {
                    d["saved_cut"] = json!(0);
                }
            }
        }
        "reset.look" => {
            d["outfit"] = outfit();
            d["shirt"] = json!(0);
            d["accessory"] = json!(0);
        }
        "looks.save" => return save_look(s, &d),
        "looks.remove" if s["db"]["looks"].as_array().is_some_and(|a| i < a.len()) => {
            s["db"]["looks"].as_array_mut().unwrap().remove(i);
            dirty(s);
            return;
        }
        "looks.use" if s["db"]["looks"].as_array().is_some_and(|a| i < a.len()) => {
            let look = &s["db"]["looks"][i];
            if !valid_outfit(&look["outfit"]) {
                return;
            }
            for k in ["shirt", "accessory", "outfit"] {
                if let Some(v) = look.get(k) {
                    d[k] = v.clone()
                }
            }
            merge_defaults(&mut d["outfit"], outfit());
        }
        "look.random" => {
            let mut r = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_nanos() as u64;
            let mut draw = |n: usize| {
                r = r.wrapping_mul(6364136223846793005).wrapping_add(1);
                (r >> 32) as usize % n
            };
            if num(&d["outfit"]["island_top"]) > 0 {
                classics(&mut d);
                for name in ["island_bottom", "island_shoes", "island_top"] {
                    garment(
                        &mut d,
                        name,
                        1 + draw(limit(&format!("outfit.{name}")).unwrap() as usize) as i64,
                    );
                }
            } else {
                for name in ["shirt", "outfit.cut", "outfit.shoe"] {
                    apply(&mut d, name, draw(limit(name).unwrap() as usize + 1) as i64);
                }
            }
            for key in ["top", "trim", "pants", "feet"] {
                d["outfit"][key] = json!(COMMON[draw(COMMON.len())]);
            }
        }
        "look" => preset(&mut d, i),
        "pattern.import" if s["route"] == "dressing" && s["ward"] == 6 => {
            s["fabric_pending"] = json!(true);
            s["effect"] = json!({"action":"native.share.pick","arg":"extra_fabric"});
            return;
        }
        "fabric" if s["route"] == "dressing" && s["fabric_pending"].take() == true => {
            if s["ward"] != 6 {
                return;
            }
            if !fabric::convert(arg, &mut d["outfit"]) {
                return toast(s, "Choisis une image avec un motif visible.");
            }
            classics(&mut d);
            s["feature"] = json!("art");
            s["ink"] = json!(1);
            toast(s, "Motif créé. Tu peux modifier les encres ou annuler.");
        }
        "pattern" if i < PATTERNS.len() => {
            classics(&mut d);
            d["outfit"]["art"] = json!(PATTERNS[i].1);
        }
        "ink" if i <= 4 => {
            s["ink"] = json!(i);
            return;
        }
        "pattern.fill" | "pattern.mirror" => {
            s[action] = json!(arg == "true");
            return;
        }
        "pixel" if i < 144 => {
            let mut raw = text(&d["outfit"]["art"]).as_bytes().to_vec();
            if raw.len() != 144 || !raw.iter().all(|n| (b'0'..=b'4').contains(n)) {
                raw = vec![b'0'; 144];
            }
            let ink = b'0' + num(&s["ink"]).clamp(0, 4) as u8;
            let mirror = |p: usize| p / 12 * 12 + 11 - p % 12;
            let source = raw.clone();
            for point in [i, mirror(i)]
                .into_iter()
                .take(if s["pattern.mirror"] == true { 2 } else { 1 })
            {
                let mut seen = [false; 144];
                let mut stack = vec![point];
                while let Some(p) = stack.pop() {
                    if seen[p] || source[p] != source[point] {
                        continue;
                    }
                    seen[p] = true;
                    raw[p] = ink;
                    if s["pattern.fill"] != true {
                        break;
                    }
                    if p % 12 != 0 {
                        stack.push(p - 1);
                    }
                    if p % 12 != 11 {
                        stack.push(p + 1);
                    }
                    if p >= 12 {
                        stack.push(p - 12);
                    }
                    if p < 132 {
                        stack.push(p + 12);
                    }
                }
            }
            classics(&mut d);
            d["outfit"]["art"] = json!(String::from_utf8(raw).unwrap());
        }
        "piece"
            if arg.is_empty()
                || (arg.len() == 64 && arg.bytes().all(|b| b.is_ascii_hexdigit())) =>
        {
            d["outfit"]["model"] = json!(arg);
            s["feature"] = json!("outfit.anchor");
        }
        "pattern.clear" => d["outfit"]["art"] = json!(""),
        "set.name" | "set.nick" | "set.birthday" => {
            let key = &action[4..];
            let value: String = arg
                .trim()
                .chars()
                .take(if key == "birthday" { 5 } else { 24 })
                .collect();
            if key == "name" && value.is_empty() {
                return toast(s, "Choisis un prénom.");
            }
            d[key] = json!(value);
        }
        _ if action.starts_with("set.") => {
            let Some(v) = number.or(match arg {
                "true" => Some(1),
                "false" => Some(0),
                _ => None,
            }) else {
                return;
            };
            apply(&mut d, &action[4..], v)
        }
        _ if action.starts_with("dye.") => {
            if !dye(&mut d, &action[4..], arg) {
                return toast(s, "Utilise une couleur à six chiffres, comme 3CAADD.");
            }
        }
        _ => return,
    }
    snapshot(s, d);
    if matches!(action, "random" | "reset" | "look.random" | "reset.look") {
        jump(s);
    }
}
