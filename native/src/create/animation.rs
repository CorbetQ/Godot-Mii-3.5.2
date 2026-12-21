use super::*;

const GROUPS: [&[usize]; 7] = [
    &[0, 1, 15, 16, 32, 33],
    &[2, 3, 17, 18, 34, 35],
    &[4, 13, 14, 19, 20, 21, 31],
    &[10, 11, 5, 6, 27, 28, 29, 30],
    &[8, 9, 24, 25, 26],
    &[12, 7, 22, 23],
    &[],
];
const CURVES: [&str; 6] = [
    "Douce",
    "Linéaire",
    "Accélération",
    "Freinage",
    "Palier",
    "Sur mesure",
];

fn draft(s: &Value) -> Value {
    let old = &s["db"]["pose_work"];
    if pose::valid(old) {
        old.clone()
    } else {
        pose::preset(1)
    }
}
fn at(s: &Value) -> i32 {
    num(&s["animation"]["at"], 0).clamp(0, 1000)
}
fn left(track: &Value, at: i32) -> usize {
    track["frames"]
        .as_array()
        .unwrap()
        .partition_point(|v| num(&v["at"], 0) <= at)
        .saturating_sub(1)
}
fn library(s: &Value, items: &mut Vec<Value>, track: &Value) {
    items.push(json!({"type":"input","label":"Nom de la séquence","value":track["name"],"action":"create.anim.name"}));
    items.push(cta(
        "Sonoriser dans Cinéma",
        "create.anim.cinema",
        "",
        "gallery",
    ));
    items.push(row([
        btn("Exporter MP4", "create.anim.export", "mp4"),
        btn("Exporter GIF", "create.anim.export", "gif"),
    ]));
    items.push(section("Enregistrer une copie"));
    let overwrite = num(&s["animation"]["replace"], -1);
    for id in 0..6 {
        let clip = &s["db"]["sequences"][id];
        let name = if pose::valid(clip) {
            label(&clip["name"])
        } else {
            ""
        };
        let save = btn(&format!("Emplacement {}", id + 1), "create.anim.save", id);
        if overwrite == id as i32 {
            items.push(text(format!(
                "Remplacer « {name} » par la séquence actuelle ?"
            )));
            items.push(row([
                btn("Annuler", "create.anim.cancel", ""),
                cta("Remplacer", "create.anim.replace", id, "file"),
            ]));
        } else if !name.is_empty() {
            items.push(row([
                save,
                btn(&format!("Ouvrir {name}"), "create.anim.load", id),
            ]));
        } else {
            items.push(save);
        }
    }
    items.push(go(
        "Échanger une animation",
        "share.animations",
        "qr",
        "Partager un emplacement par QR",
    ));
    if let Some(clips) = s["db"]["received_clips"].as_array() {
        if !clips.is_empty() {
            items.push(section("Séquences reçues"));
        }
        for (i, c) in clips.iter().take(24).enumerate() {
            if pose::valid(c) {
                items.push(btn(label(&c["name"]), "create.anim.received", i));
            }
        }
    }
}
pub(super) fn screen(s: &Value) -> Value {
    let track = draft(s);
    let at = at(s);
    let i = left(&track, at);
    let frame = &track["frames"][i];
    let exact = num(&frame["at"], 0) == at;
    let group = idx(&s["animation"]["group"]).min(GROUPS.len() - 1);
    let playing = s["playing"] == true;
    let v = pose::sample(&track, at);
    let mut scene = json!({"avatar":person(s),"view":if (3..=5).contains(&group){"head"}else{"body"},"height":234});
    if playing {
        scene["track"] = track.clone()
    } else {
        scene["avatar"]["channels"] = json!(v.as_slice());
    }
    let mut items = vec![
        row([
            cta(
                if playing { "Arrêter" } else { "Lire" },
                "create.anim.play",
                "",
                if playing { "center" } else { "body" },
            ),
            btn("Mes séquences", "create.anim.group", 6),
        ]),
        tabs(
            "create.anim.group",
            &[
                "Bras", "Jambes", "Corps", "Yeux", "Bouche", "Sourcils", "Fichiers",
            ],
            group,
        ),
    ];
    items.push(btn("Atelier des gestes", "create.photo.edit", ""));
    if group == 6 {
        library(s, &mut items, &track);
    } else {
        let keys = track["frames"].as_array().unwrap();
        let duration = num(&track["duration"], 3);
        let steps: Vec<_> = keys
            .iter()
            .enumerate()
            .map(|(index, f)| {
                let time = num(&f["at"], 0);
                let mut b = btn(
                    &format!(
                        "{} · {:.2} s",
                        index + 1,
                        time as f32 * duration as f32 / 1000.
                    ),
                    "create.anim.at",
                    time,
                );
                b["selected"] = json!(time == at);
                b
            })
            .collect();
        items.push(json!({"type":"tabs","items":steps}));
        items.push(slider(
            &format!(
                "Position   ·   {:.2} s / {duration} s",
                at as f32 * duration as f32 / 1000.
            ),
            "create.anim.at",
            at,
            0,
            1000,
        ));
        let mut tools = vec![
            btn("Miroir", "create.anim.mirror", ""),
            btn("Repos", "create.anim.rest", ""),
        ];
        if !exact {
            tools.push(btn("+ Clé", "create.anim.key", ""));
        } else if at > 0 {
            tools.push(btn("Retirer", "create.anim.delete", ""));
        }
        items.push(row(tools));
        if !exact {
            items.push(text("Modifier un réglage crée une clé à cette position."));
        }
        for &channel in GROUPS[group] {
            let (name, lo, hi) = pose::CHANNELS[channel];
            let label = if lo == -1 && v[channel] == -1 {
                format!("{name} · d’origine")
            } else {
                name.to_string()
            };
            items.push(slider(
                &label,
                &format!("create.anim.v{channel}"),
                v[channel],
                lo,
                hi,
            ));
        }
        items.push(section("Transition depuis cette clé"));
        items.push(tabs("create.anim.curve", &CURVES, idx(&frame["curve"])));
        if idx(&frame["curve"]) == 5 {
            items.push(slider(
                "Départ",
                "create.anim.ease0",
                num(&frame["ease"][0], 15),
                0,
                100,
            ));
            items.push(slider(
                "Arrivée",
                "create.anim.ease1",
                num(&frame["ease"][1], 85),
                0,
                100,
            ));
        }
        items.push(section("Lecture"));
        items.push(pick(s));
        items.push(slider("Durée (s)", "create.anim.duration", duration, 1, 12));
        items.push(toggle(
            "En boucle",
            "create.anim.loop",
            track["loop"] == true,
        ));
        items.push(section("Partir d’une pose"));
        items.push(tabs(
            "create.anim.preset",
            &[
                "Repos",
                "Coucou",
                "Victoire",
                "Danse",
                "Révérence",
                "Surprise",
            ],
            usize::MAX,
        ));
        if s["animation"]["undo"].is_object() {
            items.push(btn(
                "Annuler la dernière modification",
                "create.anim.undo",
                "",
            ));
        }
        items.push(btn("Enregistrer cette image en PNG", "native.photo", ""));
    }
    json!({"title":"Animations","subtitle":track["name"],"scene":scene,"items":items})
}

pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    let mut track = draft(s);
    let old = track.clone();
    let at = at(s);
    let mut v = pose::sample(&track, at);
    let value = arg.parse::<i32>().unwrap_or(0);
    if key == "cinema" {
        return cinema::from_animation(s, track);
    }
    if key == "export" && matches!(arg, "gif" | "mp4") {
        let shot = json!({"avatar":person(s),"track":track,"quality":idx(&s["db"]["settings"]["quality"]).min(2)});
        s["playing"] = json!(false);
        s["effect"] =
            json!({"action":"native.film","arg":json!({"shots":[shot],"format":arg}).to_string()});
        return;
    }
    if key == "play" {
        s["playing"] = json!(s["playing"] != true);
        return;
    }
    s["playing"] = json!(false);
    if key != "replace" {
        s["animation"]["replace"] = Value::Null;
    }
    match key {
        "group" => {
            s["animation"]["group"] = json!(value.clamp(0, 6));
            return;
        }
        "at" => {
            s["animation"]["at"] = json!(value.clamp(0, 1000));
            return;
        }
        "duration" => track["duration"] = json!(value.clamp(1, 12)),
        "loop" => track["loop"] = json!(arg == "true"),
        "name" if !arg.trim().is_empty() => {
            track["name"] = json!(arg.trim().chars().take(24).collect::<String>())
        }
        "delete" if at > 0 => {
            let i = left(&track, at);
            if num(&track["frames"][i]["at"], 0) != at {
                return;
            }
            track["frames"].as_array_mut().unwrap().remove(i);
            s["animation"]["at"] = track["frames"][i - 1]["at"].clone();
        }
        "save" | "replace" if (0..6).contains(&value) => {
            let slot = value as usize;
            if pose::valid(&s["db"]["sequences"][slot]) {
                if key == "save" {
                    s["animation"]["replace"] = json!(slot);
                    return;
                }
                if num(&s["animation"]["replace"], -1) != value {
                    return;
                }
            }
            s["animation"]["replace"] = Value::Null;
            if !s["db"]["sequences"].is_array() {
                s["db"]["sequences"] = json!([]);
            }
            let slots = s["db"]["sequences"].as_array_mut().unwrap();
            while slots.len() < 6 {
                slots.push(json!({}));
            }
            slots[slot] = track.clone();
            notify(s, "Séquence enregistrée");
        }
        "preset" | "load" | "received" | "undo" => {
            let id = value.max(0) as usize;
            let source = match key {
                "preset" => pose::preset(id),
                "received" => s["db"]["received_clips"][id].clone(),
                "undo" => s["animation"]["undo"].clone(),
                _ => s["db"]["sequences"][id].clone(),
            };
            if !pose::valid(&source) {
                return notify(s, "Séquence illisible.");
            }
            track = source;
            s["animation"]["group"] = json!(0);
            s["animation"]["at"] = json!(0);
        }
        _ => {
            match key {
                "mirror" => v = pose::mirror(v),
                "rest" => v = pose::REST,
                "key" | "curve" | "ease0" | "ease1" => {}
                _ => {
                    let Some(k) = key
                        .strip_prefix('v')
                        .and_then(arg_index)
                        .filter(|k| *k < 36)
                    else {
                        return;
                    };
                    let (_, lo, hi) = pose::CHANNELS[k];
                    v[k] = value.clamp(lo, hi);
                }
            }
            if !pose::insert(&mut track, at, &v) {
                return notify(s, "Limite de 48 clés atteinte.");
            }
            let i = left(&track, at);
            let keyframe = &mut track["frames"][i];
            if key == "curve" {
                keyframe["curve"] = json!(value.clamp(0, 5));
                if value == 5 {
                    keyframe["ease"] = json!([15, 85]);
                } else {
                    keyframe.as_object_mut().unwrap().remove("ease");
                }
            } else if key.starts_with("ease") && idx(&keyframe["curve"]) == 5 {
                keyframe["ease"][usize::from(key == "ease1")] = json!(value.clamp(0, 100));
            }
        }
    }
    if !pose::valid(&track) {
        return;
    }
    s["animation"]["undo"] = old;
    s["db"]["pose_work"] = track;
    saved(s);
}
