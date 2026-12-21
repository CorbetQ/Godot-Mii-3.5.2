//! Sharing screens. Only the reducer starts a transfer or writes to the
//! database. Rendering a QR again or receiving a stale callback is inert.
use crate::app;
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use serde_json::{json, Value};
mod codec;
mod console;
mod face;
mod guide;
mod inspect;
mod local;
mod memes;
mod pass;
pub(crate) mod screen;
mod tables;

fn num(v: &Value) -> i32 {
    app::data::num(v).clamp(i32::MIN as i64, i32::MAX as i64) as i32
}
fn text(v: &Value) -> &str {
    v.as_str().unwrap_or("")
}
fn list(v: &Value) -> &[Value] {
    v.as_array().map_or(&[], Vec::as_slice)
}
fn btn(label: &str, action: &str, arg: &str, icon: &str) -> Value {
    json!({"type":"button","label":label,"action":action,"arg":arg,"icon":icon})
}
fn cta(label: &str, action: &str, arg: &str, icon: &str) -> Value {
    let mut button = btn(label, action, arg, icon);
    button["primary"] = json!(true);
    button
}
fn link(label: &str, target: &str, icon: &str) -> Value {
    btn(label, "go", target, icon)
}
fn line(label: impl AsRef<str>) -> Value {
    json!({"type":"text","label":label.as_ref()})
}
fn section(label: &str) -> Value {
    json!({"type":"section","label":label})
}
fn tabs(names: &[&str], selected: usize, action: &str) -> Value {
    let buttons: Vec<_> = names
        .iter()
        .enumerate()
        .map(|(i, name)| {
            let mut b = btn(name, action, &i.to_string(), "");
            b["selected"] = json!(i == selected);
            b
        })
        .collect();
    json!({"type":"tabs","items":buttons})
}
fn row<const N: usize>(items: [Value; N]) -> Value {
    json!({"type":"row","items":items.as_slice()})
}
fn grid(items: Vec<Value>) -> Value {
    json!({"type":"grid","columns":2,"items":items})
}
fn image(png: &Value) -> Value {
    json!({"type":"image","base64":png,"label":"Code QR","qr":true})
}
fn effect(s: &mut Value, name: &str, arg: impl ToString) {
    s["effect"] = json!({"action":format!("native.share.{name}"),"arg":arg.to_string()});
}
fn toast(s: &mut Value, msg: &str) {
    s["toast"] = json!(msg)
}
fn sequence(s: &mut Value) -> i32 {
    let id = num(&s["share_id"]).wrapping_add(1);
    s["share_id"] = json!(id);
    id
}
fn file(s: &mut Value, name: &str, mime: &str, data: &str, op: &str) {
    effect(
        s,
        "file",
        json!({"name":name,"mime":mime,"data":data,"op":op}),
    )
}
fn target(s: &Value) -> usize {
    s["console_id"].as_u64().unwrap_or(1).min(4) as usize
}
fn sex(s: &Value) -> u8 {
    s["console_sex"]
        .as_u64()
        .map(|n| n.min(1) as u8)
        .unwrap_or_else(|| {
            B64.decode(text(&s["avatar"]["raw"]))
                .ok()
                .and_then(|b| b.get(40).copied())
                .unwrap_or(0)
                .min(1)
        })
}
fn converted(s: &Value) -> Value {
    console::convert(&s["avatar"], target(s))
}
fn book(s: &Value) -> Value {
    guide::steps(&converted(s), target(s), sex(s))
}
fn avatar(s: &Value) -> Value {
    json!({"avatar":s["avatar"],"view":"head","height":175})
}
fn picker(s: &Value) -> Value {
    let title = text(&s["avatar"]["name"]);
    if list(&s["db"]["people"]).is_empty() {
        return link(title, "library", "library");
    }
    row([
        btn("‹", "cycle", "prev", ""),
        link(title, "library", ""),
        btn("›", "cycle", "next", ""),
    ])
}
fn animation<'a>(s: &'a Value, index: &str) -> &'a Value {
    let n = index.parse::<usize>().unwrap_or(0);
    if n == 0 {
        &s["db"]["pose_work"]
    } else {
        &s["db"]["sequences"][n - 1]
    }
}
fn qr(s: &mut Value, kind: &str) -> Option<()> {
    let d = &s["avatar"];
    let mut req = match kind {
        "mii" => json!({"text":codec::pack("MP1:",&codec::file(d))?}),
        "look" => json!({"text":codec::pack("LOOK1:",&codec::look(d))?}),
        "console" if matches!(target(s), 1 | 2 | 4) => {
            let base = console::char_bytes(&console::convert(d, 1), Some(sex(s)))?;
            if target(s) == 4 {
                let expanded = console::char_bytes(&converted(s), Some(sex(s)))?;
                json!({"target":"switch","base":B64.encode(base),"expanded":B64.encode(expanded)})
            } else {
                json!({"target":"ver3","base":B64.encode(base)})
            }
        }
        _ => json!({"text":codec::encode_clip(animation(s,kind.strip_prefix("clip.")?))?}),
    };
    req["id"] = json!(sequence(s));
    s["qr"] = Value::Null;
    s["qr_label"] = json!(match kind {
        "mii" => "Mii Plaza",
        "look" => "Tenue",
        "console" => console::TARGETS[target(s)],
        _ => "Animation",
    });
    app::navigate(s, "share.qr");
    effect(s, "qr", req);
    Some(())
}

pub fn screen(s: &Value) -> Value {
    let mut page = layout(s);
    page["share_music"] = json!(match text(&s["route"]) {
        "share" => 1,
        "share.pass" if s["pass"]["qr"].is_string() || s["pass"]["received"].is_object() => 3,
        "share.pass" | "share.screen" => 2,
        "share.qr" if s["qr"].is_string() => 3,
        "share.guide" | "share.preview" => 3,
        "share.local"
            if s["local_phase"] == "done"
                || (s["local_phase"] == "visible" && s["qr"].is_string()) =>
            3,
        "share.console" | "share.animations" | "share.local" | "share.qr" => 2,
        _ => 0,
    });
    page
}
fn layout(s: &Value) -> Value {
    let mut scene = Value::Null;
    let mut items = Vec::new();
    let mut nav = Value::Null;
    let mut title = "Partage";
    let mut subtitle = String::new();
    match text(&s["route"]) {
        "share.pass" => return pass::page(s),
        "share.memes" => return memes::page(s),
        "share.screen" => return screen::page(s),
        "share.qr" => {
            title = "Code QR";
            subtitle = text(&s["qr_label"]).to_owned();
            if s["qr"].is_null() {
                items.push(line("Création du code…"))
            } else if s["qr"] == "" {
                items.push(line(
                    "Ce contenu ne tient pas dans un QR. Essaie le partage par fichier.",
                ))
            } else {
                items.extend([
                    image(&s["qr"]),
                    row([
                        btn("Enregistrer", "share.png", "save", "file"),
                        cta("Partager", "share.png", "share", "share"),
                    ]),
                ])
            }
        }
        "share.face" => {
            title = "Face2Mii";
            subtitle = "Sur cet appareil · hors ligne".into();
            if s["face_busy"] == true || s["arrival"]["kind"] == "face_error" {
                scene = json!({"avatar":s["avatar"],"view":"head","height":236});
            }
            if s["face_busy"] == true {
                items.push(line("Analyse des traits du visage…"))
            } else {
                if s["face_result"].is_object() {
                    scene = json!({"avatar":s["face_result"],"view":"head","height":236});
                    items.push(cta(
                        "Retoucher dans l’Atelier",
                        "share.retouch",
                        "",
                        "editor",
                    ));
                    face::controls(s, &mut items);
                } else {
                    items.push(line("Cadre un visage bien éclairé ou choisis une personne sur une photo de groupe."))
                }
                items.extend([
                    btn("Prendre une photo", "share.pick", "selfie", "photo"),
                    btn("Choisir dans la galerie", "share.pick", "face", "gallery"),
                    line("La photo reste sur ton téléphone. Face2Mii ne conserve aucune copie."),
                ]);
            }
        }
        "share.animations" => {
            title = "Animations";
            subtitle = "Choisis un projet à envoyer".into();
            for i in 0..=list(&s["db"]["sequences"]).len().min(6) {
                let track = animation(s, &i.to_string());
                if crate::create::pose::valid(track) {
                    let label = format!("{} · {} s", text(&track["name"]), num(&track["duration"]));
                    items.push(btn(&label, "share.qr", &format!("clip.{i}"), "qr"));
                }
            }
            if items.is_empty() {
                items.push(line(
                    "Crée une animation puis reviens ici pour la partager.",
                ))
            }
            items.push(link("Atelier des poses", "animation", "body"));
        }
        "share.console" => {
            title = "Consoles";
            scene = json!({"avatar":converted(s),"view":"head","height":176});
            items.extend([
                picker(s),
                tabs(&console::TARGETS, target(s), "share.console"),
                tabs(&["Masculin", "Féminin"], sex(s) as usize, "share.sex"),
            ]);
            if matches!(target(s), 1 | 2 | 4) {
                items.push(cta("Afficher le QR console", "share.qr", "console", "qr"))
            }
            items.extend([
                btn("Recréer ce Mii", "share.guide.open", "", "reading"),
                btn("Exporter la fiche PDF", "share.guide", "", "file"),
            ]);
            if target(s) == 0 || target(s) >= 3 {
                items.push(btn(
                    if target(s) == 0 {
                        "Fichier Wii (.mii)"
                    } else {
                        "Fichier CharInfo (.bin)"
                    },
                    "share.binary",
                    "",
                    "file",
                ));
            }
            items.push(line("Les coupes, couleurs et accessoires non pris en charge sont adaptés à la console choisie."));
        }
        "share.guide" => {
            title = "Recréation";
            let book = book(s);
            subtitle = text(&book["title"]).into();
            items.extend([
                line(text(&book["path"])),
                btn("Exporter en PDF", "share.guide", "", "file"),
            ]);
            for (i, step) in list(&book["steps"]).iter().enumerate() {
                items.push(section(&format!("{}. {}", i + 1, text(&step["title"]))));
                let lines = list(&step["rows"])
                    .iter()
                    .map(|row| format!("{}   ·   {}", text(&row[0]), text(&row[1])))
                    .collect::<Vec<_>>()
                    .join("\n");
                items.push(line(lines));
            }
            items.push(line(
                "Termine puis confirme l’enregistrement sur la console.",
            ));
        }
        "share.preview" => {
            title = "Importation";
            let incoming = &s["incoming"];
            let rows = list(&incoming["items"]);
            if let Some(first) = rows.first() {
                match text(&incoming["kind"]) {
                    "mii" => {
                        scene = json!({"avatar":first,"height":215});
                        items.push(section(
                            &rows
                                .iter()
                                .map(|d| text(&d["name"]))
                                .collect::<Vec<_>>()
                                .join(", "),
                        ));
                    }
                    "look" => {
                        scene =
                            json!({"avatar":codec::apply_look(&s["avatar"],first),"height":245});
                        items.push(section("Nouvelle tenue"));
                    }
                    _ => items.push(section(&format!(
                        "Animation · {} · {} s",
                        text(&first["name"]),
                        num(&first["duration"])
                    ))),
                }
                items.push(cta("Enregistrer", "share.accept", "", "plus"));
                if rows.len() == 1 && incoming["kind"] == "mii" && s["local_live"] != true {
                    items.push(btn(
                        "Retoucher dans l’Atelier",
                        "share.retouch",
                        "",
                        "editor",
                    ))
                }
            }
            items.push(btn("Refuser", "back", "", ""));
        }
        "share.backup" => {
            title = "Sauvegardes";
            items.extend([section("Toute ta bibliothèque"),
                line("Le fichier JSON contient ta bibliothèque, les brouillons, les projets et les réglages. Conserve-le dans un endroit privé."),
                cta("Exporter une copie","share.backup","","file"),
                btn("Restaurer un fichier","share.pick","backup","receive"),
                line("Les musiques personnelles, photos et fichiers 3D locaux ne sont pas inclus.")]);
            if s["can_recover"] == true {
                items.push(btn(
                    "Avant la dernière restauration",
                    "share.recover",
                    "",
                    "library",
                ));
            }
            if s["can_legacy"] == true {
                items.push(btn(
                    "Copie de départ · migration",
                    "share.legacy",
                    "",
                    "library",
                ));
            }
        }
        "share.restore" => {
            title = "Restaurer la sauvegarde";
            items.extend([line(format!("{} Mii dans ce fichier. La restauration remplacera les données de l’application. Une copie de secours sera conservée sur ce téléphone.",list(&s["restore_db"]["people"]).len())),
                cta("Remplacer ma bibliothèque","share.restore","","receive"),btn("Annuler","back","","")]);
        }
        "share.update" => return inspect::updates(s),
        "share.inspect" => return inspect::screen(s),
        "share.local" => return local::screen(s),
        _ => {
            nav = json!("share");
            let receive = s["share_receive"] == true;
            items.push(tabs(
                &["Envoyer", "Recevoir"],
                receive as usize,
                "share.tab",
            ));
            if receive {
                items.extend([
                    section("Depuis un code QR"),
                    cta("Scanner avec la caméra", "share.pick", "camera", "scan"),
                    btn("Lire une image", "share.pick", "image", "gallery"),
                    line("Mii Plaza, tenues, animations, Wii U, 3DS et Switch 2."),
                    section("Autres méthodes"),
                    btn("Wi-Fi local", "share.local", "receive", "wifi"),
                    btn("Importer un fichier", "share.pick", "avatar", "file"),
                ]);
            } else {
                scene = avatar(s);
                items.push(picker(s));
                items.push(grid(vec![
                    btn("Code QR", "share.qr", "mii", "qr"),
                    btn("Wi-Fi local", "share.local", "send", "wifi"),
                    link("Consoles", "share.console", "handheld"),
                    btn("Fichier", "share.file", "save", "file"),
                    btn("Tenue", "share.qr", "look", "closet"),
                    link("Animation", "share.animations", "body"),
                ]));
                items.push(btn("Exporter le modèle 3D", "share.glb", "", "body"));
                items.push(btn(
                    "Partager le fichier Mii Plaza",
                    "share.file",
                    "share",
                    "share",
                ));
                items.push(line("Le fichier et le QR Plaza contiennent le profil et la tenue. Le Wi-Fi local retire le surnom et l’anniversaire."));
            }
            items.push(link(
                "Console2Mii · Lire une capture",
                "share.screen",
                "gallery",
            ));
            items.push(grid(vec![
                link("PlazaPass", "share.pass", "wifi"),
                link("Mes mèmes", "share.memes", "arcade"),
            ]));
            items.push(link("Sauvegardes", "share.backup", "library"));
        }
    }
    let mut page = json!({"title":title,"subtitle":subtitle,"items":items});
    if nav.is_string() {
        page["nav"] = nav
    }
    if scene.is_object() {
        page["scene"] = scene
    }
    page
}

fn accept(s: &mut Value) {
    let incoming = s["incoming"].clone();
    let rows = list(&incoming["items"]);
    if rows.is_empty() {
        return;
    }
    let mut count = 0;
    match text(&incoming["kind"]) {
        "mii" => {
            let Some(library) = s["db"]["people"].as_array_mut() else {
                return;
            };
            let first = library.len();
            for row in rows {
                let identity = codec::card(row, true);
                if library.iter().any(|d| {
                    d["trash"] != true
                        && d["name"] == row["name"]
                        && codec::card(d, true) == identity
                }) {
                    continue;
                }
                let mut record = row.clone();
                record["fav"] = json!(false);
                record["trash"] = json!(false);
                record["group"] = json!("");
                record["stats"] = json!({});
                library.push(record);
                count += 1;
            }
            if count > 0 {
                app::select(s, first)
            }
        }
        kind @ ("look" | "clip") => {
            let (key, cap) = if kind == "clip" {
                ("received_clips", 24)
            } else {
                ("looks", 12)
            };
            if !s["db"][key].is_array() {
                s["db"][key] = json!([])
            }
            let data = s["db"][key].as_array_mut().unwrap();
            if !data.contains(&rows[0]) {
                if data.len() >= cap {
                    return toast(s, "Collection pleine. Libère un emplacement.");
                }
                data.insert(0, rows[0].clone());
                count = 1
            }
        }
        _ => return,
    }
    let result = if count > 0 { "saved" } else { "duplicate" };
    if count > 0 {
        s["dirty"] = json!(true)
    }
    s["incoming"] = Value::Null;
    if s["local_live"] == true {
        app::update(s, "back", "");
        effect(s, "reply", result);
        s["local_phase"] = json!("confirm");
    } else {
        app::update(s, "back", "");
        s["cue"] = json!(if count > 0 { "success" } else { "cancel" });
        toast(
            s,
            if count > 0 {
                "Enregistrement réussi"
            } else {
                "Déjà dans ta collection"
            },
        );
    }
}
fn event(s: &mut Value, kind: &str, arg: &str) {
    if kind == "extra_fabric" {
        app::update(s, "fabric", arg);
        return;
    }
    if kind == "extra_screen" && s["route"] == "share.screen" {
        screen::image(s, arg);
        return;
    }
    if kind == "extra_pack" && s["route"] == "share.memes" {
        memes::receive(s, arg);
        return;
    }
    if s["route"] == "share.pass" && pass::event(s, kind, arg) {
        return;
    }
    if kind == "release" || kind.starts_with("update_") {
        inspect::event(s, kind, arg);
        return;
    }
    if !text(&s["route"]).starts_with("share") {
        return;
    }
    if kind.starts_with("extra_local_") || matches!(kind, "pause" | "extra_scan_local") {
        local::event(s, kind, arg);
        return;
    }
    match kind {
        "qr" => {
            let Some((id, png)) = arg.split_once(':') else {
                return;
            };
            if !s["qr"].is_null() || id.parse::<i32>().ok() != Some(num(&s["share_id"])) {
                return;
            }
            if s["route"] == "share.qr"
                || (s["route"] == "share.local" && s["local_phase"] == "visible")
            {
                s["qr"] = json!(png);
                s["cue"] = json!(if png.is_empty() { "failure" } else { "qr" })
            }
        }
        "backup" if s["route"] == "share.backup" => {
            if let Some(db) = serde_json::from_str::<Value>(arg)
                .ok()
                .filter(app::valid_db)
            {
                s["restore_db"] = db;
                app::navigate(s, "share.restore");
            } else {
                toast(s, "Sauvegarde invalide. Ta bibliothèque est intacte.")
            }
        }
        "inspect_json" | "snapshot" if s["route"] == "share.inspect" => {
            inspect::event(s, kind, arg)
        }
        "face_busy" | "face_ready" | "face_error" | "face_cancel" if s["route"] == "share.face" => {
            s["face_busy"] = json!(kind == "face_busy");
            s["arrival"] = json!({"kind":kind});
            if kind == "face_busy" && s["db"]["settings"]["motion"] != false {
                s["arrival"]["photo"] = json!(arg);
            }
            if kind == "face_ready" {
                if face::receive(s, arg).is_none() {
                    s["arrival"]["kind"] = json!("face_error");
                    toast(s, "Le portrait n’a pas pu être reconnu.")
                }
            } else if kind == "face_error" {
                toast(s, arg)
            }
        }
        "avatar" | "code" | "extra_animation" | "extra_look" | "ver3" | "switch2" | "uds" => {
            if let Some(bundle) = codec::incoming(kind, arg) {
                if matches!(kind, "code" | "ver3" | "switch2") && bundle["kind"] == "mii" {
                    s["arrival"] = json!({"kind":"qr"});
                }
                s["incoming"] = bundle;
                app::navigate(s, "share.preview")
            } else {
                toast(s, "Fichier ou code invalide. Rien n’a été importé.")
            }
        }
        "extra_pair" if s["route"] == "share" => {
            app::navigate(s, "share.pass");
            pass::event(s, kind, arg);
        }
        _ => {}
    }
}

pub fn update(s: &mut Value, action: &str, arg: &str) {
    if let Some(kind) = action.strip_prefix("share.event.") {
        event(s, kind, arg);
        return;
    }
    if let Some(key) = action.strip_prefix("share.screen.") {
        if s["route"] == "share.screen" {
            screen::update(s, key, arg);
        }
        return;
    }
    if let Some(key) = action.strip_prefix("share.pass.") {
        if s["route"] == "share.pass" {
            pass::update(s, key, arg);
        }
        return;
    }
    if let Some(key) = action.strip_prefix("share.memes.") {
        if s["route"] == "share.memes" {
            memes::update(s, key, arg);
        }
        return;
    }
    if action == "back" {
        if s["route"] == "share.pass" && s["pass"].is_object() {
            pass::update(s, "stop", "");
            return;
        }
        if s["route"] == "share.memes" && s["pack"].is_object() {
            s["pack"] = Value::Null;
            return;
        }
    }
    if action.starts_with("share.face.") {
        face::update(s, action, arg);
        return;
    }
    if action.starts_with("share.local") {
        local::update(s, action, arg);
        return;
    }
    if action.starts_with("share.inspect") || action.starts_with("share.update") {
        inspect::update(s, action, arg);
        return;
    }
    match action {
        "back" => {
            match text(&s["route"]) {
                "share.preview" if s["local_live"] == true => {
                    s["incoming"] = Value::Null;
                    app::update(s, "back", "");
                    s["local_phase"] = json!("confirm");
                    effect(s, "reply", "refused");
                    return;
                }
                "share.local" | "share.face" => {
                    sequence(s);
                    s["local_live"] = json!(false);
                    for k in [
                        "face_busy",
                        "face_result",
                        "face_samples",
                        "face_base",
                        "face_locks",
                        "face_add",
                        "face_compare",
                        "face_show",
                        "qr",
                        "local_data",
                    ] {
                        s[k] = Value::Null
                    }
                    effect(s, "stop", "")
                }
                "share.restore" => s["restore_db"] = Value::Null,
                "share.preview" => s["incoming"] = Value::Null,
                "share.qr" => s["qr"] = Value::Null,
                "share.inspect" => {
                    s["inspect_data"] = Value::Null;
                    s["snapshot"] = Value::Null;
                    s["inspect_mode"] = json!(0)
                }
                _ => {}
            }
            app::update(s, "back", "")
        }
        "share.glb" => s["effect"] = json!({"action":"native.glb","arg":s["avatar"].to_string()}),
        "share.pick" => {
            s["face_add"] = json!(false);
            effect(s, "pick", arg)
        }
        "share.backup" => {
            s["dirty"] = json!(true);
            effect(s, "backup", "")
        }
        "share.restore" if s["route"] == "share.restore" && app::valid_db(&s["restore_db"]) => {
            let mut restored = app::from_db(s["restore_db"].take());
            restored["dirty"] = json!(true);
            restored["restore"] = json!(true);
            *s = restored;
            toast(s, "Bibliothèque restaurée")
        }
        "share.tab" => s["share_receive"] = json!(arg == "1"),
        "share.qr" => {
            if qr(s, arg).is_none() {
                toast(s, "Impossible de créer ce code.")
            }
        }
        "share.png" if !text(&s["qr"]).is_empty() => file(
            s,
            "Plaza-QR.png",
            "image/png",
            text(&s["qr"]).to_owned().as_str(),
            arg,
        ),
        "share.file" => file(
            s,
            "Mii.miiplaza",
            "application/json",
            &B64.encode(codec::file(&s["avatar"]).to_string()),
            arg,
        ),
        "share.sex" => s["console_sex"] = json!(if arg == "1" { 1 } else { 0 }),
        "share.console" => s["console_id"] = json!(arg.parse::<usize>().unwrap_or(1).min(4)),
        "share.binary" => {
            let wii = target(s) == 0;
            let data = if wii {
                console::wii_write(&converted(s), sex(s)).map(|d| B64.encode(d))
            } else {
                console::char_bytes(&converted(s), Some(sex(s))).map(|d| B64.encode(d))
            };
            if let Some(bytes) = data {
                file(
                    s,
                    if wii { "Plaza.mii" } else { "CharInfo.bin" },
                    "application/octet-stream",
                    &bytes,
                    "save",
                )
            } else {
                toast(s, "Conversion impossible")
            }
        }
        "share.guide.open" => {
            app::navigate(s, "share.guide");
            s["cue"] = json!("guide")
        }
        "share.guide" => {
            let mut request = book(s);
            request["avatar"] = converted(s);
            effect(s, "guide", request)
        }
        "share.retouch" => {
            let d = if s["route"] == "share.face" {
                &s["face_result"]
            } else {
                &s["incoming"]["items"][0]
            };
            if app::valid_avatar(d) {
                app::update(s, "import", &d.to_string());
                s["face_compare"] = Value::Null;
                s["face_show"] = json!(false);
            }
        }
        "share.accept" if s["route"] == "share.preview" => accept(s),
        _ => {}
    }
}

#[cfg(test)]
mod tests;

#[cfg(test)]
mod restored_tests {
    use super::*;
    #[test]
    fn invitation_never_imports_without_confirmation_or_changes_points() {
        let mut s = app::initial("");
        app::navigate(&mut s, "share.pass");
        s["avatar"]["nick"] = json!("privé");
        s["avatar"]["birthday"] = json!("0228");
        update(&mut s, "share.pass.host", "");
        let payload: Value = serde_json::from_str(text(&s["effect"]["arg"])).unwrap();
        let card = text(&payload["card"]);
        assert!(!card.contains("privé") && !card.contains("0228"));
        event(&mut s, "extra_invite", "PASS1:invitation");
        event(&mut s, "qr", "0:stale");
        assert_eq!(screen(&s)["share_music"], 2);
        event(&mut s, "qr", "1:image");
        assert_eq!(screen(&s)["share_music"], 3);
        event(&mut s, "extra_card", card);
        assert!(s["pass"]["received"].is_object());
        assert_eq!(list(&s["db"]["people"]).len(), 0);
        update(&mut s, "back", "");
        event(&mut s, "extra_card", card);
        assert!(s["pass"].is_null());
        update(&mut s, "share.pass.host", "");
        let mut data: Value = serde_json::from_str(card).unwrap();
        data["points"] = json!(52);
        event(&mut s, "extra_card", &data.to_string());
        update(&mut s, "share.pass.accept", "");
        assert_eq!(list(&s["db"]["people"]).len(), 1);
        assert_eq!(s["db"]["points"], 0);
        assert!(app::data::valid_db(&s["db"]));
    }
    #[test]
    fn pack_round_trip_quiz_and_reject_duplicate_answers() {
        let mut s = app::initial("");
        app::navigate(&mut s, "share.memes");
        update(&mut s, "share.memes.new", "");
        for (i, t) in ["Oui", "Non", "Peut-être", " oui"].iter().enumerate() {
            update(&mut s, &format!("share.memes.text{i}"), t);
        }
        update(&mut s, "share.memes.save", "");
        assert!(list(&s["db"]["levels"]).is_empty());
        update(&mut s, "share.memes.text3", "Jamais");
        update(&mut s, "share.memes.save", "");
        update(&mut s, "share.memes.export", "");
        let req: Value = serde_json::from_str(text(&s["effect"]["arg"])).unwrap();
        event(&mut s, "extra_pack", text(&req["data"]));
        assert_eq!(list(&s["db"]["levels"]).len(), 1);
        update(&mut s, "share.memes.merge", "");
        assert_eq!(list(&s["db"]["levels"]).len(), 2);
        update(&mut s, "share.memes.play", "");
        assert_eq!(list(&screen(&s)["items"]).len(), 5);
        update(&mut s, "share.memes.answer", "0");
        update(&mut s, "share.memes.answer", "1");
        assert_eq!(s["pack"]["answer"], 0);
        assert!(screen(&s)["scene"]["avatar"].is_object());
    }
}
