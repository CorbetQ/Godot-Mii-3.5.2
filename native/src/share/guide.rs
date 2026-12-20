use super::{
    console::{slots, swatch, TARGETS},
    num,
    tables::*,
};
use crate::app::data::{BROW_ZERO, DEFAULTS, EYE_ZERO, KEYS};
use serde_json::{json, Value};

fn pos(index: usize, cols: usize) -> String {
    format!("Ligne {} · colonne {}", index / cols + 1, index % cols + 1)
}
fn delta(n: i32, less: &str, more: &str) -> String {
    if n == 0 {
        "Par défaut".into()
    } else {
        format!("{} × {}", if n < 0 { less } else { more }, n.abs())
    }
}
fn row(label: &str, value: impl AsRef<str>) -> Value {
    json!([label, value.as_ref()])
}
fn tint(d: &Value, key: &str, target: usize) -> Value {
    let v = num(&d[key]);
    let nx = target >= 3;
    let (list, cols): (&[i32], usize) = if nx {
        if key == "skin" {
            (&NX_SKIN, 5)
        } else {
            (&ALL_COLORS, 10)
        }
    } else {
        (
            slots(key),
            match target {
                1 => 2,
                2 => 1,
                _ if key.ends_with("_color") => 4,
                _ => 3,
            },
        )
    };
    let i = list.iter().position(|&n| n == v).unwrap_or(0);
    let at = if target == 2 {
        format!("Case {} depuis le haut", i + 1)
    } else {
        pos(i, cols)
    };
    let title = if key == "skin" {
        "Peau"
    } else if nx {
        "Toutes les couleurs"
    } else {
        "Couleur"
    };
    json!([title, at, swatch(key, v)])
}

// Grid IDs are not necessarily in numeric order. The guide and PDF consume
// the same row, page and column descriptors.
pub fn steps(d: &Value, target: usize, sex: u8) -> Value {
    let nx = target >= 3;
    let wii = target == 0;
    let v = |k: &str| num(&d[k]);
    let index = |k: &str, list: &[i32]| list.iter().position(|&n| n == v(k)).unwrap_or(0);
    let change = |k: &str| v(k) - DEFAULTS[KEYS.iter().position(|x| *x == k).unwrap()] as i32;
    let mut steps = Vec::new();
    for (i, title) in STEPS.iter().enumerate() {
        let mut rows = Vec::new();
        let grid = match i {
            1 if wii => Some((v("face") as usize, 2, 4)),
            1 => Some((
                index("face", &NX_FACE),
                if nx { 4 } else { 3 },
                if nx { 3 } else { 4 },
            )),
            2 if wii => Some((index("hair", &WII_HAIR), 3, 4)),
            2 => Some((
                index("hair", &NX_HAIR),
                if nx { 6 } else { 3 },
                if nx { 5 } else { 4 },
            )),
            3 => Some((index("brow", &BROWS), if nx { 6 } else { 3 }, 4)),
            4 => Some((
                index("eye", &EYES),
                if nx { 6 } else { 3 },
                if nx { 5 } else { 4 },
            )),
            5 => Some((
                index("nose", &NOSES),
                if nx { 6 } else { 3 },
                if nx { 3 } else { 4 },
            )),
            6 if nx => Some((index("mouth", &NX_MOUTH), 6, 6)),
            6 => Some((
                index("mouth", if wii { &WII_MOUTH } else { &VER3_MOUTH }),
                3,
                4,
            )),
            7 if v("beard") != 0 || v("stache") != 0 => Some((
                if v("stache") == 0 {
                    v("beard")
                } else {
                    v("stache")
                } as usize,
                if nx { 3 } else { 2 },
                if wii || nx { 2 } else { 3 },
            )),
            8 if v("glasses") == 0 => None,
            8 if nx => Some((index("glasses", &NX_GLASSES), 5, 4)),
            8 => Some((v("glasses") as usize, 3, 3)),
            9 if v("mole") != 0 => Some((1, 2, 1)),
            _ => None,
        };
        let mut guide = Value::Null;
        if let Some((id, c, r)) = grid {
            let page = id / (c * r) + 1;
            let at = id % (c * r);
            let name = if i == 7 {
                if v("stache") == 0 {
                    "Barbe"
                } else {
                    "Moustache"
                }
            } else {
                "Modèle"
            };
            rows.push(row(name, format!("Page {page} · {}", pos(at, c))));
            let count = match (i, nx, page) {
                (2, true, 5) => 12,
                (5, false, 2) => 6,
                _ => c * r,
            };
            guide = json!({"at":at,"cols":c,"rows":r,"count":count});
        }
        let sizes = |rows: &mut Vec<Value>, k: &str| {
            rows.push(row(
                "Taille",
                delta(change(&format!("{k}_size")), "Réduire", "Agrandir"),
            ));
            rows.push(row(
                "Position",
                delta(change(&format!("{k}_y")), "Monter", "Descendre"),
            ));
        };
        match i {
            0 => {
                rows.push(row("Prénom", d["name"].as_str().unwrap_or("Mii")));
                rows.push(row(
                    "Démarrage",
                    if sex == 1 {
                        "Féminin · à partir de zéro"
                    } else {
                        "Masculin · à partir de zéro"
                    },
                ));
                rows.push(json!([
                    "Couleur favorite",
                    COLORS[v("color") as usize],
                    swatch("color", v("color"))
                ]));
                rows.push(row(
                    "Taille",
                    format!("{} %", (v("height") * 100 + 63) / 127),
                ));
                rows.push(row(
                    "Corpulence",
                    format!("{} %", (v("weight") * 100 + 63) / 127),
                ));
            }
            1 => {
                rows.push(tint(d, "skin", target));
                if wii {
                    let p = TEXTURES
                        .iter()
                        .position(|x| *x == [v("lines"), v("makeup")])
                        .unwrap_or(0);
                    rows.push(row(
                        "Traits",
                        if p == 0 { "Aucun".into() } else { pos(p, 3) },
                    ));
                } else {
                    for (key, label) in [("lines", "Rides"), ("makeup", "Maquillage")] {
                        rows.push(row(
                            label,
                            if v(key) == 0 {
                                "Sans".into()
                            } else {
                                pos(v(key) as usize, if nx { 4 } else { 3 })
                            },
                        ));
                    }
                }
            }
            2 => {
                if v("hair") != 30 {
                    rows.push(tint(d, "hair_color", target))
                }
                if REVERSIBLE.contains(&v("hair")) {
                    rows.push(row(
                        "Miroir",
                        if v("flip") == 1 {
                            "Inverser une fois"
                        } else {
                            "Ne pas inverser"
                        },
                    ))
                }
            }
            3 if v("brow") == 23 => {}
            3 | 4 => {
                let (k, color, zero) = if i == 3 {
                    ("brow", "brow_color", BROW_ZERO[v("brow") as usize])
                } else {
                    ("eye", "iris", EYE_ZERO[v("eye") as usize])
                };
                rows.push(tint(d, color, target));
                sizes(&mut rows, k);
                rows.push(row(
                    "Écart",
                    delta(change(&format!("{k}_gap")), "Rapprocher", "Écarter"),
                ));
                rows.push(row(
                    "Coins externes",
                    delta(v(&format!("{k}_rot")) - zero as i32, "Abaisser", "Relever"),
                ));
                if !wii {
                    rows.push(row(
                        "Épaisseur",
                        delta(change(&format!("{k}_tall")), "Aplatir", "Étirer"),
                    ))
                }
            }
            5 => sizes(&mut rows, "nose"),
            6 => {
                if LIP_MODELS.contains(&v("mouth")) {
                    rows.push(tint(d, "lip", target))
                }
                sizes(&mut rows, "mouth");
                if !wii {
                    rows.push(row(
                        "Épaisseur",
                        delta(change("mouth_tall"), "Aplatir", "Étirer"),
                    ))
                }
            }
            7 => {
                if v("stache") == 0 {
                    rows.push(row("Moustache", "Sans"))
                }
                if v("beard") == 0 || v("stache") != 0 {
                    rows.push(row(
                        "Barbe",
                        if v("beard") == 0 {
                            "Sans".into()
                        } else {
                            pos(v("beard") as usize, if nx { 3 } else { 2 })
                        },
                    ))
                }
                if v("beard") != 0 || v("stache") != 0 {
                    rows.push(tint(d, "beard_color", target))
                }
                if v("stache") != 0 {
                    sizes(&mut rows, "stache")
                }
            }
            8 if v("glasses") == 0 => rows.push(row("Lunettes", "Sans")),
            8 => {
                rows.push(tint(d, "frame", target));
                sizes(&mut rows, "glass")
            }
            9 if v("mole") == 0 => rows.push(row("Grain de beauté", "Désactivé")),
            9 => {
                sizes(&mut rows, "mole");
                rows.push(row(
                    "Horizontal",
                    delta(change("mole_x"), "À gauche", "À droite"),
                ))
            }
            _ => {}
        }
        steps.push(json!({"title":title,"grid":guide,"rows":rows}))
    }
    let path = match target {
        0 => "Chaîne Mii  ›  Nouveau Mii",
        1 => "Menu Wii U  ›  Éditeur Mii  ›  Nouveau Mii",
        2 => "Menu HOME  ›  Éditeur Mii  ›  Nouveau Mii",
        _ => "Paramètres de la console  ›  Mii  ›  Créer ou modifier un Mii",
    };
    json!({"title":format!("{}  ·  {}",d["name"].as_str().unwrap_or("Mii"),TARGETS[target]),"path":path,"steps":steps})
}
