use super::*;

const LIGHTS: [&str; 4] = ["studio", "day", "sunset", "night"];
const LOOKS: [&str; 14] = [
    "", "satin", "cel", "flat", "wiiu", "3ds", "wii", "switch", "n64", "snes", "nes", "gb", "vb",
    "rtx",
];
const EFFECTS: [(&str, &str); 5] = [
    ("post", "Post-traitement"),
    ("shadow", "Ombres"),
    ("bloom", "Halo lumineux"),
    ("fxaa", "Lissage des contours"),
    ("vignette", "Vignettage"),
];

fn invited(s: &Value) -> Vec<usize> {
    let mut ids = Vec::new();
    if let Some(guests) = s["studio"]["guests"].as_array() {
        let main = selected(s);
        for id in guests.iter().take(4) {
            let id = idx(id);
            if Some(id) != main && people(s).get(id).is_some_and(active) && !ids.contains(&id) {
                ids.push(id);
            }
        }
    }
    ids
}

fn slot(s: &Value) -> usize {
    if idx(&s["studio"]["mode"]) == 0 {
        idx(&s["studio"]["slot"]).min(invited(s).len())
    } else {
        0
    }
}
fn actor_id(s: &Value, slot: usize) -> String {
    if slot == 0 {
        selected(s).map_or("main".to_owned(), |id| id.to_string())
    } else {
        invited(s)[slot - 1].to_string()
    }
}
fn style(s: &Value, actor: &mut Value, slot: usize) {
    let settings = &s["studio"]["actors"][actor_id(s, slot)];
    for key in ["pose", "mood", "offset_x", "offset_z", "turn"] {
        if settings[key].is_number() {
            actor[key] = settings[key].clone();
        }
    }
    let mut channels = if settings["frozen"].is_array() {
        settings["frozen"].clone()
    } else {
        json!([])
    };
    if settings["tilt"].is_number() {
        let values = channels.as_array_mut().unwrap();
        if values.len() < 14 {
            values.resize(14, Value::Null);
        }
        values[13] = settings["tilt"].clone();
    }
    if channels.as_array().is_some_and(|v| !v.is_empty()) {
        actor["channels"] = channels;
    }
}
fn performance(s: &Value, actor: &Value, settings: &Value) -> Value {
    let motion = &s["studio"]["motion"];
    let index = idx(&motion["index"]).min(23);
    let at = num(&motion["at"], 420).clamp(0, 1000);
    let playing = motion["playing"] == true;
    let slow = motion["slow"] == true;
    let mut track = cinema::gesture(index);
    track["duration"] = json!(if slow { 6 } else { 3 });
    let turn = num(&settings["turn"], 0);
    let mut scene = json!({"avatar":actor,"height":262,"yaw":turn,"light":"studio"});
    scene["avatar"].as_object_mut().unwrap().remove("guests");
    if playing {
        track["offset"] = json!(at);
        track["loop"] = json!(true);
        track["replay"] = motion["replay"].clone();
        scene["track"] = track;
    } else {
        scene["avatar"]["channels"] = json!(pose::sample(&track, at).as_slice());
    }
    let page = idx(&motion["page"]).min(1);
    let mut options = vec![];
    for id in page * 12..(page + 1) * 12 {
        let mut b = btn(cinema::GESTURES[id], "create.photo.gesture", id);
        b["selected"] = json!(id == index);
        options.push(b);
    }
    let items = vec![
        row([
            btn(
                if playing { "Pause" } else { "Lire" },
                "create.photo.play",
                "",
            ),
            btn("Rejouer", "create.photo.replay", ""),
            btn(if slow { "× 1" } else { "× 0,5" }, "create.photo.slow", ""),
        ]),
        slider("Instant du geste", "create.photo.at", at, 0, 1000),
        row([
            btn("Tourner", "create.photo.rotate", ""),
            cta("Figer pour la photo", "create.photo.freeze", "", "photo"),
        ]),
        tabs("create.photo.page", &["Classiques", "Nouveaux"], page),
        grid(options, 3),
        btn("Retour au studio", "create.photo.close", ""),
    ];
    json!({"title":"Atelier des gestes","subtitle":format!("{} · {}",label(&actor["name"]),cinema::GESTURES[index]),"scene":scene,"items":items})
}
pub(super) fn back(s: &mut Value) -> bool {
    if s["studio"]["gestures"] == true {
        s["studio"]["gestures"] = json!(false);
        s["studio"]["motion"]["playing"] = json!(false);
        true
    } else {
        false
    }
}

pub(super) fn screen(s: &Value) -> Value {
    let p = &s["studio"];
    let mut actor = person(s);
    let mode = idx(&p["mode"]).min(2);
    let tab = idx(&p["tab"]).min(4);
    let light = idx(&p["light"]).min(3);
    let look = idx(&p["look"]).min(LOOKS.len() - 1);
    let guests = invited(s);
    let yaw = num(&p["yaw"], 0);
    let pitch = num(&p["pitch"], 0);
    let zoom = num(&p["zoom"], 100);
    let exposure = num(&p["exposure"], 100);
    style(s, &mut actor, 0);
    if mode == 0 && (!guests.is_empty() || actor["turn"].is_number()) {
        actor["guests"] = json!(guests
            .iter()
            .enumerate()
            .map(|(i, &id)| {
                let mut other = people(s)[id].clone();
                style(s, &mut other, i + 1);
                other
            })
            .collect::<Vec<_>>());
    }
    let slot = slot(s);
    let subject = if slot == 0 {
        &actor
    } else {
        &actor["guests"][slot - 1]
    };
    let style = &p["actors"][actor_id(s, slot)];
    if p["gestures"] == true {
        return performance(s, subject, style);
    }
    let mut scene = json!({"avatar":actor,"height":286,"light":LIGHTS[light],
                        "view":if mode==2{"head"}else{"body"},
                        "yaw":yaw,"pitch":pitch,"zoom":zoom as f32*if mode==1{0.014}else{0.01},
                        "exposure":exposure as f32*0.01,"quiet":p["quiet"]==true});
    scene["alpha_export"] = json!(p["alpha"] == true);
    scene["timer"] = json!(p["timer"] == true);
    scene["caption"] = json!(label(&p["caption"]));
    scene["caption_top"] = json!(p["position"] == 1);
    scene["caption_large"] = json!(p["size"] == 1);
    scene["stars"] = json!(p["stars"] == true);
    let backdrop = idx(&p["backdrop"]).min(5);
    if backdrop > 0 {
        scene["background"] = json!(format!("art/set{}.webp", backdrop - 1));
        scene["backdrop"] = json!(true);
    }
    if look > 0 {
        scene["style"] = json!(LOOKS[look]);
        if LOOKS[look] == "rtx" {
            // Local to the studio. The platform battery limiter still takes priority.
            scene["quality"] = json!(2);
        }
    }
    for (key, _) in EFFECTS {
        if p[key].is_boolean() {
            scene[key] = p[key].clone();
        }
    }
    let mut items = vec![
        cta("Enregistrer en PNG", "native.photo", "", "photo"),
        tabs("create.photo.mode", &["Scène", "Portrait", "Tête"], mode),
        tabs(
            "create.photo.tab",
            &["Mii", "Caméra", "Lumières", "Effets", "Texte"],
            tab,
        ),
    ];
    match tab {
        0 => {
            items.push(pick(s));
            if mode==0 && !guests.is_empty(){
                let mut names=vec![label(&actor["name"])];
                names.extend(guests.iter().map(|&id|label(&people(s)[id]["name"])));
                items.push(section("Personnage à modifier"));
                items.push(tabs("create.photo.slot",&names,slot));
            }
            items.push(btn("Atelier des gestes","create.photo.edit",""));
            items.push(section("Expression"));
            items.push(tabs(
                "create.photo.mood",
                &["Sourire", "Joie", "Surprise", "Sérieux", "Clin d’œil"],
                if style["frozen"].is_array(){usize::MAX}else{idx(&subject["mood"])},
            ));
            if mode != 2 {
                items.push(section("Posture"));
                items.push(tabs(
                    "create.photo.pose",
                    &["Repos", "Coucou", "Victoire", "Danse"],
                    if style["frozen"].is_array(){usize::MAX}else{idx(&subject["pose"])},
                ));
            }
            items.push(slider("Inclinaison du visage (°)","create.photo.tilt",num(&style["tilt"],0),-30,30));
            if mode==0{
                items.push(slider("Orientation (°)","create.photo.turn",num(&style["turn"],0),-180,180));
                if !guests.is_empty() {
                    items.push(slider("Gauche · droite","create.photo.offset_x",num(&style["offset_x"],0),-100,100));
                    items.push(slider("Arrière · avant","create.photo.offset_z",num(&style["offset_z"],0),-100,100));
                }
            }
            if style.is_object(){items.push(btn("Réinitialiser ce Mii","create.photo.restore",""));}
            if mode == 0 {
                items.push(section(format!(
                    "Photo de groupe   ·   {} / 5",
                    guests.len() + 1
                )));
                let main = selected(s);
                let mut options = vec![];
                let query = label(&p["query"]).to_lowercase();
                for (id, mii) in people(s).iter().enumerate() {
                    if !active(mii)
                        || Some(id) == main
                        || !label(&mii["name"]).to_lowercase().contains(&query)
                    {
                        continue;
                    }
                    let mut b = btn(label(&mii["name"]), "create.photo.guest", id);
                    b["selected"] = json!(guests.contains(&id));
                    options.push(b);
                    if options.len() == 16 {
                        break;
                    }
                }
                if people(s).len() > 16 {
                    items.push(json!({"type":"input","label":"Rechercher un invité","value":label(&p["query"]),"action":"create.photo.query"}));
                }
                if options.is_empty() {
                    items.push(text("Aucun autre Mii à afficher."));
                } else {
                    items.push(grid(options, 2));
                }
                if !guests.is_empty() {
                    items.push(btn("Retirer les invités", "create.photo.clear", ""));
                }
            }
        }
        1 => items.extend([
            slider("Zoom (%)", "create.photo.zoom", zoom, 65, 180),
            slider("Rotation (°)", "create.photo.yaw", yaw, -180, 180),
            slider("Inclinaison (°)", "create.photo.pitch", pitch, -35, 35),
            btn("Recentrer", "create.photo.center", ""),
            toggle(
                "Retardateur de 3 secondes",
                "create.photo.timer",
                p["timer"] == true,
            ),
            toggle("PNG sans fond", "create.photo.alpha", p["alpha"] == true),
        ]),
        2 => items.extend([
            tabs(
                "create.photo.light",
                &["Verrière", "Azur", "Crépuscule", "Nuit"],
                light,
            ),
            slider("Exposition (%)", "create.photo.exposure", exposure, 40, 200),
            section("Arrière-plan"),
            tabs(
                "create.photo.backdrop",
                &["Ambiance", "Plage", "Parc", "Ville", "Studio", "Espace"],
                backdrop,
            ),
            toggle("Fond épuré", "create.photo.quiet", p["quiet"] == true),
        ]),
        4 => items.extend([
            json!({"type":"input","label":"Légende","value":label(&p["caption"]),"action":"create.photo.caption"}),
            tabs("create.photo.position",&["En bas","En haut"],idx(&p["position"])),
            tabs("create.photo.size",&["Petite","Grande"],idx(&p["size"])),
            toggle("Étoiles","create.photo.stars",p["stars"]==true),
            btn("Effacer la légende","create.photo.clear_caption","")
        ]),
        _ => {
            items.push(tabs(
                "create.photo.look",
                &[
                    "Actuel",
                    "Satin",
                    "Cel",
                    "Aplats",
                    "Wii U",
                    "3DS",
                    "Wii",
                    "Switch",
                    "N64",
                    "SNES",
                    "NES",
                    "Game Boy",
                    "Virtual Boy",
                    "RTX",
                ],
                look,
            ));
            items.push(text(
                "Certains effets dépendent du profil graphique choisi dans Réglages.",
            ));
            for (key, name) in EFFECTS {
                items.push(toggle(
                    name,
                    &format!("create.photo.{key}"),
                    p[key] != false,
                ));
            }
            items.push(btn("Rétablir le style initial", "create.photo.reset", ""));
        }
    }
    json!({"title":"Studio photo","scene":scene,"items":items})
}

pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    let actor = actor_id(s, slot(s));
    match key {
        "edit" => {
            if s["route"] != "photo" {
                s["playing"] = json!(false);
                app::navigate(s, "photo");
                s["studio"]["slot"] = json!(0);
            }
            s["studio"]["gestures"] = json!(true);
            s["studio"]["motion"]["playing"] = json!(false);
            return;
        }
        "close" => {
            back(s);
            return;
        }
        "play" | "slow" | "freeze" | "at" | "gesture" | "replay" | "rotate" | "page" => {
            let motion = &mut s["studio"]["motion"];
            let running = motion["playing"] == true;
            let period = if motion["slow"] == true { 6000 } else { 3000 };
            let t = num(&motion["at"], 420);
            let elapsed = arg.parse::<u64>().unwrap_or(0) % period;
            let at = if running {
                (t + (elapsed * 1000 / period) as i32) % 1000
            } else {
                t
            };
            match key {
                "page" => motion["page"] = json!(if arg == "1" { 1 } else { 0 }),
                "gesture" => {
                    motion["index"] = json!(arg_index(arg).unwrap_or(0).min(23));
                    motion["playing"] = json!(true);
                    motion["at"] = json!(0);
                }
                "at" => {
                    motion["playing"] = json!(false);
                    motion["at"] = json!(arg_index(arg).unwrap_or(0).min(1000));
                }
                "play" => {
                    motion["playing"] = json!(!running);
                    motion["at"] = json!(at);
                }
                "slow" => {
                    motion["slow"] = json!(motion["slow"] != true);
                    motion["at"] = json!(at);
                }
                "replay" => {
                    motion["at"] = json!(0);
                    motion["playing"] = json!(true);
                    motion["replay"] = json!(num(&motion["replay"], 0).wrapping_add(1));
                }
                "rotate" => {
                    motion["at"] = json!(at);
                    let turn = num(&s["studio"]["actors"][&actor]["turn"], 0);
                    s["studio"]["actors"][&actor]["turn"] = json!((turn + 225) % 360 - 180);
                }
                _ => {
                    let track = cinema::gesture(idx(&motion["index"]).min(23));
                    let style = &mut s["studio"]["actors"][&actor];
                    style["frozen"] = json!(pose::sample(&track, at).as_slice());
                    style["tilt"] = Value::Null;
                    s["studio"]["motion"]["at"] = json!(at);
                    back(s);
                }
            }
            return;
        }
        "pose" | "mood" | "tilt" | "turn" | "offset_x" | "offset_z" => {
            let (lo, hi) = match key {
                "pose" => (0, 3),
                "mood" => (0, 4),
                "tilt" => (-30, 30),
                "turn" => (-180, 180),
                _ => (-100, 100),
            };
            if let Ok(value) = arg.parse::<i32>() {
                let style = &mut s["studio"]["actors"][&actor];
                style[key] = json!(value.clamp(lo, hi));
                if key == "pose" {
                    style["frozen"] = Value::Null;
                }
            }
            return;
        }
        "restore" => {
            s["studio"]["actors"][actor] = Value::Null;
            return;
        }
        "clear_caption" => {
            s["studio"]["caption"] = json!("");
            return;
        }
        _ => {}
    }
    let bounds = match key {
        "mode" => Some((0, 2)),
        "light" => Some((0, 3)),
        "position" | "size" => Some((0, 1)),
        "slot" | "tab" => Some((0, 4)),
        "backdrop" => Some((0, 5)),
        "yaw" => Some((-180, 180)),
        "pitch" => Some((-35, 35)),
        "zoom" => Some((65, 180)),
        "exposure" => Some((40, 200)),
        "look" => Some((0, LOOKS.len() as i32 - 1)),
        _ => None,
    };
    if let Some((lo, hi)) = bounds {
        if key == "backdrop" {
            s["studio"]["quiet"] = json!(false);
        }
        if let Ok(n) = arg.parse::<i32>() {
            s["studio"][key] = json!(n.clamp(lo, hi));
        }
        return;
    }
    match key {
        "quiet" => {
            s["studio"]["quiet"] = json!(arg == "true");
            s["studio"]["backdrop"] = json!(0);
        }
        "stars" | "timer" | "alpha" | "post" | "shadow" | "bloom" | "fxaa" | "vignette" => {
            s["studio"][key] = json!(arg == "true")
        }
        "query" | "caption" => s["studio"][key] = json!(arg.chars().take(24).collect::<String>()),
        "guest" => {
            let Some(i) = arg_index(arg) else { return };
            if Some(i) == selected(s) || !people(s).get(i).is_some_and(active) {
                return;
            }
            let mut ids = invited(s);
            if let Some(row) = ids.iter().position(|&id| i == id) {
                ids.remove(row);
            } else if ids.len() == 4 {
                return notify(s, "Cinq Mii au maximum dans une photo de groupe.");
            } else {
                ids.push(i);
            }
            s["studio"]["slot"] = json!(0);
            s["studio"]["guests"] = json!(ids);
        }
        "clear" => s["studio"]["guests"] = json!([]),
        "reset" => {
            s["studio"]["look"] = json!(0);
            for (key, _) in EFFECTS {
                s["studio"][key] = Value::Null;
            }
        }
        "center" => {
            for key in ["yaw", "pitch", "zoom"] {
                s["studio"][key] = Value::Null;
            }
        }
        _ => {}
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn studio_rtx_override_never_overwrites_the_global_style() {
        let mut s = super::super::tests::roster(1);
        s["route"] = json!("photo");
        let before = s["db"]["settings"].clone();
        update(&mut s, "look", "13");
        let preview = screen(&s);
        assert_eq!(preview["scene"]["style"], "rtx");
        assert_eq!(preview["scene"]["quality"], 2);
        update(&mut s, "reset", "");
        assert!(screen(&s)["scene"]["style"].is_null());
        assert_eq!(before, s["db"]["settings"]);
    }
    #[test]
    fn guest_can_be_directed_paused_and_frozen_without_touching_the_library() {
        let mut s = super::super::tests::roster(3);
        s["route"] = json!("photo");
        let before = s["db"]["people"].clone();
        for (key, value) in [
            ("guest", "2"),
            ("slot", "1"),
            ("offset_x", "45"),
            ("offset_z", "-30"),
            ("tilt", "16"),
            ("mood", "3"),
        ] {
            update(&mut s, key, value);
        }
        let scene = screen(&s)["scene"].clone();
        let other = &scene["avatar"]["guests"][0];
        assert_eq!(other["channels"][13], 16);
        assert_eq!(other["mood"], 3);
        assert_eq!(other["offset_x"], 45);
        assert_eq!(other["offset_z"], -30);
        assert!(scene["avatar"]["offset_x"].is_null());
        update(&mut s, "edit", "");
        update(&mut s, "gesture", "21");
        update(&mut s, "slow", "600");
        assert_eq!(screen(&s)["scene"]["track"]["duration"], 6);
        update(&mut s, "play", "600");
        let still = screen(&s)["scene"]["avatar"]["channels"].clone();
        assert_eq!(
            still,
            json!(pose::sample(&cinema::gesture(21), 300).as_slice())
        );
        update(&mut s, "freeze", "0");
        assert_eq!(
            screen(&s)["scene"]["avatar"]["guests"][0]["channels"],
            still
        );
        assert_eq!(s["db"]["people"], before);
    }
    #[test]
    fn studio_exports_caption_styles_and_back_leaves_the_gesture_view() {
        let mut s = super::super::tests::roster(1);
        s["route"] = json!("animation");
        update(&mut s, "edit", "");
        assert_eq!(s["route"], "photo");
        assert!(back(&mut s));
        for (key, value) in [
            ("caption", "Test"),
            ("position", "1"),
            ("size", "1"),
            ("stars", "true"),
        ] {
            update(&mut s, key, value);
        }
        let page = screen(&s);
        assert_eq!(page["scene"]["caption"], "Test");
        for key in ["caption_top", "caption_large", "stars"] {
            assert_eq!(page["scene"][key], true);
        }
    }
}
