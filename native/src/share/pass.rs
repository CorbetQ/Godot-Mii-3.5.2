//! PlazaPass is a one-shot, reciprocal exchange. Confirmation of a connection
//! and acceptance into the library are independent, deliberate events.
use super::*;

pub fn page(s: &Value) -> Value {
    let p = &s["pass"];
    let mut scene = avatar(s);
    let mut items = Vec::new();
    if p["received"].is_object() {
        let card = &p["received"];
        scene["avatar"] = card["avatar"].clone();
        items.extend([
            section(&format!(
                "{}  ·  {} ★",
                text(&card["avatar"]["name"]),
                num(&card["points"])
            )),
            line(format!(
                "{} mèmes joints. Les étoiles restent à ton ami.",
                list(&card["levels"]).len()
            )),
            cta(
                "Ajouter à ma bibliothèque",
                "share.pass.accept",
                "",
                "receive",
            ),
            btn("Refuser", "share.pass.stop", "", ""),
        ]);
    } else if p["active"] == true {
        scene = Value::Null;
        if p["qr"].is_string() {
            items.extend([image(&p["qr"]),line("Invitation à usage unique pendant 90 secondes. Montre ce QR uniquement à ton ami.")]);
        } else {
            items.push(line("Connexion en cours…"))
        }
        items.push(btn("Annuler", "share.pass.stop", "", ""));
    } else {
        items.push(picker(s));
        items.push(line("Échange sur le même Wi-Fi. Seuls le Mii, sa tenue, son nom et le total d’étoiles sont envoyés. Surnom, anniversaire et fichiers personnels restent ici."));
        if !list(&s["db"]["levels"]).is_empty() {
            items.push(btn(
                if s["join_levels"] == true {
                    "Joindre mes mèmes · Oui"
                } else {
                    "Joindre mes mèmes · Non"
                },
                "share.pass.include",
                "",
                "gallery",
            ));
        }
        if p["code"].is_string() {
            items.push(cta("Confirmer l’échange", "share.pass.join", "", "wifi"));
            items.push(btn("Annuler", "share.pass.stop", "", ""));
        } else {
            items.push(cta("Inviter un ami", "share.pass.host", "", "wifi"));
            items.push(btn("Scanner son invitation", "share.pass.scan", "", "scan"));
        }
    }
    json!({"title":"PlazaPass","scene":scene,"items":items})
}
pub fn update(s: &mut Value, key: &str, _arg: &str) {
    match key {
        "stop" => {
            if s["pass"]["active"] == true {
                effect(s, "pass.stop", "");
            }
            s["pass"] = Value::Null;
        }
        "include" => s["join_levels"] = json!(s["join_levels"] != true),
        "scan" if s["pass"].is_null() => effect(s, "pick", "camera"),
        "host" | "join" if s["pass"]["active"] != true && s["pass"]["received"].is_null() => {
            let code = text(&s["pass"]["code"]);
            if (key == "host") != code.is_empty() {
                return;
            }
            let levels = if s["join_levels"] == true {
                memes::library(s)
            } else {
                vec![]
            };
            let card=json!({"avatar":codec::card(&s["avatar"],true),"points":num(&s["db"]["points"]),"levels":levels}).to_string();
            if card.len() > 131056 {
                toast(
                    s,
                    "Pack trop volumineux. Désactive les mèmes et partage-les par fichier.",
                );
                return;
            }
            let command = json!({"code":code,"card":card});
            s["pass"] = json!({"active":true});
            effect(s, "pass", command);
        }
        "accept" if s["pass"]["received"].is_object() => {
            let incoming = s["pass"]["received"].clone();
            let avatar = &incoming["avatar"];
            let mut levels = memes::library(s);
            let extra = list(&incoming["levels"]);
            if !extra.is_empty() {
                if levels.len() + extra.len() > 30 {
                    toast(s, "Pas assez de place dans le pack de mèmes.");
                    return;
                }
                levels.extend_from_slice(extra);
                s["db"]["levels"] = json!(levels);
                s["dirty"] = json!(true);
            }
            let people = s["db"]["people"].as_array_mut().unwrap();
            let index = people
                .iter()
                .position(|v| v["trash"] != true && codec::card(v, true) == *avatar)
                .unwrap_or_else(|| {
                    people.push(avatar.clone());
                    people.len() - 1
                });
            app::select(s, index);
            s["dirty"] = json!(true);
            s["pass"] = Value::Null;
            toast(s, "Carte ajoutée à la bibliothèque");
        }
        _ => (),
    }
}
fn parse(arg: &str) -> Option<Value> {
    if arg.len() > 131056 {
        return None;
    }
    let card: Value = serde_json::from_str(arg).ok()?;
    if !app::data::valid_avatar(&card["avatar"]) {
        return None;
    }
    let points = app::data::integer(&card["points"])?.clamp(0, 1_000_000_000);
    let levels = memes::validate(&card["levels"])?;
    Some(json!({"points":points,"levels":levels,"avatar":codec::card(&card["avatar"],true)}))
}
pub fn event(s: &mut Value, kind: &str, arg: &str) -> bool {
    if kind == "extra_pair" && s["pass"].is_null() && arg.starts_with("PASS1:") && arg.len() < 160 {
        s["pass"] = json!({"code":arg});
        return true;
    }
    if s["pass"]["active"] != true {
        return false;
    }
    match kind {
        "extra_invite" if s["pass"]["id"].is_null() => {
            let id = sequence(s);
            s["pass"]["id"] = json!(id);
            effect(s, "qr", json!({"target":"pass","text":arg,"id":id}));
        }
        "qr" if s["pass"]["qr"].is_null() => {
            let Some((id, png)) = arg.split_once(':') else {
                return true;
            };
            if id.parse::<i64>().ok() != s["pass"]["id"].as_i64() || s["pass"]["id"].is_null() {
                return true;
            }
            if png.is_empty() {
                update(s, "stop", "");
                toast(s, "Impossible de créer l’invitation.");
            } else {
                s["pass"]["qr"] = json!(png);
                s["cue"] = json!("qr");
            }
        }
        "extra_card" => {
            if let Some(card) = parse(arg) {
                s["pass"] = json!({"received":card});
                s["cue"] = json!("success");
            } else {
                update(s, "stop", "");
                toast(s, "Carte invalide. Rien n’a été importé.");
            }
        }
        "extra_offline" | "pause" => {
            update(s, "stop", "");
            if kind != "pause" {
                toast(s, "Vérifiez votre Wi-Fi et recréez l’invitation.");
            }
        }
        _ => return false,
    }
    true
}
