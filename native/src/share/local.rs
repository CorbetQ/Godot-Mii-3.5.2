//! Event-driven Wi-Fi sessions. Android stops discovery on pause. A delayed
//! callback must match both the live screen and its ephemeral ticket.
use super::*;

pub fn screen(s: &Value) -> Value {
    let mut items = Vec::new();
    let phase = text(&s["local_phase"]);
    match phase {
        "pick" => {
            let selected = list(&s["local_selection"]);
            let choice = num(&s["local_kind"]);
            items.push(tabs(
                &["Mii", "Tenue", "Animation"],
                choice as usize,
                "share.local.kind",
            ));
            if choice == 0 {
                items.push(line(format!(
                    "{} / 30 sélectionnés · Le surnom et l’anniversaire restent privés.",
                    selected.len()
                )));
                if !selected.is_empty() {
                    items.push(cta(
                        "Chercher un téléphone",
                        "share.local.begin",
                        "",
                        "wifi",
                    ))
                }
                let people = list(&s["db"]["people"]);
                let offset = num(&s["local_offset"]) as usize;
                if people.len() > 30 {
                    items.push(row([
                        btn("‹", "share.local.page", "prev", ""),
                        btn("›", "share.local.page", "next", ""),
                    ]))
                }
                for (i, d) in people.iter().enumerate().skip(offset).take(30) {
                    if d["trash"] == true {
                        continue;
                    }
                    let mut b = btn(
                        text(&d["name"]),
                        "share.local.toggle",
                        &i.to_string(),
                        "portrait",
                    );
                    b["selected"] = json!(selected.contains(&json!(i)));
                    items.push(b);
                }
                if people.is_empty() {
                    items.push(line("Crée et enregistre un Mii avant de l’envoyer."))
                }
            } else if choice == 1 {
                items.push(picker(s));
                items.push(cta("Envoyer sa tenue", "share.local.begin", "", "wifi"));
            } else {
                for i in 0..=list(&s["db"]["sequences"]).len().min(6) {
                    let track = animation(s, &i.to_string());
                    if crate::create::pose::valid(track) {
                        items.push(btn(
                            text(&track["name"]),
                            "share.local.begin",
                            &i.to_string(),
                            "body",
                        ));
                    }
                }
                if items.len() == 1 {
                    items.push(line(
                        "Enregistre d’abord une animation dans l’atelier des poses.",
                    ))
                }
            }
        }
        "visible" => {
            items.push(section(text(&s["local_alias"])));
            items.push(line(
                "L’autre téléphone peut sélectionner ce nom ou scanner ce code dans Wi-Fi local.",
            ));
            if !text(&s["qr"]).is_empty() {
                items.push(image(&s["qr"]))
            }
        }
        "browse" | "scan" => {
            items.push(line(
                "Sur le deuxième téléphone, ouvre Partage, puis Recevoir et Wi-Fi local.",
            ));
            for peer in list(&s["local_peers"]) {
                items.push(btn(text(peer), "share.local.peer", text(peer), "wifi"))
            }
            items.push(btn(
                "Scanner le QR de connexion",
                "share.local.scan",
                "",
                "scan",
            ));
            if phase == "scan" {
                items.push(btn(
                    "Rechercher à proximité",
                    "share.local.retry",
                    "",
                    "search",
                ))
            }
        }
        "pair" => {
            items.push(section(text(&s["local_code"])));
            items.push(line(
                "Les deux téléphones doivent afficher exactement le même code.",
            ));
            items.push(cta(
                "Les codes correspondent",
                "share.local.reply",
                "approve",
                "wifi",
            ));
            items.push(btn("Refuser", "share.local.reply", "deny", ""));
        }
        "done" => {
            items.push(section(text(&s["local_message"])));
            items.push(btn("Terminer", "back", "", ""));
        }
        _ => items.push(line(match phase {
            "moving" => "Transfert en cours…",
            "confirm" => "En attente de confirmation…",
            _ => "Connexion en cours…",
        })),
    }
    if phase != "done" {
        items.push(btn("Annuler", "back", "", ""))
    }
    json!({"id":format!("share.local.{phase}"),"title":"Wi-Fi local","subtitle":"Sur le même réseau · sans compte","items":items})
}
fn start(s: &mut Value, invite: &str) {
    let payload = text(&s["local_data"]).to_string();
    let id = sequence(s);
    s["local_live"] = json!(true);
    s["local_peers"] = json!([]);
    s["qr"] = Value::Null;
    s["local_phase"] = json!(if payload.is_empty() {
        "starting"
    } else if invite.is_empty() {
        "browse"
    } else {
        "connect"
    });
    effect(
        s,
        "local",
        json!({"id":id,"payload":payload,"invitation":invite}),
    )
}
pub fn update(s: &mut Value, action: &str, arg: &str) {
    match action {
        "share.local" => {
            app::navigate(s, "share.local");
            s["local_data"] = Value::Null;
            s["local_live"] = json!(false);
            if arg == "receive" {
                start(s, "");
                return;
            }
            s["local_kind"] = json!(0);
            s["local_offset"] = json!(0);
            s["local_phase"] = json!("pick");
            s["local_selection"] = if num(&s["index"]) >= 0 {
                json!([s["index"]])
            } else {
                json!([])
            }
        }
        "share.local.kind" => s["local_kind"] = json!(arg.parse::<u8>().unwrap_or(0).min(2)),
        "share.local.page" => {
            let max = list(&s["db"]["people"]).len().saturating_sub(1) / 30 * 30;
            let at = num(&s["local_offset"]) + if arg == "next" { 30 } else { -30 };
            s["local_offset"] = json!((at.max(0) as usize).min(max))
        }
        "share.local.toggle" => {
            let Ok(i) = arg.parse::<usize>() else { return };
            let Some(chosen) = s["local_selection"].as_array_mut() else {
                return;
            };
            if let Some(at) = chosen.iter().position(|v| *v == i) {
                chosen.remove(at);
            } else if chosen.len() < 30 {
                chosen.push(json!(i))
            } else {
                toast(s, "30 Mii maximum par envoi.")
            }
        }
        "share.local.begin" => {
            let (kind, items) = match num(&s["local_kind"]) {
                0 => (
                    "mii",
                    list(&s["local_selection"])
                        .iter()
                        .filter_map(|n| list(&s["db"]["people"]).get(num(n) as usize))
                        .filter(|d| d["trash"] != true)
                        .map(|d| codec::card(d, true))
                        .collect(),
                ),
                1 => ("look", vec![codec::look(&s["avatar"])]),
                _ => ("clip", vec![animation(s, arg).clone()]),
            };
            let bundle = json!({"version":1,"kind":kind,"items":items});
            if codec::validate_bundle(&bundle).is_none() || bundle.to_string().len() > 262144 {
                return toast(s, "Sélection invalide");
            }
            s["local_data"] = json!(bundle.to_string());
            start(s, "")
        }
        "share.local.peer" if s["local_phase"] == "browse" => {
            s["local_phase"] = json!("connect");
            effect(s, "peer", arg)
        }
        "share.local.scan" => {
            s["local_phase"] = json!("scan");
            s["local_live"] = json!(false);
            effect(s, "pick", "nearby")
        }
        "share.local.retry" => start(s, ""),
        "share.local.reply" if s["local_phase"] == "pair" => {
            s["local_phase"] = json!("confirm");
            effect(s, "reply", arg)
        }
        _ => {}
    }
}
fn finish(s: &mut Value, message: &str) {
    if s["route"] == "share.preview" {
        s["incoming"] = Value::Null;
        app::update(s, "back", "")
    }
    s["local_live"] = json!(false);
    s["local_phase"] = json!("done");
    s["local_message"] = json!(message);
    s["local_data"] = Value::Null;
    s["qr"] = Value::Null;
}
pub fn event(s: &mut Value, kind: &str, arg: &str) {
    if !matches!(text(&s["route"]), "share.local" | "share.preview") {
        return;
    }
    if kind == "extra_scan_local"
        && s["local_phase"] == "scan"
        && !text(&s["local_data"]).is_empty()
    {
        if arg.is_empty() || arg.starts_with("LOCAL1:") {
            start(s, arg)
        } else {
            toast(s, "Ce QR n’est pas une invitation Wi-Fi locale.")
        }
        return;
    }
    if s["local_live"] != true {
        return;
    }
    if kind == "pause" {
        finish(s, "Échange interrompu. Relance la connexion.");
        return;
    }
    let Some((id, data)) = arg.split_once(':') else {
        return;
    };
    if id.parse::<i32>().ok() != Some(num(&s["share_id"])) {
        return;
    }
    let status = kind.trim_start_matches("extra_local_");
    match status {
        "saved" => s["cue"] = json!("success"),
        "refused" | "duplicate" => s["cue"] = json!("cancel"),
        "wifi" | "lost" | "timeout" => s["cue"] = json!("failure"),
        _ => {}
    }
    match status {
        "visible" => {
            s["local_phase"] = json!("visible");
            s["local_alias"] = json!(data.rsplit(':').next());
            effect(s, "qr", json!({"text":data,"id":num(&s["share_id"])}))
        }
        "found" => {
            if let Some(peers) = s["local_peers"].as_array_mut() {
                if peers.len() < 24 {
                    peers.push(json!(data))
                }
            }
        }
        "gone" => {
            if let Some(peers) = s["local_peers"].as_array_mut() {
                peers.retain(|d| d != data)
            }
        }
        "pair" => {
            s["local_phase"] = json!("pair");
            s["local_code"] = json!(data)
        }
        "moving" => s["local_phase"] = json!("moving"),
        "preview" if s["local_phase"] == "moving" => {
            let incoming = if data.len() <= 262144 {
                serde_json::from_str::<Value>(data)
                    .ok()
                    .as_ref()
                    .and_then(codec::validate_bundle)
            } else {
                None
            };
            if let Some(b) = incoming {
                s["incoming"] = b;
                app::navigate(s, "share.preview")
            } else {
                effect(s, "reply", "refused");
                finish(s, "Données incompatibles. Enregistrement annulé.")
            }
        }
        "wifi" => finish(s, "Connecte les deux téléphones au même réseau Wi-Fi."),
        "lost" => finish(s, "La connexion a été interrompue."),
        "timeout" => finish(s, "Le délai de connexion a expiré."),
        "duplicate" => finish(s, "Déjà dans la collection du destinataire."),
        "refused" => finish(s, "Échange refusé."),
        "saved" => finish(s, "L’enregistrement a été confirmé."),
        _ => {}
    }
}
