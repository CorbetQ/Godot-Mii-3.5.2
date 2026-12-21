//! Only a committed style, swatch or adjustment mutates the Mii. Navigating
//! catalogues or rendering a thumbnail always uses a detached preview.
use super::{
    data::*,
    editor::{apply, preset},
    ui::*,
    *,
};
pub(super) const CATS: [&str; 9] = [
    "Visage", "Cheveux", "Sourcils", "Yeux", "Nez", "Bouche", "Détails", "Corps", "Profil",
];
type Group = &'static [(&'static str, &'static str)];
pub(super) const PARTS: [Group; 9] = [
    &[
        ("island_face", "Forme"),
        ("skin", "Teint"),
        ("ears", "Oreilles"),
        ("blush3d", "Joues"),
        ("wrinkle_up", "Front"),
        ("wrinkle_low", "Plis"),
        ("face", "Classique"),
        ("lines", "Rides"),
        ("makeup", "Maquillage"),
    ],
    &[
        ("island_hair", "Coupes"),
        ("legacy_hair", "Rétro"),
        ("island_front", "Frange"),
        ("island_back", "Nuque"),
        ("hair_part", "Attaches"),
        ("hair_pin", "Position"),
        ("hair_color", "Couleur"),
        ("hair_tone", "Nuances"),
        ("tips", "Pointes"),
        ("flip", "Miroir"),
        ("hair", "Classique"),
    ],
    &[
        ("island_brow", "Forme"),
        ("brow_color", "Couleur"),
        ("brow", "Classique"),
        ("brow_size", "Taille"),
        ("brow_tall", "Épaisseur"),
        ("brow_rot", "Angle"),
        ("brow_gap", "Écart"),
        ("brow_y", "Hauteur"),
    ],
    &[
        ("island_eye", "Forme"),
        ("iris", "Iris"),
        ("lash", "Cils"),
        ("lid", "Plis"),
        ("sparkle", "Reflets"),
        ("eyeshadow", "Fard"),
        ("hide_eyeshadow", "Transparence"),
        ("eye", "Classique"),
        ("eye_size", "Taille"),
        ("eye_tall", "Ouverture"),
        ("eye_gap", "Écart"),
        ("eye_rot", "Angle"),
        ("eye_y", "Hauteur"),
    ],
    &[
        ("island_nose", "Forme"),
        ("nose", "Classique"),
        ("nose_size", "Taille"),
        ("nose_y", "Hauteur"),
        ("snout", "Museau"),
    ],
    &[
        ("island_mouth", "Lèvres"),
        ("lip", "Couleur"),
        ("island_stache", "Moustache"),
        ("beard_color", "Pilosité"),
        ("mouth", "Classique"),
        ("stache", "Moustache rétro"),
        ("hide_lipstick", "Transparence"),
        ("mouth_size", "Taille"),
        ("mouth_tall", "Épaisseur"),
        ("mouth_y", "Hauteur"),
        ("stache_size", "Taille de moustache"),
        ("stache_y", "Hauteur de moustache"),
    ],
    &[
        ("glasses3d", "Lunettes"),
        ("frame", "Monture"),
        ("glass_tint", "Verres"),
        ("island_beard", "Barbe"),
        ("beard_color", "Couleur"),
        ("stubble3d", "Duvet"),
        ("mole", "Grain de beauté"),
        ("glasses", "Lunettes rétro"),
        ("beard", "Barbe rétro"),
        ("glass_size", "Taille des lunettes"),
        ("glass_y", "Hauteur des lunettes"),
        ("mole_size", "Taille du grain"),
        ("mole_x", "Position du grain"),
        ("mole_y", "Hauteur du grain"),
    ],
    &[
        ("height", "Silhouette"),
        ("weight", "Corpulence"),
        ("color", "Couleur favorite"),
        ("pose", "Pose"),
        ("mood", "Humeur"),
    ],
    &[("identity", "Identité"), ("personality", "Caractère")],
];
pub(super) const WARD: [&str; 8] = [
    "Tenues",
    "Hauts",
    "Bas",
    "Chaussures",
    "Tête",
    "Accessoires",
    "Motifs",
    "Mes tenues",
];
pub(super) const WARD_PARTS: [Group; 8] = [
    &[
        ("look", "Ensembles"),
        ("outfit.island_suit", "Costumes"),
        ("outfit.island_print", "Imprimés"),
    ],
    &[
        ("outfit.island_top", "Collection"),
        ("shirt", "Classiques"),
        ("outfit.top", "Couleur"),
        ("outfit.trim", "Finitions"),
        ("outfit.layer", "Veste"),
        ("outfit.outer", "Tissu"),
        ("outfit.collar", "Col"),
        ("outfit.sleeve", "Manches"),
        ("outfit.weave", "Maille"),
    ],
    &[
        ("outfit.island_bottom", "Collection"),
        ("outfit.cut", "Classiques"),
        ("outfit.pants", "Couleur"),
        ("outfit.lift", "Longueur"),
    ],
    &[
        ("outfit.island_shoes", "Collection"),
        ("outfit.shoe", "Classiques"),
        ("outfit.feet", "Couleur"),
        ("outfit.lace", "Lacets"),
        ("outfit.sole", "Semelles"),
    ],
    &[
        ("outfit.hat", "Chapeaux"),
        ("outfit.hat_dye", "Couleur"),
        ("outfit.hat_edge_dye", "Bordure"),
        ("outfit.hat_size", "Taille"),
        ("outfit.hat_lift", "Hauteur"),
        ("outfit.hat_depth", "Profondeur"),
    ],
    &[
        ("outfit.neck", "Cou"),
        ("outfit.neck_dye", "Couleur du cou"),
        ("outfit.bag", "Dos"),
        ("outfit.bag_dye", "Couleur du sac"),
        ("outfit.edge_dye", "Finitions"),
        ("outfit.anchor", "Ancrage 3D"),
        ("outfit.size3d", "Échelle 3D"),
        ("outfit.rise3d", "Hauteur 3D"),
        ("outfit.depth3d", "Profondeur 3D"),
        ("outfit.turn3d", "Angle 3D"),
    ],
    &[
        ("pattern", "Modèles"),
        ("art", "Dessiner"),
        ("outfit.ink1", "Encre 1"),
        ("outfit.ink2", "Encre 2"),
        ("outfit.ink3", "Encre 3"),
        ("outfit.ink4", "Encre 4"),
    ],
    &[("looks", "Favoris du dressing")],
];
pub(super) fn first(k: &str) -> i64 {
    i64::from(matches!(
        k,
        "island_face"
            | "island_hair"
            | "legacy_hair"
            | "island_front"
            | "island_back"
            | "island_eye"
            | "island_brow"
            | "island_mouth"
            | "island_nose"
            | "outfit.island_top"
            | "outfit.island_bottom"
            | "outfit.island_shoes"
    ))
}
fn names(k: &str) -> &'static [&'static str] {
    match k {
        "ears" => &["Sans", "Classiques", "Rondes", "Pointues", "Carrées"],
        "hair_tone" => &["Unie", "Pointes", "Frange", "Moitié", "Racines", "Nuque"],
        "hair_pin" => &[
            "Libre", "Haut", "Haut G", "Haut D", "Haut duo", "Centre", "Gauche", "Droite", "Duo",
            "Nuque", "Bas G", "Bas D", "Bas duo",
        ],
        "glass_tint" => &["Clairs", "Fumés", "Soleil", "Opaques"],
        "personality" => &PERSONALITIES,
        "pose" => &POSES,
        "mood" => &MOODS,
        "shirt" => &TOPS,
        "outfit.cut" => &BOTTOMS,
        "outfit.shoe" => &SHOES,
        "outfit.hat" => &HATS,
        "outfit.neck" => &NECK,
        "outfit.bag" => &BAGS,
        "outfit.island_top" => &ISLAND_TOPS,
        "outfit.island_bottom" => &ISLAND_BOTTOMS,
        "outfit.island_shoes" => &ISLAND_SHOES,
        "outfit.island_suit" => &ISLAND_SUITS,
        "outfit.layer" => &["Sans", "Ouverte", "Fermée"],
        "outfit.anchor" => &["Tête", "Poitrine", "Dos"],
        _ => &[],
    }
}
fn value<'a>(d: &'a Value, k: &str) -> &'a Value {
    if let Some(part) = k.strip_prefix("outfit.") {
        &d["outfit"][part]
    } else {
        &d[k]
    }
}
fn swatch(c: &str, label: &str, act: &str, arg: &str, selected: bool) -> Value {
    json!({"type":"swatch","color":format!("#{c}"),"label":label,"action":act,"arg":arg,"selected":selected})
}
fn palette(items: &mut Vec<Value>, d: &Value, k: &str) {
    let dye = k.starts_with("outfit.");
    let palette: &[&str] = match k {
        "skin" => &SKIN,
        "color" => &FAVORITE,
        _ => &COMMON,
    };
    let custom = text(if dye { value(d, k) } else { &d["custom"][k] }).trim_start_matches('#');
    let index = num(&d[k]) as usize;
    let active = if !custom.is_empty() {
        custom
    } else if dye {
        ""
    } else {
        palette.get(index).copied().unwrap_or("")
    };
    let action = if dye {
        format!("dye.{k}")
    } else {
        format!("set.{k}")
    };
    if k == "eyeshadow" {
        items.push(toggle(
            "Fard transparent",
            d["hide_eyeshadow"] == 1,
            "set.hide_eyeshadow",
        ));
    }
    if k == "lip" {
        items.push(toggle(
            "Lèvres naturelles",
            d["hide_lipstick"] == 1 || num(&d["island_mouth"]) > 55,
            "set.hide_lipstick",
        ));
    }
    items.push(input(
        "Couleur personnalisée · RRGGBB",
        active,
        &format!("dye.{k}"),
    ));
    let default = match k {
        "outfit.top" => "Suivre la couleur favorite",
        "eyeshadow" => "Couleur d’origine",
        _ => "Couleur par défaut",
    };
    items.push(if k == "eyeshadow" {
        button(default, "set.eyeshadow", "100")
    } else {
        button(default, &format!("dye.{k}"), "")
    });
    items.push(grid(
        6,
        palette
            .iter()
            .enumerate()
            .map(|(i, &c)| {
                let color = if i == 8 && matches!(k, "hair_color" | "beard_color" | "brow_color") {
                    "1e1a18"
                } else {
                    c
                };
                let id = if dye {
                    color.to_string()
                } else {
                    i.to_string()
                };
                swatch(
                    color,
                    &format!("Couleur {}", i + 1),
                    &action,
                    &id,
                    if dye {
                        active == color
                    } else {
                        custom.is_empty() && index == i
                    },
                )
            })
            .collect(),
    ));
}
fn slider_field(k: &str) -> bool {
    k.ends_with("_size")
        || k.ends_with("_rot")
        || k.ends_with("_gap")
        || k.ends_with("_tall")
        || k.ends_with("_y")
        || matches!(
            k,
            "snout"
                | "mole_x"
                | "weight"
                | "outfit.hat_lift"
                | "outfit.hat_depth"
                | "outfit.size3d"
                | "outfit.rise3d"
                | "outfit.depth3d"
                | "outfit.turn3d"
        )
}
pub(super) fn sliders(k: &str) -> Group {
    match k {
        "island_brow" | "brow" => &PARTS[2][3..],
        "island_eye" | "eye" => &PARTS[3][8..],
        "island_nose" | "nose" => &PARTS[4][2..4],
        "island_mouth" | "mouth" => &PARTS[5][7..10],
        "island_stache" | "stache" => &PARTS[5][10..],
        "glasses3d" | "glasses" => &PARTS[6][9..11],
        "mole" => &PARTS[6][11..],
        "height" => &PARTS[7][..2],
        "outfit.hat" => &WARD_PARTS[4][3..],
        "outfit.anchor" => &WARD_PARTS[5][6..],
        _ => &[],
    }
}
fn adjustments(items: &mut Vec<Value>, d: &Value, k: &str, label: &str) -> bool {
    let group = sliders(k);
    if !group.is_empty() {
        for &(name, title) in group {
            items.push(slider(
                title,
                num(value(d, name)),
                0,
                limit(name).unwrap(),
                &format!("set.{name}"),
            ));
        }
        items.push(button("Réinitialiser les ajustements", "adjust.reset", ""));
        return true;
    }
    if slider_field(k) {
        items.push(slider(
            label,
            num(value(d, k)),
            0,
            limit(k).unwrap(),
            &format!("set.{k}"),
        ));
        return true;
    }
    false
}
fn choices_for(d: &Value, k: &str) -> (i64, i64, Vec<i64>) {
    let (a, b) = match k {
        "look" => (0, LOOKS.len() as i64 - 1),
        "pattern" => (0, PATTERNS.len() as i64 - 1),
        "outfit.hat" => (0, 16),
        "ears" => (0, 4),
        "island_mouth" => (1, 55),
        _ => (first(k), limit(k).unwrap_or(0)),
    };
    let current = if k == "outfit.hat" && num(value(d, k)) == 0 && num(&d["accessory"]) > 0 {
        11 + num(&d["accessory"])
    } else if k == "island_mouth" && num(&d[k]) > 55 {
        [1, 2, 5, 6, 8, 12, 28, 30]
            .get((num(&d[k]) - 56) as usize)
            .copied()
            .unwrap_or(1)
    } else if k == "pattern" {
        PATTERNS
            .iter()
            .position(|p| d["outfit"]["art"] == p.1)
            .unwrap_or_default() as i64
    } else {
        num(value(d, k))
    };
    let ids = (a..=b)
        .filter(|&n| {
            if k != "hair_pin" || n == 0 {
                return true;
            }
            let part = num(&d["hair_part"]);
            part > 0
                && HAIR_PINS
                    .get((part - 1) as usize)
                    .is_some_and(|mask| mask & (1 << n) != 0)
        })
        .collect::<Vec<_>>();
    (a, current, ids)
}
pub(super) fn selected_page(d: &Value, k: &str) -> usize {
    let (_, current, ids) = choices_for(d, k);
    ids.iter().position(|&id| id == current).unwrap_or_default() / 6
}
fn choices(s: &Value, items: &mut Vec<Value>, d: &Value, k: &str, view: &str) {
    let (a, current, ids) = choices_for(d, k);
    let pages = ids.len().div_ceil(6).max(1);
    let at = idx(&s["edit_page"]).unwrap_or(0).min(pages - 1);
    if pages > 1 {
        items.push(pager("edit.page", at, pages));
    }
    let mut cells = Vec::new();
    for &n in ids.iter().skip(6 * at).take(6) {
        let i = n as usize;
        let mut v = d.clone();
        let mut action = format!("set.{k}");
        let mut selected = current == n;
        let label = match k {
            "look" => {
                action = "look".into();
                preset(&mut v, i);
                selected = false;
                LOOKS[i].0.into()
            }
            "pattern" => {
                action = "pattern".into();
                selected = v["outfit"]["art"] == PATTERNS[i].1;
                apply(&mut v, "shirt", num(&d["shirt"]));
                v["outfit"]["art"] = json!(PATTERNS[i].1);
                PATTERNS[i].0.into()
            }
            _ => {
                apply(&mut v, k, n);
                let name = if k == "outfit.island_suit" {
                    i.checked_sub(1).and_then(|j| names(k).get(j))
                } else {
                    names(k).get((n - a) as usize)
                };
                if let Some(name) = name {
                    (*name).to_string()
                } else if n == 0
                    && matches!(
                        k,
                        "glasses3d"
                            | "glasses"
                            | "stubble3d"
                            | "island_beard"
                            | "island_stache"
                            | "beard"
                            | "stache"
                            | "hair_part"
                            | "lash"
                            | "lid"
                            | "sparkle"
                            | "wrinkle_up"
                            | "wrinkle_low"
                            | "blush3d"
                            | "outfit.island_suit"
                            | "outfit.island_print"
                    )
                {
                    "Sans".into()
                } else if k == "island_hair" && n == 116 {
                    "Rasé".into()
                } else {
                    format!("Nº {}", if a == 1 { n } else { n + 1 })
                }
            }
        };
        let b = chosen(button(&label, &action, i), selected);
        cells.push(if k == "personality" {
            b
        } else {
            let mut tile = portrait(b, &v, view);
            // Thumbnail cameras zoom in on the changed trait. The live stage
            // keeps the user's angle independently of these inspection views.
            let (yaw, zoom) = match k {
                "hair_pin" | "hair_part" | "island_back" => (160, 1.08),
                "outfit.bag" => (155, 1.33),
                "outfit.neck" => (0, 1.35),
                "ears" => (38, 1.15),
                "island_brow" | "brow" | "eye" | "island_eye" | "lash" | "lid" | "sparkle"
                | "glass_tint" | "glasses" | "glasses3d" => (0, 1.6),
                "nose" | "island_nose" | "stache" | "island_stache" => (12, 1.7),
                "mouth" | "island_mouth" | "beard" | "island_beard" | "stubble3d" => (0, 1.32),
                "shirt" | "outfit.island_top" | "outfit.island_print" | "pattern" => (0, 1.36),
                _ => (0, 1.0),
            };
            tile["yaw"] = json!(yaw);
            tile["zoom"] = json!(zoom);
            tile
        });
    }
    items.push(grid(if k == "personality" { 2 } else { 3 }, cells));
    if pages > 3 {
        items.push(slider(
            "Aller à la page",
            at as i64 + 1,
            1,
            pages as i64,
            "edit.jump",
        ));
    }
}
fn paint(items: &mut Vec<Value>, s: &Value, d: &Value) {
    let color = |i: usize| {
        if i == 0 {
            "e2e8ef"
        } else {
            text(&d["outfit"][format!("ink{i}")])
        }
    };
    items.push(note(
        "Choisis une encre puis touche les cases à peindre. La première case sert de gomme.",
    ));
    items.push(grid(
        5,
        (0..5)
            .map(|i| {
                swatch(
                    color(i),
                    if i == 0 { "Gomme" } else { "Encre" },
                    "ink",
                    &i.to_string(),
                    s["ink"] == i,
                )
            })
            .collect(),
    ));
    let art = text(&d["outfit"]["art"]).as_bytes();
    items.push(grid(
        12,
        (0..144)
            .map(|i| {
                let ink = art
                    .get(i)
                    .filter(|&&b| matches!(b, b'0'..=b'4'))
                    .map_or(0, |&b| (b - b'0') as usize);
                swatch(
                    color(ink),
                    &format!("Ligne {}, colonne {}", i / 12 + 1, i % 12 + 1),
                    "pixel",
                    &i.to_string(),
                    false,
                )
            })
            .collect(),
    ));
    items.push(toggle(
        "Miroir horizontal",
        s["pattern.mirror"] == true,
        "pattern.mirror",
    ));
    items.push(toggle(
        "Remplir une zone",
        s["pattern.fill"] == true,
        "pattern.fill",
    ));
    items.push(button("Effacer le motif", "pattern.clear", ""));
}
pub(super) fn page(s: &Value) -> Value {
    let wardrobe = s["route"] == "dressing";
    let cat = idx(&s["tab"]).unwrap_or(0).min(CATS.len() - 1);
    let ward = idx(&s["ward"]).unwrap_or(0).min(WARD.len() - 1);
    let groups = if wardrobe {
        WARD_PARTS[ward]
    } else {
        PARTS[cat]
    };
    let &(k, label) = groups
        .iter()
        .find(|f| s["feature"] == f.0)
        .unwrap_or(&groups[0]);
    let view = if wardrobe && ward == 4 || !wardrobe && cat < 7 {
        "head"
    } else {
        "body"
    };
    let d = &s["avatar"];
    let mut preview = d.clone();
    if !wardrobe && matches!(cat, 3 | 5) {
        preview["mood"] = json!(0);
    }
    let mut items = vec![row(vec![
        button("Annuler", "undo", ""),
        button("Rétablir", "redo", ""),
        primary(button("Enregistrer", "save", "")),
    ])];
    let (sections, action, selected): (&[&str], _, _) = if wardrobe {
        (&WARD, "ward", ward)
    } else {
        (&CATS, "category", cat)
    };
    items.push(tabs(
        sections
            .iter()
            .enumerate()
            .map(|(i, &txt)| chosen(button(txt, action, i), i == selected))
            .collect(),
    ));
    if wardrobe && ward == 5 {
        items.push(icon(
            "Importer un accessoire GLB",
            "native.piece",
            "",
            "file",
        ));
        items.push(button(
            "Nettoyer les accessoires inutilisés",
            "pieces.scan",
            "",
        ));
        if !text(&d["outfit"]["model"]).is_empty() {
            items.push(button("Retirer mon accessoire 3D", "piece", ""));
        }
    }
    if groups.len() > 1 {
        items.push(tabs(
            groups
                .iter()
                .filter(|&&(name, _)| {
                    let redundant = slider_field(name) && name != "snout";
                    !redundant && !matches!(name, "hide_lipstick" | "hide_eyeshadow")
                })
                .map(|&(name, txt)| chosen(button(txt, "feature", name), name == k))
                .collect(),
        ));
    }
    if matches!(k, "pattern" | "art") {
        items.push(icon(
            "Créer un motif depuis une image",
            "pattern.import",
            "",
            "gallery",
        ));
        items.push(note("Le centre de l’image devient un motif de 12 × 12 cases, avec quatre encres et de la transparence. Appliquer un motif utilise la tenue classique."));
    }
    if k == "identity" {
        for (f, l) in [
            ("name", "Prénom"),
            ("nick", "Surnom"),
            ("birthday", "Anniversaire · JJ/MM"),
        ] {
            items.push(input(l, text(&d[f]), &format!("set.{f}")));
        }
    } else if k == "looks" {
        items.push(primary(button("Garder cette tenue", "looks.save", "")));
        if let Some(saved) = s["db"]["looks"].as_array() {
            for (i, look) in saved.iter().enumerate() {
                let mut v = d.clone();
                for n in ["outfit", "shirt", "accessory"] {
                    v[n] = look[n].clone();
                }
                items.push(row(vec![
                    portrait(
                        button(&format!("Tenue {}", i + 1), "looks.use", i),
                        &prepare(&v),
                        "body",
                    ),
                    button("Retirer", "looks.remove", i),
                ]));
            }
        }
    } else if k == "art" {
        paint(&mut items, s, d);
    } else if TINTS.contains(&k) || (k.starts_with("outfit.") && value(d, k).is_string()) {
        palette(&mut items, d, k);
    } else {
        match k {
            "hide_lipstick" | "hide_eyeshadow" | "flip" | "mole" => {
                let name = match k {
                    "hide_lipstick" => "Masquer le rouge à lèvres",
                    "hide_eyeshadow" => "Masquer le fard",
                    "flip" => "Inverser la coupe",
                    _ => "Grain de beauté",
                };
                items.push(toggle(
                    name,
                    d[k] == 1 || k == "hide_lipstick" && num(&d["island_mouth"]) > 55,
                    &format!("set.{k}"),
                ));
            }
            "height" => {}
            "hair_pin" if d["hair_part"] == 0 => {
                items.push(button("Choisir une attache", "feature", "hair_part"))
            }
            _ if slider_field(k) => {}
            _ => choices(s, &mut items, &preview, k, view),
        }
        if k == "island_mouth" {
            items.push(toggle(
                "Masquer le rouge à lèvres",
                d["hide_lipstick"] == 1 || num(&d[k]) > 55,
                "set.hide_lipstick",
            ));
        }
        if k == "island_eye" {
            items.push(toggle(
                "Masquer le fard",
                d["hide_eyeshadow"] == 1,
                "set.hide_eyeshadow",
            ));
        }
        adjustments(&mut items, d, k, label);
        if k == "pattern" {
            items.push(button("Retirer le motif", "pattern.clear", ""));
        }
        if cat == 1 && !wardrobe {
            if num(&d["saved_cut"]) > 0 {
                items.push(button("Reprendre ma coupe entière", "cut.resume", ""));
            }
            if num(&d["island_front"]) > 0
                && (num(&d["island_hair"]) > 0 || num(&d["legacy_hair"]) > 0)
            {
                items.push(button("Reprendre ma composition", "cut.compose", ""));
            }
        }
    }
    if wardrobe || cat == 1 {
        items.push(row([("Face", 0), ("Profil", 90), ("Dos", 180)]
            .into_iter()
            .map(|(l, v)| chosen(button(l, "angle", v), s["yaw"] == v))
            .collect()));
    }
    items.push(row(vec![
        button("↶", "turn", "-45"),
        button("−", "zoom", "-"),
        button("+", "zoom", "+"),
        button("↷", "turn", "45"),
    ]));
    if wardrobe {
        items.push(button("Tenue aléatoire", "look.random", ""));
        items.push(row(vec![
            go("Atelier", "editor", "editor"),
            button("Réinitialiser la tenue", "reset.look", ""),
        ]));
    } else {
        items.push(row(vec![
            button("Aléatoire", "random", ""),
            chosen(
                button("Verrouiller", "lock", ""),
                s["locks"][cat.to_string()] == true,
            ),
        ]));
        items.push(row(vec![
            go("Dressing", "dressing", "closet"),
            button("Réinitialiser la rubrique", "reset", ""),
        ]));
        items.push(button("Réinitialiser tout le Mii", "reset.all", ""));
    }
    let layer = if wardrobe {
        7
    } else {
        [1, 2, 1, 3, 4, 5, 6, 8, 9][cat]
    };
    json!({"title":if wardrobe{"Dressing"}else{"Atelier"},"subtitle":d["name"],"editor_layer":layer,
       "id":format!("{}.{k}",text(&s["route"])),"items":items,
       "scene":{"avatar":preview,"view":view,"height":218,"yaw":s["yaw"],"zoom":s["zoom"]}})
}
