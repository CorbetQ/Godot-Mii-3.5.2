//! Each shot uses three seconds of the same normalized pose sampler used by
//! Animations. Project slots hold only actor references, cuts and pose data.
//! The optional soundtrack stays on the device until explicit MP4 export.
use super::*;

pub(super) const GESTURES: [&str; 24] = [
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

pub(super) fn gesture(id: usize) -> Value {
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

const FPS: usize = 15;
const HZ: usize = 44_100;
const SHOT_SECONDS: usize = 3;

fn single(s: &Value) -> bool {
    s["film"]["single"].is_object()
}
fn duration(s: &Value) -> usize {
    if single(s) {
        idx(&s["film"]["single"]["duration"]).clamp(1, 12)
    } else {
        3 * SHOT_SECONDS
    }
}
fn audio_metadata(s: &Value, at: usize) -> Option<Value> {
    let a = &s["film"]["audio"];
    a["source"].as_u64().map(|source| {
        json!({
            "source":source, "id":s["film"]["play_id"], "shot":at,
            "duration":duration(s), "gain":a["gain"]
        })
    })
}

fn receive(s: &mut Value, arg: &str) {
    // The Android import worker sends frame amplitudes, never PCM, file names or URIs.
    let Ok(data) = serde_json::from_str::<Value>(arg) else {
        return notify(s, "Piste audio illisible.");
    };
    let samples = idx(&data["samples"]);
    if !matches!(data["source"].as_u64(), Some(1..))
        || !(1..=12 * HZ).contains(&samples)
        || !data["levels"].as_array().is_some_and(|levels| {
            levels.len() == samples.div_ceil(HZ / FPS)
                && levels.iter().all(|v| matches!(v.as_u64(), Some(0..=100)))
        })
    {
        return notify(s, "Piste audio invalide.");
    }
    let voice = data["voice"] == true;
    s["film"]["audio"] = json!({
        "source":data["source"],"samples":samples,"levels":data["levels"],
        "gain":100,"speaker":if voice {1} else {0},
    });
    s["film"]["mixer"] = json!(true);
    notify(
        s,
        if voice {
            "Voix ajoutée au montage."
        } else {
            "Piste ajoutée au montage."
        },
    );
}

// Applied after both roles have received their gesture tracks. Only the two
// mouth channels are overridden, and only while a syllable is audible.
pub(super) fn speak(avatar: &mut Value, track: &Value, elapsed: f32) {
    let Some(levels) = track["levels"].as_array() else {
        return;
    };
    let frame = (elapsed.max(0.) * FPS as f32 + 0.0001).floor() as usize;
    let level = levels.get(frame).and_then(Value::as_u64).unwrap_or(0);
    if level < 4 {
        return;
    }
    let actor = match track["speaker"].as_u64() {
        Some(1) => avatar,
        Some(2) if avatar["guests"][0].is_object() => &mut avatar["guests"][0],
        _ => return,
    };
    if let Some(channels) = actor["channels"].as_array_mut().filter(|v| v.len() >= 10) {
        channels[8] = json!(2);
        channels[9] = json!(38 + level.min(100) * 125 / 100);
    }
}

fn add_sound(s: &Value, track: &mut Value, at: usize) {
    let audio = &s["film"]["audio"];
    let role = idx(&audio["speaker"]);
    if role == 0 || (role == 2 && !track["guest"].is_object()) {
        return;
    }
    if let Some(levels) = audio["levels"].as_array() {
        let start = at * SHOT_SECONDS * FPS;
        let end = (start + idx(&track["duration"]) * FPS).min(levels.len());
        if start < end {
            track["levels"] = json!(&levels[start..end]);
            track["speaker"] = json!(role);
        }
    }
}

fn tracks(s: &Value, p: &Value, items: &mut Vec<Value>) {
    let audio = &s["film"]["audio"];
    let has_audio = audio["source"].is_number();
    let seconds = duration(s);
    if s["film"]["mixer"] != true {
        let summary = if has_audio {
            "Son et synchronisation"
        } else {
            "Ajouter une voix ou un son"
        };
        items.push(btn(summary, "create.film.mixer", "1"));
        return;
    }
    items.push(section("Piste audio du montage"));
    items.push(row([
        btn("Importer", "native.film.pick", "audio"),
        btn("Dictaphone", "native.film.pick", "voice"),
    ]));
    if has_audio {
        let length = idx(&audio["samples"]).min(seconds * HZ) as f32 / HZ as f32;
        items.push(text(
            format!("Extrait de {:.1} s sur {seconds} s", length).replace('.', ","),
        ));
        items.push(slider(
            "Volume (%)",
            "create.film.gain",
            num(&audio["gain"], 100),
            0,
            150,
        ));
        items.push(section("Synchroniser la bouche"));
        let mut roles = vec!["Personne"];
        roles.push(
            actor_id(s, &p["host"]).map_or("Premier rôle", |id| label(&people(s)[id]["name"])),
        );
        if let Some(id) = actor_id(s, &p["guest"]) {
            roles.push(label(&people(s)[id]["name"]));
        }
        items.push(tabs("create.film.speaker", &roles, idx(&audio["speaker"])));
        items.push(btn("Retirer la piste", "create.film.remove", ""));
    }
    items.push(text(format!("Seules les {seconds} premières secondes sont utilisées. Le MP4 inclut la piste. Le GIF reste muet. La piste est retirée à la sortie et ne fait pas partie des projets enregistrés.")));
    items.push(btn("Retour au montage", "create.film.mixer", "0"));
}

pub(super) fn back(s: &mut Value) -> bool {
    if s["film"]["playing"] == true {
        s["film"]["playing"] = json!(false);
        true
    } else if s["film"]["mixer"] == true {
        s["film"]["mixer"] = json!(false);
        true
    } else {
        s["film"]["audio"] = Value::Null;
        s["film"]["single"] = Value::Null;
        s["film"]["at"] = json!(0);
        false
    }
}

pub(super) fn from_animation(s: &mut Value, track: Value) {
    s["film"]["single"] = track;
    s["film"]["at"] = json!(0);
    s["film"]["mixer"] = json!(false);
    s["film"]["playing"] = json!(false);
    s["playing"] = json!(false);
    app::navigate(s, "create.cinema");
}

// A visit from the square should never overwrite the editor's unfinished movie.
pub(super) fn duo(s: &mut Value, host: usize, guest: usize) {
    if host == guest
        || !people(s).get(host).is_some_and(active)
        || !people(s).get(guest).is_some_and(active)
    {
        return;
    }
    let mut movie = default_project(s);
    movie["host"] = json!(host);
    movie["guest"] = json!(guest);
    s["film"]["duo"] = movie;
    s["film"]["at"] = json!(0);
    s["film"]["query"] = Value::Null;
    s["film"]["pages"] = Value::Null;
    app::navigate(s, "create.cinema");
}
fn actor_id(s: &Value, v: &Value) -> Option<usize> {
    let id = num(v, -1) as usize;
    people(s).get(id).filter(|p| active(p)).map(|_| id)
}
fn project(s: &Value) -> Value {
    if single(s) {
        return json!({"title":s["film"]["single"]["name"],"host":selected(s).map_or(-1,|i|i as i64),
            "guest":-1,"cuts":[{"text":"","camera":0,"set_id":num(&s["film"]["single_set"],1)}]});
    }
    for key in ["duo", "work"] {
        if s["film"][key].is_object() {
            return s["film"][key].clone();
        }
    }
    default_project(s)
}
fn default_project(s: &Value) -> Value {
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
    let mut track = if single(s) {
        s["film"]["single"].clone()
    } else {
        take(cut, "clip")
    };
    track["loop"] = json!(false);
    if let Some(i) = actor_id(s, &p["guest"]).filter(|&i| Some(i) != actor_id(s, &p["host"])) {
        actor["guests"] = json!([people(s)[i]]);
        track["guest"] = take(cut, "reply");
    }
    add_sound(s, &mut track, at);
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
    let at = if single(s) {
        0
    } else {
        idx(&s["film"]["at"]).min(2)
    };
    let playing = s["film"]["playing"] == true;
    let cut = &p["cuts"][at];
    let subtitle = if single(s) {
        format!("{} · {} s", label(&p["title"]), duration(s))
    } else {
        format!("{} · Plan {} / 3", label(&p["title"]), at + 1)
    };
    let mut page = json!({"title":"Cinéma","subtitle":subtitle,"scene":shot(s,&p,at,playing)});
    if playing {
        page["items"] = json!([cta("Arrêter", "create.film.stop", "", "center")]);
        if let Some(audio) = audio_metadata(s, at) {
            page["film_audio"] = audio;
        }
        page["delay_ms"] = json!(idx(&page["scene"]["track"]["duration"]) * 1000);
        return page;
    }
    let host = actor_id(s, &p["host"]);
    let guest = actor_id(s, &p["guest"]);
    let mut items = vec![row([
        cta("Lire", "create.film.play", "", "photo"),
        btn("MP4", "create.film.export", "mp4"),
        btn("GIF", "create.film.export", "gif"),
    ])];
    tracks(s, &p, &mut items);
    if s["film"]["mixer"] == true {
        page["items"] = json!(items);
        return page;
    }
    let sets = tabs(
        "create.film.set_id",
        &["Plage", "Parc", "Ville", "Studio", "Espace"],
        idx(&cut["set_id"]),
    );
    if single(s) {
        items.push(section("Décor de l’animation"));
        items.push(sets);
        items.push(btn("Retour aux poses", "back", ""));
        page["items"] = json!(items);
        return page;
    }
    items.extend([
        tabs("create.film.at", &["0–3 s", "3–6 s", "6–9 s"], at),
        json!({"type":"input","label":"Sous-titre du plan","value":cut["text"],"action":"create.film.caption"}),
        sets,
        tabs("create.film.camera", &["Fixe", "Travelling", "Zoom"], idx(&cut["camera"])),
    ]);
    if host.is_none() {
        items.push(text(
            "Enregistre un Mii pour conserver un projet dans la bibliothèque.",
        ));
        items.push(go("Choisir un Mii", "library", "library", "Premier rôle"));
    }
    let query = label(&s["film"]["query"]).to_lowercase();
    if people(s).len() > CAST_PAGE || !query.is_empty() {
        items.push(json!({"type":"input","label":"Rechercher un acteur","action":"create.film.query","value":query}));
        if !query.is_empty() {
            items.push(btn("Tous les acteurs", "create.film.query", ""));
        }
    }
    for (role, key, id, title) in [
        ("clip", "host", host, "Premier rôle"),
        ("reply", "guest", guest, "Second rôle"),
    ] {
        let other = if key == "host" { guest } else { host };
        let eligible: Vec<_> = people(s)
            .iter()
            .enumerate()
            .filter(|(i, d)| {
                active(d)
                    && Some(*i) != other
                    && (query.is_empty() || label(&d["name"]).to_lowercase().contains(&query))
            })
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
        let draft = &s["db"]["pose_work"];
        if pose::valid(draft) {
            let mut b = btn("Brouillon", &format!("create.film.{role}"), 30);
            b["selected"] = json!(track == draft);
            gestures["items"].as_array_mut().unwrap().insert(0, b);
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
        if num(&s["film"]["erase"], -1) == i as i32 {
            items.push(text(format!(
                "Supprimer le projet « {} » ?",
                label(&file["title"])
            )));
            items.push(row([
                btn("Annuler", "create.film.cancel", ""),
                cta("Supprimer", "create.film.erase_ok", i, "file"),
            ]));
        } else if num(&s["film"]["replace"], -1) == i as i32 {
            items.push(text(format!("Remplacer « {} » ?", label(&file["title"]))));
            items.push(row([
                btn("Annuler", "create.film.cancel", ""),
                cta("Remplacer", "create.film.replace", i, "file"),
            ]));
        } else if file["title"].is_string() {
            items.push(btn(
                &format!("Ouvrir {}", label(&file["title"])),
                "create.film.load",
                i,
            ));
            items.push(row([save, btn("Supprimer", "create.film.erase", i)]));
        } else {
            items.push(save);
        }
    }
    items.push(text(
        "Le film dure 9 secondes. Seul le MP4 conserve le son ajouté au montage.",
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
    if key != "erase_ok" {
        s["film"]["erase"] = Value::Null;
    }
    match key {
        "tick" if s["film"]["playing"] == true => {
            if single(s) || at == 2 {
                s["film"]["playing"] = json!(false);
                if let (Some(a), Some(b)) = (actor_id(s, &p["host"]), actor_id(s, &p["guest"])) {
                    life::meet_pair(s, life::day(), 5, a, b);
                }
            } else {
                s["film"]["at"] = json!(at + 1);
            }
        }
        "audio" => return receive(s, arg),
        "remove" => {
            s["film"]["audio"] = Value::Null;
            s["effect"] = json!({"action":"native.film.clear","arg":""});
        }
        "mixer" => s["film"]["mixer"] = json!(arg == "1"),
        "gain" if value <= 150 && s["film"]["audio"].is_object() => {
            s["film"]["audio"]["gain"] = json!(value);
        }
        "speaker"
            if s["film"]["audio"].is_object()
                && (value < 2 || value == 2 && actor_id(s, &p["guest"]).is_some()) =>
        {
            s["film"]["audio"]["speaker"] = json!(value);
        }
        "query" => {
            s["film"]["query"] = json!(arg.trim().chars().take(24).collect::<String>());
            s["film"]["pages"] = Value::Null;
        }
        "play" => {
            let id = num(&s["film"]["play_id"], 0).wrapping_add(1);
            s["film"]["play_id"] = json!(id);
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
        "set_id" if single(s) && value < 5 => s["film"]["single_set"] = json!(value),
        "set_id" if value < 5 => p["cuts"][at]["set_id"] = json!(value),
        "page.host" | "page.guest" if value < people(s).len() => {
            s["film"]["pages"][&key[5..]] = json!(value);
        }
        "guest" if arg == "-1" => {
            p["guest"] = json!(-1);
            if s["film"]["audio"]["speaker"] == 2 {
                s["film"]["audio"]["speaker"] = json!(0);
            }
            s["film"]["pages"] = Value::Null;
        }
        "guest" | "host" if people(s).get(value).is_some_and(active) => {
            if num(&p[if key == "host" { "guest" } else { "host" }], -1) == value as i32 {
                return;
            }
            p[key] = json!(value);
            s["film"]["pages"] = Value::Null;
        }
        "clip" | "reply" if value <= 30 => {
            let file = format!("{key}_track");
            if value >= 24 {
                let track = if value == 30 {
                    &s["db"]["pose_work"]
                } else {
                    &s["db"]["sequences"][value - 24]
                };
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
            s["film"]["query"] = Value::Null;
            if s["film"]["audio"].is_object() {
                s["film"]["audio"] = Value::Null;
                s["effect"] = json!({"action":"native.film.clear","arg":""});
            }
            s["film"]["pages"] = Value::Null;
            s["film"]["at"] = json!(0);
        }
        "erase" if value < 3 && s["db"]["films"][value]["title"].is_string() => {
            s["film"]["erase"] = json!(value);
        }
        "erase_ok" if value < 3 && s["film"]["erase"] == value => {
            s["db"]["films"][value] = json!({});
            s["film"]["erase"] = Value::Null;
            saved(s);
            notify(s, "Projet supprimé.");
        }
        "save" | "replace" if value < 3 && !single(s) => {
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
            let count = if single(s) { 1 } else { 3 };
            let shots = (0..count).map(|k| shot(s, &p, k, true)).collect::<Vec<_>>();
            let mut job = json!({"shots":shots,"format":arg});
            if arg == "mp4" {
                if let Some(meta) = audio_metadata(s, 0) {
                    job["film_audio"] = meta;
                }
            }
            s["effect"] = json!({"action":"native.film","arg":job.to_string()});
        }
        _ => {}
    }
    if !single(s) {
        let key = if s["film"]["duo"].is_object() {
            "duo"
        } else {
            "work"
        };
        s["film"][key] = p;
    }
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

    fn sample() -> String {
        let mut levels = vec![0; 135];
        levels[45] = 100;
        levels[91] = 60;
        json!({"samples":9*HZ,"source":23,"levels":levels,"voice":true}).to_string()
    }
    fn export(s: &mut Value, kind: &str) -> Value {
        update(s, "export", kind);
        serde_json::from_str(s["effect"]["arg"].as_str().unwrap()).unwrap()
    }

    #[test]
    fn one_soundtrack_across_cuts_and_lips_follow_the_selected_actor() {
        let mut s = super::super::tests::roster(3);
        s["route"] = json!("create.cinema");
        update(&mut s, "host", "2");
        update(&mut s, "guest", "1");
        update(&mut s, "audio", &sample());
        assert_eq!(s["film"]["audio"]["speaker"], 1);
        update(&mut s, "speaker", "2");
        update(&mut s, "gain", "55");
        update(&mut s, "play", "");
        let first = screen(&s);
        assert_eq!(first["film_audio"]["source"], 23);
        assert_eq!(first["film_audio"]["gain"], 55);
        assert_eq!(first["film_audio"]["duration"], 9);
        assert_eq!(first["scene"]["track"]["levels"][0], 0);
        update(&mut s, "tick", "");
        let second = screen(&s);
        assert_eq!(first["film_audio"]["id"], second["film_audio"]["id"]);
        assert_eq!(second["scene"]["track"]["levels"][0], 100);
        let mut cast = second["scene"]["avatar"].clone();
        super::super::pose(&mut cast, &second["scene"]["track"], 0.);
        assert_ne!(cast["channels"][9], 163);
        assert_eq!(cast["guests"][0]["channels"][8], 2);
        assert_eq!(cast["guests"][0]["channels"][9], 163);
        super::super::pose(&mut cast, &second["scene"]["track"], 1. / 15.);
        assert_ne!(cast["guests"][0]["channels"][9], 163);
        update(&mut s, "tick", "");
        assert_eq!(screen(&s)["scene"]["track"]["levels"][1], 60);
        update(&mut s, "tick", "");
        assert_eq!(s["db"]["moments"][0][1], 2);
        assert_eq!(s["db"]["moments"][0][2], 1);
        assert!(screen(&s)["film_audio"].is_null());
        update(&mut s, "play", "");
        assert_ne!(first["film_audio"]["id"], screen(&s)["film_audio"]["id"]);
        assert!(back(&mut s));
        assert!(back(&mut s));
        let mp4 = export(&mut s, "mp4");
        assert_eq!(mp4["film_audio"]["source"], 23);
        assert_eq!(mp4["shots"][2]["track"]["levels"][1], 60);
        let gif = export(&mut s, "gif");
        assert!(gif["film_audio"].is_null());
        assert_eq!(gif["shots"], mp4["shots"]);
        update(&mut s, "save", "0");
        assert!(valid(&s["db"]["films"][0]));
        assert!(!s["db"]["films"].to_string().contains("levels"));
        update(&mut s, "remove", "");
        assert!(export(&mut s, "mp4")["film_audio"].is_null());
        update(
            &mut s,
            "audio",
            r#"{"source":5,"samples":1,"levels":[120]}"#,
        );
        assert!(s["film"]["audio"].is_null());
    }

    #[test]
    fn dubbed_animation_keeps_duration_and_leaves_existing_project_alone() {
        let mut s = super::super::tests::roster(2);
        s["route"] = json!("create.cinema");
        update(&mut s, "caption", "Film");
        let project = s["film"]["work"].clone();
        let mut track = gesture(5);
        track["duration"] = json!(5);
        s["route"] = json!("animation");
        from_animation(&mut s, track);
        update(&mut s, "set_id", "3");
        update(&mut s, "audio", &sample());
        update(&mut s, "play", "");
        let page = screen(&s);
        assert_eq!(page["delay_ms"], 5000);
        assert_eq!(page["scene"]["background"], "art/set3.webp");
        assert_eq!(page["film_audio"]["duration"], 5);
        assert_eq!(
            page["scene"]["track"]["levels"].as_array().unwrap().len(),
            5 * FPS
        );
        update(&mut s, "tick", "");
        assert!(screen(&s)["film_audio"].is_null());
        let mp4 = export(&mut s, "mp4");
        assert_eq!(mp4["shots"].as_array().unwrap().len(), 1);
        assert_eq!(mp4["film_audio"]["duration"], 5);
        assert_eq!(s["film"]["work"], project);
        assert!(back(&mut s));
        assert!(!back(&mut s));
        assert!(s["film"]["audio"].is_null());
        assert!(s["film"]["single"].is_null());
    }

    #[test]
    fn draft_track_is_copied_and_erase_needs_confirmation() {
        let mut s = super::super::tests::roster(10);
        s["route"] = json!("create.cinema");
        s["db"]["pose_work"] = gesture(3);
        update(&mut s, "clip", "30");
        update(&mut s, "save", "0");
        s["db"]["pose_work"] = gesture(8);
        assert_eq!(s["db"]["films"][0]["cuts"][0]["clip_track"], gesture(3));
        update(&mut s, "erase", "0");
        update(&mut s, "cancel", "");
        update(&mut s, "erase_ok", "0");
        assert!(valid(&s["db"]["films"][0]));
        update(&mut s, "erase", "0");
        update(&mut s, "erase_ok", "0");
        assert!(!valid(&s["db"]["films"][0]));
    }
}
