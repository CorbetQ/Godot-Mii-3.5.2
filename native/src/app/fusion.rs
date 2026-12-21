//! Mix complete feature families so attachments and their corresponding cuts,
//! makeup, dye channels and outfits always come from the same donor.
use super::{ui::*, *};
const FAMILIES: &[&[&str]] = &[
    &[
        "face",
        "skin",
        "lines",
        "makeup",
        "ears",
        "island_face",
        "wrinkle_up",
        "wrinkle_low",
        "blush3d",
    ],
    &[
        "hair",
        "hair_color",
        "flip",
        "saved_cut",
        "island_hair",
        "legacy_hair",
        "island_front",
        "island_back",
        "hair_pin",
        "hair_part",
        "fringe",
        "back_hair",
        "hair_tone",
        "tips",
    ],
    &[
        "island_brow",
        "brow",
        "brow_color",
        "brow_size",
        "brow_tall",
        "brow_rot",
        "brow_gap",
        "brow_y",
    ],
    &[
        "island_eye",
        "eye",
        "iris",
        "eye_size",
        "eye_gap",
        "eye_rot",
        "eye_tall",
        "eye_y",
        "lash",
        "lid",
        "sparkle",
        "hide_eyeshadow",
        "eyeshadow",
    ],
    &["island_nose", "nose", "nose_size", "nose_y", "snout"],
    &[
        "island_mouth",
        "mouth",
        "mouth_y",
        "mouth_size",
        "mouth_tall",
        "lip",
        "hide_lipstick",
    ],
    &[
        "beard",
        "beard_color",
        "stache",
        "stache_size",
        "stache_y",
        "island_beard",
        "island_stache",
        "stubble3d",
    ],
    &[
        "glasses",
        "glasses3d",
        "glass_tint",
        "frame",
        "glass_size",
        "glass_y",
    ],
    &["mole", "mole_size", "mole_x", "mole_y"],
    &["color", "outfit", "shirt", "accessory"],
];
fn ids(s: &Value) -> Vec<usize> {
    let mut list = people(s)
        .iter()
        .enumerate()
        .filter_map(|(i, d)| active(d).then_some(i))
        .collect::<Vec<_>>();
    if list.len() < 2 {
        list.extend(people(s).len()..people(s).len() + 8);
    }
    list
}
pub(super) fn start(s: &mut Value) {
    let list = ids(s);
    let first = index(s).unwrap_or(list[0]);
    let second = idx(&s["friend"])
        .filter(|i| s["route"] == "life" && *i != first && list.contains(i))
        .unwrap_or(if first == list[0] { list[1] } else { list[0] });
    s["fusion"] = json!({"parents":[first,second],"ratio":50,"seed":423});
}
fn parent(s: &Value, at: usize) -> Value {
    let n = idx(&s["fusion"]["parents"][at]).unwrap_or_default();
    people(s)
        .get(n)
        .filter(|p| active(p))
        .map(prepare)
        .unwrap_or_else(|| starter(n.saturating_sub(people(s).len()) % 8))
}
fn child(s: &Value) -> Value {
    let (a, b) = (parent(s, 0), parent(s, 1));
    let ratio = num(&s["fusion"]["ratio"]).clamp(0, 100);
    let mut seed = num(&s["fusion"]["seed"]) as u64;
    let mut d = fresh(0);
    d["name"] = json!("Fusion");
    for family in FAMILIES {
        seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1);
        let source = if (seed >> 32) % 100 < ratio as u64 {
            &b
        } else {
            &a
        };
        for &k in *family {
            if let Some(v) = source.get(k) {
                d[k] = v.clone();
            }
            if source["custom"][k].is_string() {
                d["custom"][k] = source["custom"][k].clone();
            }
        }
    }
    for k in ["height", "weight"] {
        d[k] = json!((num(&a[k]) * (100 - ratio) + num(&b[k]) * ratio + 50) / 100);
    }
    d
}
pub(super) fn update(s: &mut Value, act: &str, arg: &str) {
    match act {
        "fusion.swap" if matches!(arg, "0" | "1") => {
            let at = usize::from(arg == "1");
            let list = ids(s);
            let current = list
                .iter()
                .position(|&i| s["fusion"]["parents"][at] == i)
                .unwrap_or_default();
            let next = list[(current + 1) % list.len()];
            if s["fusion"]["parents"][1 - at] == next {
                s["fusion"]["parents"][1 - at] = json!(list[current]);
            }
            s["fusion"]["parents"][at] = json!(next);
        }
        "fusion.ratio" => {
            if let Ok(r) = arg.parse::<u8>() {
                s["fusion"]["ratio"] = json!(r.min(100));
            }
        }
        "fusion.reroll" => s["fusion"]["seed"] = json!(num(&s["fusion"]["seed"]).wrapping_add(1)),
        "fusion.edit" => begin(s, child(s), None, "editor"),
        _ => {}
    }
}
pub(super) fn screen(s: &Value) -> Value {
    let cells = (0..2)
        .map(|i| {
            let p = parent(s, i);
            portrait(
                button(&format!("{}  ›", text(&p["name"])), "fusion.swap", i),
                &p,
                "head",
            )
        })
        .collect();
    json!({"title":"Fusion","nav":"new","scene":{"avatar":child(s),"view":"body","height":224},
        "items":[note("Touche chaque portrait pour changer de Mii."),grid(2,cells),
        slider("Part du deuxième Mii (%)",num(&s["fusion"]["ratio"]),0,100,"fusion.ratio"),
        row(vec![button("Autre mélange","fusion.reroll",""),primary(button("Retoucher","fusion.edit",""))])]})
}
