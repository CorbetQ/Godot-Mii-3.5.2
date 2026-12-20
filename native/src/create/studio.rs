use super::*;

const LIGHTS: [&str; 4] = ["studio", "day", "sunset", "night"];
const LOOKS: [&str; 13] = [
    "", "satin", "cel", "flat", "wiiu", "3ds", "wii", "switch", "n64", "snes", "nes", "gb", "vb",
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

pub(super) fn screen(s: &Value) -> Value {
    let p = &s["studio"];
    let mut actor = person(s);
    let mode = idx(&p["mode"]).min(2);
    let tab = idx(&p["tab"]).min(3);
    let light = idx(&p["light"]).min(3);
    let look = idx(&p["look"]).min(LOOKS.len() - 1);
    let guests = invited(s);
    let yaw = num(&p["yaw"], 0);
    let pitch = num(&p["pitch"], 0);
    let zoom = num(&p["zoom"], 100);
    let exposure = num(&p["exposure"], 100);
    for key in ["pose", "mood"] {
        if p[key].is_number() {
            actor[key] = p[key].clone();
        }
    }
    if mode == 0 && !guests.is_empty() {
        actor["guests"] = json!(guests.iter().map(|&i| &people(s)[i]).collect::<Vec<_>>());
    }
    let mut scene = json!({"avatar":actor,"height":286,"light":LIGHTS[light],
                        "view":if mode==2{"head"}else{"body"},
                        "yaw":yaw,"pitch":pitch,"zoom":zoom as f32*if mode==1{0.014}else{0.01},
                        "exposure":exposure as f32*0.01,"quiet":p["quiet"]==true});
    scene["alpha_export"] = json!(p["alpha"] == true);
    scene["timer"] = json!(p["timer"] == true);
    scene["caption"] = json!(label(&p["caption"]));
    let backdrop = idx(&p["backdrop"]).min(5);
    if backdrop > 0 {
        scene["background"] = json!(format!("art/set{}.webp", backdrop - 1));
        scene["backdrop"] = json!(true);
    }
    if look > 0 {
        scene["style"] = json!(LOOKS[look]);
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
            &["Mii", "Caméra", "Lumières", "Effets"],
            tab,
        ),
    ];
    match tab {
        0 => {
            items.push(pick(s));
            items.push(json!({"type":"input","label":"Légende","value":label(&p["caption"]),"action":"create.photo.caption"}));
            items.push(section("Expression"));
            items.push(tabs(
                "create.photo.mood",
                &["Sourire", "Joie", "Surprise", "Sérieux", "Clin d’œil"],
                idx(&actor["mood"]),
            ));
            if mode != 2 {
                items.push(section("Posture"));
                items.push(tabs(
                    "create.photo.pose",
                    &["Repos", "Coucou", "Victoire", "Danse"],
                    idx(&actor["pose"]),
                ));
            }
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
    let bounds = match key {
        "mode" => Some((0, 2)),
        "tab" | "pose" | "light" => Some((0, 3)),
        "mood" => Some((0, 4)),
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
        "timer" | "alpha" | "post" | "shadow" | "bloom" | "fxaa" | "vignette" => {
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
