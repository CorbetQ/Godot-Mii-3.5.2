//! Each shot uses three seconds of the same normalized pose sampler used by
//! Animations. Film references remain local indices; only pixels are exported.
use super::*;

const GESTURES: [&str; 24] = [
    "Coucou",
    "Clin d’œil",
    "Éclat de rire",
    "Surprise",
    "Bravo",
    "Danse",
    "Victoire",
    "Merci",
    "Oui",
    "Non",
    "Marche",
    "Sommeil",
    "Grand bond",
    "Effort",
    "Soupir",
    "Ta-da !",
    "Défilé",
    "Coup de cœur",
    "Curiosité",
    "Atchoum",
    "Timidité",
    "Disco",
    "Héros",
    "Youpi !",
];

fn gesture(id: usize) -> Value {
    let mut a = pose::REST;
    let mut b = pose::REST;
    match id {
        0 => return pose::preset(1),
        1 => {
            a[5] = 100;
            a[4] = 9;
            a[8] = 22;
        }
        2 => {
            a[8] = 22;
            a[5] = 100;
            a[6] = 100;
            a[13] = -15;
            b[13] = 18;
            b[8] = 22;
        }
        3 => return pose::preset(5),
        4 => {
            a[0] = 42;
            a[1] = 42;
            a[15] = 55;
            a[16] = 55;
            b = a;
            b[32] = -80;
            b[33] = -80;
        }
        5 => return pose::preset(3),
        6 => return pose::preset(2),
        7 => return pose::preset(4),
        8 => {
            a[13] = 18;
            b[13] = -12;
        }
        9 => {
            a[14] = 42;
            b[14] = -42;
        }
        10 | 16 => {
            a[17] = 28;
            a[18] = -26;
            a[15] = -24;
            a[16] = 26;
            a[21] = 12;
            a[31] = 4;
            b = pose::mirror(a);
        }
        11 => {
            a[5] = 100;
            a[6] = 100;
            a[4] = -16;
            a[13] = 10;
            b = a;
            b[13] = 19;
        }
        12 => {
            a[31] = 54;
            a[0] = 123;
            a[1] = 125;
            a[2] = 16;
            a[3] = 16;
            b[34] = 65;
            b[35] = -65;
        }
        13 => {
            a[0] = 75;
            a[1] = 75;
            a[32] = 106;
            a[33] = 106;
            a[8] = 2;
            b = a;
            b[19] = 10;
            b[4] = -12;
        }
        14 => {
            a[13] = 21;
            a[8] = 2;
            a[9] = 145;
            b[5] = 100;
            b[6] = 100;
        }
        15 => {
            a[0] = 125;
            a[1] = 68;
            a[3] = 34;
            a[4] = 16;
            a[8] = 22;
            b = a;
        }
        17 => {
            a[0] = 25;
            a[1] = 25;
            a[15] = 55;
            a[16] = 55;
            a[32] = -50;
            a[33] = -50;
            a[4] = 8;
            a[8] = 22;
            b = a;
            b[4] = -8;
        }
        18 => {
            a[4] = 21;
            a[13] = -10;
            a[14] = 17;
            a[8] = 2;
            b = pose::mirror(a);
        }
        19 => {
            a[8] = 2;
            a[20] = -16;
            a[13] = -20;
            b[5] = 100;
            b[6] = 100;
            b[20] = 28;
            b[13] = 25;
        }
        20 => {
            a[14] = -24;
            a[13] = 12;
            a[4] = 8;
            a[2] = -5;
            b = pose::mirror(a);
        }
        21 => {
            a[0] = 132;
            a[1] = 60;
            a[4] = -13;
            a[21] = -18;
            a[3] = 21;
            b = pose::mirror(a);
        }
        22 => {
            a[0] = 140;
            a[15] = 31;
            a[1] = 32;
            a[33] = -57;
            a[2] = 16;
            a[3] = 16;
            a[13] = -8;
            b = a;
        }
        _ => {
            a[0] = 126;
            a[1] = 126;
            a[31] = 21;
            a[8] = 22;
            b = a;
            b[0] = 75;
            b[1] = 75;
            b[31] = 0;
        }
    }
    pose::track(
        GESTURES[id],
        3,
        &[
            (0, pose::REST),
            (220, a),
            (420, b),
            (630, a),
            (830, b),
            (1000, pose::REST),
        ],
    )
}
fn actor_id(s: &Value, v: &Value) -> Option<usize> {
    let id = num(v, -1) as usize;
    people(s).get(id).filter(|p| active(p)).map(|_| id)
}
fn project(s: &Value) -> Value {
    if s["film"]["work"].is_object() {
        return s["film"]["work"].clone();
    }
    json!({"title":"Mon film","host":selected(s).map_or(-1,|i|i as i64),"guest":-1,"cuts":[
        {"clip":0,"reply":17,"camera":0,"set_id":1,"text":"Bonjour !"},
        {"clip":5,"reply":21,"camera":1,"set_id":2,"text":""},
        {"clip":6,"reply":23,"camera":2,"set_id":0,"text":"Fin"}
    ]})
}
fn valid(p: &Value) -> bool {
    p["title"].is_string()
        && p["cuts"].as_array().is_some_and(|cuts| {
            cuts.len() == 3
                && cuts.iter().all(|c| {
                    c["text"].is_string()
                        && [("clip", 24), ("reply", 24), ("camera", 3), ("set_id", 5)]
                            .iter()
                            .all(|&(key, max)| (0..max).contains(&num(&c[key], -1)))
                        && ["clip_track", "reply_track"]
                            .iter()
                            .all(|k| c.get(k).is_none_or(pose::valid))
                })
        })
}
fn take(cut: &Value, role: &str) -> Value {
    let file = &cut[format!("{role}_track")];
    let mut t = if pose::valid(file) {
        file.clone()
    } else {
        gesture(idx(&cut[role]).min(23))
    };
    t["duration"] = json!(3);
    t["loop"] = json!(false);
    t
}
fn shot(s: &Value, p: &Value, at: usize, playing: bool) -> Value {
    let cut = &p["cuts"][at];
    let bg = idx(&cut["set_id"]).min(4);
    let mut actor = actor_id(s, &p["host"])
        .map(|i| people(s)[i].clone())
        .unwrap_or_else(|| person(s));
    let mut track = take(cut, "clip");
    if let Some(i) = actor_id(s, &p["guest"]).filter(|&i| Some(i) != actor_id(s, &p["host"])) {
        actor["guests"] = json!([people(s)[i]]);
        track["guest"] = take(cut, "reply");
    }
    let mut scene = json!({"avatar":actor,"height":248,"light":(["day","day","sunset","studio","night"][bg]),
                    "background":format!("art/set{bg}.webp"),"backdrop":true,"caption":cut["text"],
                    "shot":at,"quality":idx(&s["db"]["settings"]["quality"]).min(2)});
    if playing {
        scene["track"] = track;
        scene["camera"] = cut["camera"].clone();
    } else {
        super::pose(&mut scene["avatar"], &track, 0.68);
    }
    scene
}

const CAST_PAGE: usize = 8;

pub(super) fn screen(s: &Value) -> Value {
    let p = project(s);
    let at = idx(&s["film"]["at"]).min(2);
    let playing = s["film"]["playing"] == true;
    let cut = &p["cuts"][at];
    let mut page = json!({"title":"Cinéma","subtitle":format!("{}   ·   Plan {} / 3",label(&p["title"]),at+1),"scene":shot(s,&p,at,playing)});
    if playing {
        page["items"] = json!([cta("Arrêter", "create.film.stop", "", "center")]);
        page["delay_ms"] = json!(3000);
        return page;
    }
    let host = actor_id(s, &p["host"]);
    let guest = actor_id(s, &p["guest"]);
    let mut items = vec![
        tabs("create.film.at", &["0–3 s", "3–6 s", "6–9 s"], at),
        row([
            cta("Lire", "create.film.play", "", "photo"),
            btn("MP4", "create.film.export", "mp4"),
            btn("GIF", "create.film.export", "gif"),
        ]),
        json!({"type":"input","label":"Sous-titre du plan","value":cut["text"],"action":"create.film.caption"}),
        tabs(
            "create.film.set_id",
            &["Plage", "Parc", "Ville", "Studio", "Espace"],
            idx(&cut["set_id"]),
        ),
        tabs(
            "create.film.camera",
            &["Fixe", "Travelling", "Zoom"],
            idx(&cut["camera"]),
        ),
    ];
    if host.is_none() {
        items.push(text(
            "Enregistre un Mii pour conserver un projet dans la bibliothèque.",
        ));
        items.push(go("Choisir un Mii", "library", "library", "Premier rôle"));
    }
    for (role, key, id, title) in [
        ("clip", "host", host, "Premier rôle"),
        ("reply", "guest", guest, "Second rôle"),
    ] {
        let other = if key == "host" { guest } else { host };
        let eligible: Vec<_> = people(s)
            .iter()
            .enumerate()
            .filter(|(i, d)| active(d) && Some(*i) != other)
            .collect();
        let pages = eligible.len().div_ceil(CAST_PAGE).max(1);
        let current = eligible
            .iter()
            .position(|(i, _)| Some(*i) == id)
            .unwrap_or(0)
            / CAST_PAGE;
        let page = s["film"]["pages"][key]
            .as_u64()
            .map_or(current, |n| n as usize)
            .min(pages - 1);
        if let Some(i) = id {
            items.push(section(format!(
                "{title}   ·   {}",
                label(&people(s)[i]["name"])
            )));
        } else {
            items.push(section(title));
        }
        if pages > 1 {
            let action = format!("create.film.page.{key}");
            items.push(row([
                btn("‹", &action, (page + pages - 1) % pages),
                btn(&format!("{} / {pages}", page + 1), &action, current),
                btn("›", &action, (page + 1) % pages),
            ]));
        }
        let mut choices = Vec::new();
        if key == "guest" {
            let mut none = btn("Sans invité", "create.film.guest", "-1");
            none["selected"] = json!(id.is_none());
            choices.push(none);
        }
        for (i, d) in eligible.into_iter().skip(page * CAST_PAGE).take(CAST_PAGE) {
            let mut b = btn(label(&d["name"]), &format!("create.film.{key}"), i);
            b["selected"] = json!(id == Some(i));
            choices.push(b);
        }
        if !choices.is_empty() {
            items.push(json!({"type":"tabs","items":choices}));
        }
        if key == "guest" && id.is_none() {
            continue;
        }
        let track = &cut[format!("{role}_track")];
        let mut gestures = tabs(
            &format!("create.film.{role}"),
            &GESTURES,
            if track.is_object() {
                usize::MAX
            } else {
                idx(&cut[role])
            },
        );
        if let Some(saved) = s["db"]["sequences"].as_array() {
            for (i, file) in saved.iter().take(6).enumerate() {
                if pose::valid(file) {
                    let mut b = btn(label(&file["name"]), &format!("create.film.{role}"), 24 + i);
                    b["selected"] = json!(track == file);
                    gestures["items"].as_array_mut().unwrap().insert(0, b);
                }
            }
        }
        items.push(gestures);
    }
    items.push(section("Mes projets"));
    items.push(
        json!({"type":"input","label":"Titre","value":p["title"],"action":"create.film.name"}),
    );
    for i in 0..3 {
        let file = &s["db"]["films"][i];
        let save = btn(&format!("Enregistrer · {}", i + 1), "create.film.save", i);
        if num(&s["film"]["replace"], -1) == i as i32 {
            items.push(text(format!("Remplacer « {} » ?", label(&file["title"]))));
            items.push(row([
                btn("Annuler", "create.film.cancel", ""),
                cta("Remplacer", "create.film.replace", i, "file"),
            ]));
        } else if file["title"].is_string() {
            items.push(row([
                save,
                btn(
                    &format!("Ouvrir {}", label(&file["title"])),
                    "create.film.load",
                    i,
                ),
            ]));
        } else {
            items.push(save);
        }
    }
    items.push(text(
        "Le film dure 9 secondes. Le MP4 et le GIF sont exportés sans piste audio.",
    ));
    page["items"] = json!(items);
    page
}

pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    if s["route"] != "create.cinema" {
        return;
    }
    let mut p = project(s);
    let at = idx(&s["film"]["at"]).min(2);
    let value = arg_index(arg).unwrap_or(usize::MAX);
    if key != "replace" {
        s["film"]["replace"] = Value::Null;
    }
    match key {
        "tick" if s["film"]["playing"] == true => {
            if at == 2 {
                s["film"]["playing"] = json!(false);
            } else {
                s["film"]["at"] = json!(at + 1);
            }
        }
        "play" => {
            s["film"]["playing"] = json!(true);
            s["film"]["at"] = json!(0);
        }
        "stop" => s["film"]["playing"] = json!(false),
        "at" if value < 3 => s["film"]["at"] = json!(value),
        "name" if !arg.trim().is_empty() => {
            p["title"] = json!(arg.trim().chars().take(24).collect::<String>())
        }
        "caption" => p["cuts"][at]["text"] = json!(arg.trim().chars().take(30).collect::<String>()),
        "camera" if value < 3 => p["cuts"][at]["camera"] = json!(value),
        "set_id" if value < 5 => p["cuts"][at]["set_id"] = json!(value),
        "page.host" | "page.guest" if value < people(s).len() => {
            s["film"]["pages"][&key[5..]] = json!(value);
        }
        "guest" if arg == "-1" => {
            p["guest"] = json!(-1);
            s["film"]["pages"] = Value::Null;
        }
        "guest" | "host" if people(s).get(value).is_some_and(active) => {
            if num(&p[if key == "host" { "guest" } else { "host" }], -1) == value as i32 {
                return;
            }
            p[key] = json!(value);
            s["film"]["pages"] = Value::Null;
        }
        "clip" | "reply" if value < 30 => {
            let file = format!("{key}_track");
            if value >= 24 {
                let track = &s["db"]["sequences"][value - 24];
                if pose::valid(track) {
                    p["cuts"][at][file] = track.clone();
                }
            } else {
                p["cuts"][at][key] = json!(value);
                p["cuts"][at].as_object_mut().unwrap().remove(&file);
            }
        }
        "load" if value < 3 => {
            let other = &s["db"]["films"][value];
            if !valid(other) {
                return notify(s, "Ce projet est incomplet.");
            }
            if actor_id(s, &other["host"]).is_none()
                || (num(&other["guest"], -1) != -1 && actor_id(s, &other["guest"]).is_none())
            {
                return notify(s, "Restaure d’abord les acteurs depuis la corbeille.");
            }
            p = other.clone();
            s["film"]["pages"] = Value::Null;
            s["film"]["at"] = json!(0);
        }
        "save" | "replace" if value < 3 => {
            if actor_id(s, &p["host"]).is_none() {
                return notify(s, "Choisis un premier rôle.");
            }
            if s["db"]["films"][value]["title"].is_string() {
                if key == "save" {
                    s["film"]["replace"] = json!(value);
                    return;
                }
                if num(&s["film"]["replace"], -1) != value as i32 {
                    return;
                }
            }
            if !s["db"]["films"].is_array() {
                s["db"]["films"] = json!([]);
            }
            let slots = s["db"]["films"].as_array_mut().unwrap();
            while slots.len() < 3 {
                slots.push(json!({}));
            }
            slots[value] = p.clone();
            s["film"]["replace"] = Value::Null;
            saved(s);
            notify(s, "Projet enregistré.");
        }
        "export" if matches!(arg, "gif" | "mp4") => {
            let shots = (0..3).map(|k| shot(s, &p, k, true)).collect::<Vec<_>>();
            s["effect"] = json!({"action":"native.film","arg":json!({"shots":shots,"format":arg}).to_string()});
        }
        _ => {}
    }
    s["film"]["work"] = p;
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn casting_reaches_every_active_index_and_restores_selected_page() {
        let mut s = super::super::tests::roster(77);
        s["route"] = json!("create.cinema");
        s["db"]["people"][35]["trash"] = json!(true);
        let ids = |s: &Value, role: &str| {
            let action = format!("create.film.{role}");
            let page = screen(s);
            page["items"]
                .as_array()
                .unwrap()
                .iter()
                .filter_map(|row| row["items"].as_array())
                .flatten()
                .filter(|b| b["action"] == action)
                .filter_map(|b| arg_index(label(&b["arg"])))
                .collect::<Vec<_>>()
        };
        let mut seen = Vec::new();
        for n in 0..10 {
            update(&mut s, "page.guest", &n.to_string());
            let batch = ids(&s, "guest");
            assert!(batch.len() <= CAST_PAGE);
            seen.extend(batch);
        }
        assert_eq!(seen, (1..77).filter(|i| *i != 35).collect::<Vec<_>>());
        update(&mut s, "guest", "76");
        update(&mut s, "page.host", "9");
        assert!(ids(&s, "host").contains(&75));
        assert!(!ids(&s, "host").contains(&76));
        update(&mut s, "host", "75");
        update(&mut s, "save", "0");
        update(&mut s, "page.host", "0");
        update(&mut s, "load", "0");
        assert!(ids(&s, "host").contains(&75));
        assert!(ids(&s, "guest").contains(&76));
    }
    #[test]
    fn projects_preserve_cast_timelines_and_cuts() {
        for n in 0..24 {
            assert!(pose::valid(&gesture(n)));
        }
        let mut s = super::super::tests::roster(2);
        s["route"] = json!("create.cinema");
        update(&mut s, "guest", "1");
        update(&mut s, "caption", "Bonjour");
        update(&mut s, "save", "0");
        update(&mut s, "caption", "Modifié");
        update(&mut s, "load", "0");
        update(&mut s, "play", "");
        for at in 0..3 {
            let page = screen(&s);
            assert_eq!(page["scene"]["shot"], at);
            assert_eq!(page["delay_ms"], 3000);
            assert!(pose::valid(&page["scene"]["track"]["guest"]));
            update(&mut s, "tick", "");
        }
        assert!(screen(&s)["delay_ms"].is_null());
        update(&mut s, "export", "gif");
        let job = serde_json::from_str::<Value>(s["effect"]["arg"].as_str().unwrap()).unwrap();
        assert_eq!(job["shots"][0]["caption"], "Bonjour");
        assert_eq!(job["shots"].as_array().unwrap().len(), 3);
    }
}
