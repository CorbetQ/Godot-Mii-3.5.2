//! Saved keyframes use the original 0…1000 clock. Pose playback never writes
//! to the library entry and never depends on display frame rate.
use serde_json::{json, Value};

pub const REST: [i32; 36] = [
    12, 12, 0, 0, 0, 0, 0, 0, -1, 100, -1, -1, -1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 100, 0, 0, 100,
    0, 0, 0, 0, 0, 0, 0, 0,
];
pub const CHANNELS: [(&str, i32, i32); 36] = [
    ("Lever à gauche", 0, 160),
    ("Lever à droite", 0, 160),
    ("Écart gauche", -42, 60),
    ("Écart droit", -42, 60),
    ("Penché", -38, 38),
    ("Fermer à gauche", 0, 100),
    ("Fermer à droite", 0, 100),
    ("Hauteur des sourcils", -22, 22),
    ("Bouche", -1, 51),
    ("Ouverture", 25, 190),
    ("Œil gauche", -1, 79),
    ("Œil droit", -1, 79),
    ("Sourcils", -1, 27),
    ("Incliner", -32, 32),
    ("Tourner", -65, 65),
    ("Avancer à gauche", -65, 90),
    ("Avancer à droite", -65, 90),
    ("Avancer à gauche", -60, 90),
    ("Avancer à droite", -60, 90),
    ("Penché", -25, 25),
    ("Incliner", -32, 32),
    ("Tourner", -45, 45),
    ("Angle des sourcils", -40, 40),
    ("Asymétrie", -18, 18),
    ("Largeur", 40, 165),
    ("Hauteur", -20, 20),
    ("Angle", -32, 32),
    ("Taille", 55, 145),
    ("Angle", -35, 35),
    ("Hauteur", -16, 16),
    ("Écart", -20, 20),
    ("Saut", 0, 60),
    ("Coude gauche", -125, 125),
    ("Coude droit", -125, 125),
    ("Genou gauche", -125, 125),
    ("Genou droit", -125, 125),
];

fn int(v: &Value) -> Option<i32> {
    let n = v.as_f64()?;
    (n == n.trunc() && n.abs() < i32::MAX as f64).then_some(n as i32)
}

pub fn valid(track: &Value) -> bool {
    let Some(keys) = track["frames"].as_array() else {
        return false;
    };
    if keys.is_empty()
        || keys.len() > 48
        || !track["name"].is_string()
        || !track["loop"].is_boolean()
        || !matches!(int(&track["duration"]), Some(1..=12))
        || int(&keys[0]["at"]) != Some(0)
    {
        return false;
    }
    let mut last = -1;
    for key in keys {
        let Some(at) = int(&key["at"]) else {
            return false;
        };
        if at <= last || at > 1000 || !matches!(int(&key["curve"]), Some(0..=5)) {
            return false;
        }
        last = at;
        if int(&key["curve"]) == Some(5) {
            let Some(h) = key["ease"].as_array() else {
                return false;
            };
            if h.len() != 2 || h.iter().any(|v| !matches!(int(v), Some(0..=100))) {
                return false;
            }
        }
        let Some(vals) = key["v"].as_array() else {
            return false;
        };
        if !matches!(vals.len(), 32 | 36)
            || vals
                .iter()
                .zip(CHANNELS)
                .any(|(v, (_, lo, hi))| !int(v).is_some_and(|x| (lo..=hi).contains(&x)))
        {
            return false;
        }
    }
    true
}

pub fn track(name: &str, duration: i32, frames: &[(i32, [i32; 36])]) -> Value {
    let frames = frames
        .iter()
        .map(|(at, v)| json!({"at":at,"v":v.as_slice(),"curve":0}))
        .collect::<Vec<_>>();
    json!({"name":name,"duration":duration,"loop":true,"frames":frames})
}

pub fn preset(id: usize) -> Value {
    let mut a = REST;
    let mut b = REST;
    let mut c = REST;
    match id {
        1 => {
            a[1] = 136;
            a[4] = 9;
            a[33] = 13;
            a[11] = 60;
            b[1] = 115;
            b[4] = 3;
            b[33] = -42;
            track(
                "Coucou",
                2,
                &[
                    (0, REST),
                    (190, a),
                    (365, b),
                    (520, a),
                    (690, b),
                    (810, a),
                    (1000, REST),
                ],
            )
        }
        2 => {
            a[0] = 127;
            a[1] = 130;
            a[31] = 32;
            a[8] = 22;
            a[3] = 16;
            a[2] = 16;
            b[34] = 41;
            b[35] = -41;
            b[17] = 12;
            b[18] = 12;
            b[20] = 12;
            track(
                "Victoire",
                2,
                &[
                    (0, REST),
                    (135, b),
                    (380, a),
                    (665, b),
                    (850, REST),
                    (1000, REST),
                ],
            )
        }
        3 => {
            a[0] = 104;
            a[1] = 38;
            a[4] = -16;
            a[19] = -8;
            a[17] = 45;
            a[21] = -15;
            b = mirror(a);
            track(
                "Danse",
                3,
                &[(0, a), (250, b), (500, a), (750, b), (1000, a)],
            )
        }
        4 => {
            a[20] = 22;
            a[13] = 23;
            a[5] = 100;
            a[6] = 100;
            a[15] = 20;
            a[16] = 20;
            track(
                "Révérence",
                2,
                &[(0, REST), (350, a), (580, a), (950, REST)],
            )
        }
        5 => {
            a[14] = -30;
            a[4] = 6;
            a[26] = -7;
            b = mirror(a);
            c[4] = -12;
            c[8] = 2;
            c[9] = 145;
            track(
                "Surprise",
                4,
                &[
                    (0, REST),
                    (230, a),
                    (530, b),
                    (740, c),
                    (860, c),
                    (1000, REST),
                ],
            )
        }
        _ => track("Ma séquence", 3, &[(0, REST)]),
    }
}

pub fn mirror(mut v: [i32; 36]) -> [i32; 36] {
    for i in [0, 2, 5, 10, 15, 17, 32, 34] {
        v.swap(i, i + 1);
    }
    for i in [4, 14, 19, 21, 23, 26] {
        v[i] = -v[i];
    }
    v
}

pub fn sample(track: &Value, at: i32) -> [i32; 36] {
    let Some(keys) = track["frames"].as_array() else {
        return REST;
    };
    let i = keys
        .partition_point(|k| int(&k["at"]).unwrap_or(0) <= at)
        .saturating_sub(1);
    let Some(a) = keys.get(i) else { return REST };
    let b = keys.get(i + 1).unwrap_or(a);
    let start = int(&a["at"]).unwrap_or(0);
    let end = int(&b["at"]).unwrap_or(0);
    let u = if end <= start {
        0.0
    } else {
        ((at as f32 - start as f32) / (end as f32 - start as f32)).clamp(0., 1.)
    };
    let t = match int(&a["curve"]) {
        Some(1) => u,
        Some(2) => u * u,
        Some(3) => 1. - (1. - u) * (1. - u),
        Some(4) => 0.,
        Some(5) => {
            let h0 = int(&a["ease"][0]).unwrap_or(15) as f32 * 0.01;
            let h1 = int(&a["ease"][1]).unwrap_or(85) as f32 * 0.01;
            (3. * u * (1. - u) * ((1. - u) * h0 + u * h1) + u.powi(3)).clamp(0., 1.)
        }
        _ => u * u * (3. - 2. * u),
    };
    let mut values = REST;
    for (i, v) in values.iter_mut().enumerate() {
        let (_, lo, hi) = CHANNELS[i];
        let left = int(&a["v"][i]).unwrap_or(*v).clamp(lo, hi);
        let right = int(&b["v"][i]).unwrap_or(*v).clamp(lo, hi);
        *v = if matches!(i, 8 | 10 | 11 | 12) {
            left
        } else {
            (left as f32 + (right - left) as f32 * t).round() as i32
        };
    }
    values
}

/// Editing between keys captures the interpolated pose before the adjustment.
pub fn insert(track: &mut Value, at: i32, values: &[i32; 36]) -> bool {
    if !valid(track) || !(0..=1000).contains(&at) {
        return false;
    }
    let keys = track["frames"].as_array_mut().unwrap();
    let i = keys.partition_point(|k| int(&k["at"]).unwrap() < at);
    if i >= keys.len() || int(&keys[i]["at"]) != Some(at) {
        if keys.len() >= 48 {
            return false;
        }
        let mut added = keys[i - 1].clone();
        added["at"] = json!(at);
        keys.insert(i, added);
    }
    keys[i]["v"] = json!(values.as_slice());
    true
}

pub fn apply(avatar: &mut Value, track: &Value, elapsed_seconds: f32) {
    let duration = (int(&track["duration"]).unwrap_or(1).clamp(1, 12)) as f32;
    let time = elapsed_seconds.max(0.) / duration;
    let fraction = if track["loop"] == true {
        time.fract()
    } else {
        time.min(1.)
    };
    let v = sample(track, (fraction * 1000.).round() as i32);
    avatar["channels"] = json!(v.as_slice());
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn poses_roundtrip() {
        for i in 0..=5 {
            let mut work = preset(i);
            assert!(valid(&work));
            for at in (0..1000).step_by(50) {
                let v = sample(&work, at);
                assert_eq!(v, mirror(mirror(v)));
                assert!(insert(&mut work, at, &v));
                assert_eq!(sample(&work, at), v);
                assert!(valid(&work));
            }
        }
    }
    #[test]
    fn old_keys_and_discrete_eyes() {
        let mut v = REST;
        v[0] = 100;
        v[10] = 6;
        let mut work = track("Essai", 4, &[(0, REST), (1000, v)]);
        work["frames"][0]["v"].as_array_mut().unwrap().truncate(32);
        assert!(valid(&work));
        assert_eq!(sample(&work, 500)[0], 56);
        assert_eq!(sample(&work, 500)[10], -1);
        assert_eq!(sample(&work, 1000)[10], 6);
        work["frames"][1]["at"] = json!(0);
        assert!(!valid(&work));
    }
}
