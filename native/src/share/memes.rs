//! Portable user-made levels, compatible with packs saved by Mii Plaza 2.
use super::*;
use app::data::{integer, valid_avatar};

const FORMAT: &str = "plaza-memes-1";
const CAP: usize = 30;
pub fn validate(levels: &Value) -> Option<Vec<Value>> {
    let rows = levels.as_array()?;
    if rows.len() > CAP {
        return None;
    }
    rows.iter().map(|m|{
        let answers=list(&m["answers"]);
        let scene=integer(&m["scene"])?;
        let clip=integer(&m["clip"])?;
        if answers.len()!=4 || !(0..40).contains(&scene) || !(0..24).contains(&clip) || !valid_avatar(&m["avatar"]){return None}
        let mut keys=std::collections::HashSet::new();
        for a in answers {
            let name=text(a).trim();
            if name.is_empty() || text(a).chars().count()>28 || name.chars().any(char::is_control) || !keys.insert(name.to_lowercase()){return None}
        }
        Some(json!({"answers":answers,"scene":scene,"clip":clip,"avatar":codec::card(&m["avatar"],true)}))
    }).collect()
}
pub fn library(s: &Value) -> Vec<Value> {
    validate(&s["db"]["levels"]).unwrap_or_default()
}
pub fn receive(s: &mut Value, arg: &str) {
    let incoming = (arg.len() <= 1_400_000)
        .then(|| B64.decode(arg).ok())
        .flatten()
        .and_then(|b| serde_json::from_slice::<Value>(&b).ok())
        .filter(|v| v["format"] == FORMAT)
        .and_then(|v| validate(&v["levels"]))
        .filter(|v| !v.is_empty() && v.len() + list(&s["db"]["levels"]).len() <= CAP);
    if let Some(levels) = incoming {
        s["pack"] = json!({"mode":"import","levels":levels});
    } else {
        toast(s, "Pack invalide ou trop grand. Maximum 30 scènes.")
    }
}
fn view(m: &Value) -> Value {
    crate::create::custom_meme(
        &m["avatar"],
        num(&m["scene"]) as usize,
        num(&m["clip"]) as usize,
    )
}
fn working(s: &Value) -> Value {
    let mut m = s["pack"]["draft"].clone();
    if m["avatar"].is_null() {
        m["avatar"] = s["avatar"].clone();
    }
    m
}
pub fn page(s: &Value) -> Value {
    let levels = library(s);
    let p = &s["pack"];
    let mut items = Vec::new();
    let mut scene = Value::Null;
    let i = num(&p["at"]) as usize;
    let mode = text(&p["mode"]);
    match mode {
        "edit" => {
            let m = working(s);
            scene = view(&m);
            if i >= levels.len() {
                items.push(picker(s));
            }
            items.push(row([
                btn(
                    &format!("Décor {} / 40 ›", num(&m["scene"]) + 1),
                    "share.memes.scene",
                    "",
                    "gallery",
                ),
                btn(
                    &format!("Pose {} / 24 ›", num(&m["clip"]) + 1),
                    "share.memes.clip",
                    "",
                    "body",
                ),
            ]));
            for (j, a) in list(&m["answers"]).iter().enumerate() {
                items.push(json!({"type":"input","label":(["Bonne réponse","Proposition 2","Proposition 3","Proposition 4"][j]),"value":a,"action":format!("share.memes.text{j}")}));
            }
            items.push(cta(
                "Enregistrer dans le pack",
                "share.memes.save",
                "",
                "library",
            ));
            if i < levels.len() {
                items.push(btn(
                    "Supprimer cette scène",
                    "share.memes.delete",
                    "",
                    "trash",
                ));
            }
        }
        "import" => {
            scene = view(&p["levels"][0]);
            items.push(line(format!(
                "{} scènes à ajouter. Aperçu de la première.",
                list(&p["levels"]).len()
            )));
            items.push(cta(
                "Ajouter à mon pack",
                "share.memes.merge",
                "",
                "receive",
            ));
            items.push(btn("Annuler", "back", "", ""));
        }
        "delete" => {
            items.push(line("Retirer cette scène du pack ?"));
            items.push(cta("Supprimer", "share.memes.remove", "", "trash"));
            items.push(btn("Annuler", "back", "", ""));
        }
        "play" if i < levels.len() => {
            let m = &levels[i];
            scene = view(m);
            let answered = p["answer"].is_number();
            items.push(section(&format!(
                "{} / {}  ·  {}",
                i + 1,
                levels.len(),
                if !answered {
                    "Quel est ce mème ?"
                } else if p["answer"] == 0 {
                    "Bravo !"
                } else {
                    "Raté !"
                }
            )));
            for n in list(&p["order"]) {
                let j = num(n) as usize;
                let b = if answered && j == 0 {
                    cta(text(&m["answers"][j]), "share.memes.answer", "0", "check")
                } else {
                    btn(
                        text(&m["answers"][j]),
                        "share.memes.answer",
                        &j.to_string(),
                        "",
                    )
                };
                items.push(b);
            }
            if answered {
                items.push(btn(
                    if i + 1 == levels.len() {
                        "Terminer"
                    } else {
                        "Suivant"
                    },
                    "share.memes.next",
                    "",
                    "",
                ));
            }
        }
        _ => {
            if !levels.is_empty() {
                items.push(cta("Jouer à mon pack", "share.memes.play", "", "arcade"));
            }
            if levels.len() < CAP {
                items.push(btn("Créer une scène", "share.memes.new", "", "editor"));
            }
            items.push(row([
                btn("Importer", "share.memes.import", "", "receive"),
                btn("Partager", "share.memes.export", "", "share"),
            ]));
            items.push(section(&format!("Mon pack  ·  {} / 30", levels.len())));
            items.push(line("Chaque scène propose quatre réponses. Les Mii des packs sont des copies sans anniversaire ni surnom."));
            for (j, m) in levels.iter().enumerate() {
                let mut b = btn(
                    text(&m["answers"][0]),
                    "share.memes.edit",
                    &j.to_string(),
                    "editor",
                );
                b["avatar"] = m["avatar"].clone();
                items.push(b);
            }
        }
    }
    json!({"title":"Mes mèmes","id":format!("memes.{mode}.{i}"),"scene":scene,"items":items})
}
fn play(s: &mut Value, i: usize) {
    let mut order = [0, 1, 2, 3];
    let mut n = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .subsec_nanos() as usize;
    for j in (1..4).rev() {
        order.swap(j, n % (j + 1));
        n /= j + 1;
    }
    s["pack"] = json!({"mode":"play","at":i,"order":order});
}
pub fn update(s: &mut Value, key: &str, arg: &str) {
    let mut levels = library(s);
    if levels.len() != list(&s["db"]["levels"]).len() {
        toast(
            s,
            "Pack endommagé. Sauvegarde ta bibliothèque avant restauration.",
        );
        return;
    }
    let i = num(&s["pack"]["at"]) as usize;
    let mode = text(&s["pack"]["mode"]);
    match key {
        "import" => effect(s, "pick", "extra_pack"),
        "export" if !levels.is_empty() => {
            let pack = json!({"format":FORMAT,"levels":levels});
            file(
                s,
                "Mes-memes.plaza",
                "application/octet-stream",
                &B64.encode(pack.to_string()),
                "share",
            );
        }
        "export" => toast(s, "Crée une scène pour commencer."),
        "new" if levels.len() < CAP => {
            s["pack"] = json!({"mode":"edit","at":levels.len(),"draft":{"scene":0,"clip":0,"answers":["","","",""]}})
        }
        "edit" => {
            if let Ok(j) = arg.parse::<usize>() {
                if j < levels.len() {
                    s["pack"] = json!({"mode":"edit","at":j,"draft":levels[j]});
                }
            }
        }
        "scene" | "clip" if mode == "edit" => {
            s["pack"]["draft"][key] =
                json!((num(&s["pack"]["draft"][key]) + 1) % if key == "clip" { 24 } else { 40 })
        }
        k if mode == "edit" && k.starts_with("text") => {
            if let Ok(j @ 0..=3) = k[4..].parse::<usize>() {
                s["pack"]["draft"]["answers"][j] =
                    json!(arg.trim().chars().take(28).collect::<String>());
            }
        }
        "delete" if mode == "edit" && i < levels.len() => s["pack"]["mode"] = json!("delete"),
        "play" if !levels.is_empty() => play(s, 0),
        "answer" if mode == "play" && s["pack"]["answer"].is_null() => {
            if let Ok(j @ 0..=3) = arg.parse::<u8>() {
                s["pack"]["answer"] = json!(j);
                s["cue"] = json!(if j == 0 { "success" } else { "failure" });
            }
        }
        "next" if mode == "play" && s["pack"]["answer"].is_number() => {
            if i + 1 < levels.len() {
                play(s, i + 1)
            } else {
                s["pack"] = Value::Null
            }
        }
        "save" | "remove" | "merge" => {
            match (key, mode) {
                ("save", "edit") => {
                    let Some(mut rows) = validate(&json!([working(s)])) else {
                        toast(
                            s,
                            "Indique quatre réponses différentes, de 28 caractères au maximum.",
                        );
                        return;
                    };
                    if i < levels.len() {
                        levels[i] = rows.remove(0)
                    } else {
                        levels.extend(rows)
                    }
                }
                ("remove", "delete") if i < levels.len() => {
                    levels.remove(i);
                }
                ("merge", "import") => levels.extend_from_slice(list(&s["pack"]["levels"])),
                _ => return,
            }
            if levels.len() <= CAP {
                s["db"]["levels"] = json!(levels);
                s["dirty"] = json!(true);
                s["pack"] = Value::Null;
            }
        }
        _ => (),
    }
}
