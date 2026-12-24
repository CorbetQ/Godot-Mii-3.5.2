use super::{ui::*, *};
const STYLES: [&str; 13] = [
    "satin", "nes", "snes", "gb", "n64", "wii", "3ds", "wiiu", "vb", "switch", "cel", "flat", "rtx",
];
const LABELS: [&str; 13] = [
    "Satin",
    "NES",
    "SNES",
    "Game Boy",
    "Nintendo 64",
    "Chaîne Mii",
    "Mii 3DS",
    "Mii Wii U",
    "Virtual Boy",
    "Switch",
    "Cel-shading",
    "Aplats",
    "RTX",
];
const LIGHTS: [&str; 4] = ["studio", "day", "sunset", "night"];
const ACCENTS: [&str; 7] = [
    "e41c36", "775bd4", "079777", "ce557e", "cf6228", "375680", "a17c35",
];
const FLAGS: &[&str] = &[
    "music",
    "sounds",
    "editor_music",
    "share_music",
    "dark",
    "contrast",
    "reading",
    "motion",
    "rotate",
    "post",
    "bloom",
    "ao",
    "shadow",
    "fxaa",
    "vignette",
    "power_saver",
    "adaptive",
    "disk",
    "collapse",
];

// Keep the listening room on the same layers as the real screens. Only the
// temporary page state contains a selection, never the saved database.
const TRACKS: &[(&str, &str, &[&str])] = &[
    ("home", "Chassé-croisé", &["Accueil", "Réglages"]),
    (
        "share",
        "De main en main",
        &["Choix", "Préparation", "Lecture du QR"],
    ),
    (
        "editor",
        "A Little More Like You",
        &[
            "Visage",
            "Cheveux",
            "Yeux",
            "Nez",
            "Bouche",
            "Accessoires",
            "Dressing",
            "Corps",
            "Profil",
        ],
    ),
];

fn preview(id: &str) -> Option<Value> {
    let (album, part) = id.split_once('.')?;
    let part = part.parse::<usize>().ok()?;
    let (_, _, tracks) = TRACKS.iter().find(|(key, _, _)| *key == album)?;
    tracks.get(part.checked_sub(1)?)?;
    Some(match album {
        "home" => json!({"home_reduced":part == 2}),
        "share" => json!({"share_music":part}),
        "editor" => json!({"editor_layer":part}),
        _ => return None,
    })
}

fn music_enabled(p: &Value) -> bool {
    p["music"] == true && num(&p["music_level"]) > 0
}

fn listening_room(s: &Value) -> Value {
    let prefs = &s["db"]["settings"];
    let enabled = music_enabled(prefs);
    let active = text(&s["listening"]);
    let mut items = vec![];
    if !enabled {
        items.push(primary(button("Activer la musique", "pref.music", true)));
    } else if active.is_empty() {
        items.push(note("Choisis une version pour l’écouter. Ta musique habituelle reprend en quittant cette page."));
    } else {
        items.push(primary(button("Terminer l’écoute", "pref.listen", "")));
    }
    if let Some(style) = arrangement(text(&prefs["style"])) {
        items.push(note(style));
    }
    for &(key, title, labels) in TRACKS {
        items.push(section(title));
        let buttons = labels
            .iter()
            .enumerate()
            .map(|(i, label)| {
                let id = format!("{key}.{}", i + 1);
                let selected = active == id;
                let mut item = chosen(
                    button(label, "pref.listen", if selected { "" } else { &id }),
                    selected,
                );
                item["enabled"] = json!(enabled);
                if selected {
                    item["detail"] = json!("Terminer l’écoute");
                }
                item
            })
            .collect();
        items.push(grid(2, buttons));
    }
    json!({"id":"settings.tracks","nav":"settings","title":"Musiques de Mii Plaza",
           "music_preview":preview(active),"items":items})
}
pub fn extend(p: &mut Value) {
    let style = STYLES.get(num(&p["console"]) as usize).unwrap_or(&"satin");
    merge_defaults(
        p,
        json!({"style":style,"region":0,"display_mode":0,"retro_scale":1,"ink_width":100,"vibrance":65,"power_saver":true,"disk":true,"collapse":false,"light":"studio","post":true,"bloom":true,
        "ao":p["occlusion"]!=false,"shadow":true,"fxaa":p["smooth"]!=false,"vignette":true,"exposure":100}),
    );
}
pub fn update(s: &mut Value, action: &str, arg: &str) {
    let key = action.trim_start_matches("pref.");
    if key == "tab" {
        if matches!(arg, "main" | "visual" | "sound" | "tracks" | "interface") {
            s["settings_tab"] = json!(arg);
        }
        return;
    }
    if key == "listen" {
        if s["route"] == "settings"
            && s["settings_tab"] == "tracks"
            && music_enabled(&s["db"]["settings"])
            && (arg.is_empty() || preview(arg).is_some())
        {
            s["listening"] = json!(arg);
        }
        return;
    }
    let p = &mut s["db"]["settings"];
    match key {
        "style" if STYLES.contains(&arg) => {
            p["style"] = json!(arg);
            if arg == "rtx" {
                p["quality"] = json!(2);
            }
            p["console"] = json!(STYLES[..10].iter().position(|v| *v == arg).unwrap_or(0));
        }
        "photo_size" if matches!(arg, "1080" | "2160") => {
            p["photo_size"] = json!(if arg == "2160" { 2160 } else { 1080 })
        }
        "light" if LIGHTS.contains(&arg) => p[key] = json!(arg),
        "accent" if ACCENTS.contains(&arg) => p[key] = json!(arg),
        "haptic" | "quality" | "limit" | "music_level" | "sounds_level" | "region"
        | "display_mode" | "retro_scale" | "ink_width" | "vibrance" | "exposure" => {
            let Ok(n) = arg.parse::<i64>() else { return };
            let value = match key {
                "haptic" | "quality" | "limit" | "retro_scale" => n.clamp(0, 2),
                "region" | "display_mode" => n.clamp(0, 1),
                "ink_width" => n.clamp(0, 200),
                "exposure" => n.clamp(50, 150),
                _ => n.clamp(0, 100),
            };
            p[key] = json!(value);
            if let Some(flag) = key.strip_suffix("_level") {
                p[flag] = json!(value > 0);
            }
        }
        "reset_visual" => {
            for (k, v) in [
                ("style", json!("satin")),
                ("console", json!(0)),
                ("quality", json!(1)),
                ("light", json!("studio")),
                ("exposure", json!(100)),
                ("region", json!(0)),
                ("display_mode", json!(0)),
                ("retro_scale", json!(1)),
                ("ink_width", json!(100)),
                ("vibrance", json!(65)),
            ] {
                p[k] = v;
            }
            for k in [
                "post",
                "bloom",
                "ao",
                "shadow",
                "fxaa",
                "vignette",
                "smooth",
                "occlusion",
            ] {
                p[k] = json!(true);
            }
        }
        k if FLAGS.contains(&k) => {
            let Ok(v) = arg.parse::<bool>() else { return };
            p[k] = json!(v);
            if matches!(k, "music" | "sounds") && v && num(&p[format!("{k}_level")]) == 0 {
                p[format!("{k}_level")] = json!(80);
            }
            if k == "ao" {
                p["occlusion"] = json!(v)
            }
            if k == "fxaa" {
                p["smooth"] = json!(v)
            }
        }
        _ => return,
    }
    dirty(s)
}
fn arrangement(style: &str) -> Option<&'static str> {
    Some(match style {
        "nes" => "NES · 4 voix. Deux ondes carrées, basse triangulaire et percussions de bruit.",
        "snes" => "SNES · 8 voix. Instruments échantillonnés et écho court.",
        "gb" => "Game Boy · 4 voix. Deux ondes carrées, basse sur 4 bits et bruit.",
        "vb" => "Virtual Boy · 6 voix. Cinq ondes sur 6 bits et une piste de bruit.",
        "n64" => "Nintendo 64 · Arrangement à 12 voix, avec des instruments échantillonnés et un mixage stéréo.",
        _ => return None,
    })
}

pub fn screen(s: &Value) -> Value {
    let p = &s["db"]["settings"];
    let opt = |k: &str, label: &str| toggle(label, p[k] == true, &format!("pref.{k}"));
    let pick = |k: &str, labels: &[&str]| {
        row(labels
            .iter()
            .enumerate()
            .map(|(i, name)| chosen(button(name, &format!("pref.{k}"), i), p[k] == i))
            .collect())
    };
    let mut items = Vec::new();
    let mut scene = None;
    let look = p["style"].as_str().unwrap_or("satin");
    let title = match text(&s["settings_tab"]) {
        "tracks" => return listening_room(s),
        "sound" => {
            let mut album = icon("Musiques de Mii Plaza", "pref.tab", "tracks", "music");
            album["detail"] = json!("Écouter les 3 thèmes et leurs 14 versions");
            items.extend([
                section("Musique"),
                opt("music", "Activer la musique"),
                slider(
                    "Volume musical",
                    num(&p["music_level"]),
                    0,
                    100,
                    "pref.music_level",
                ),
                album,
                opt("editor_music", "Musique adaptative de l’Atelier"),
                opt("share_music", "Musique adaptative du partage"),
                icon("Choisir ma musique", "native.music", "", "music"),
                button("Reprendre la musique d’origine", "native.musicReset", ""),
                section("Effets sonores"),
                opt("sounds", "Sons de l’interface"),
                slider(
                    "Volume des effets",
                    num(&p["sounds_level"]),
                    0,
                    100,
                    "pref.sounds_level",
                ),
            ]);
            if let Some(sound) = arrangement(look) {
                items.insert(1, note(&format!("{sound} Le style modifie les musiques intégrées. Les fichiers personnels restent inchangés.")));
            }
            "Musique et sons"
        }
        "interface" => {
            items.extend([section("Couleur de l’interface"),
                grid(7,ACCENTS.iter().zip(["Rubis","Lavande","Émeraude","Rose","Corail","Océan","Or"]).map(|(col,name)|json!({
                    "type":"swatch","label":name,"color":format!("#{col}"),"action":"pref.accent","arg":col,"selected":p["accent"]==*col})).collect()),
                opt("dark","Thème sombre"),opt("contrast","Contraste renforcé"),opt("reading","Texte agrandi"),
                opt("motion","Animations"),opt("rotate","Rotation automatique"),
                opt("collapse","Barre rétractable"),
                note("Utilise la poignée au bas de l’écran pour afficher ou replier la navigation."),
                section("Retour haptique"),pick("haptic",&["Aucun","Léger","Marqué"])]);
            "Interface et accessibilité"
        }
        "visual" => {
            scene = Some(json!({"avatar":s["avatar"],"view":"body","height":202}));
            items.extend([
                section("Qualité du rendu"),
                pick("quality", &["Éco", "Normal", "Élevé"]),
                opt("power_saver","Suivre l’économiseur de batterie"),
                note(if p["power_saver"]==false {
                    "Le profil choisi reste actif en mode économie d’énergie. La protection contre la surchauffe reste active."
                }else{
                    "Quand Android économise la batterie, l’aperçu passe en Éco et les animations ralentissent. Ton profil est ensuite rétabli."
                }),
                section("Style visuel"),
                grid(
                    3,
                    LABELS
                        .iter()
                        .zip(STYLES)
                        .map(|(&l, k)| chosen(button(l, "pref.style", k), p["style"] == k))
                        .collect(),
                ),
            ]);
            if look == "rtx" {
                items.push(note("RTX · En qualité Élevé, les reliefs, les reflets et les ombres sont plus détaillés. Le mode Éco réduit les effets. Ce style fonctionne sans carte NVIDIA."));
            }
            if let Some(sound) = arrangement(look) {
                let [x, y] = crate::render::raster(p, crate::render::style(look)).unwrap();
                items.extend([
                    note(sound),
                    section("Définition rétro"),
                    pick("retro_scale",&["Mini", "Sprite", "Écran"]),
                    note(&format!("Portrait jusqu’à {x} × {y} pixels. Mini donne les plus gros pixels. Écran affiche plus de détails.")),
                ]);
            }
            match look {
                "wii" | "n64" | "nes" | "snes" => items.extend([
                    section("Format vidéo"),
                    pick("region",&["NTSC · 60 Hz","PAL · 50 Hz"]),
                    note("Adapte la hauteur de l’image à la région. La cadence du téléphone reste indépendante."),
                ]),
                "wiiu" | "switch" => items.extend([
                    section("Écran de référence"),
                    pick("display_mode",&[if look=="wiiu" {"GamePad"}else{"Portable"},"Téléviseur"]),
                ]),
                _=>{}
            }
            items.extend([
                section("Éclairage"),
                tabs(
                    ["Verrière", "Jour", "Soleil couchant", "Nuit"]
                        .iter()
                        .zip(LIGHTS)
                        .map(|(&l, k)| chosen(button(l, "pref.light", k), p["light"] == k))
                        .collect(),
                ),
                slider(
                    "Exposition (%)",
                    num(&p["exposure"]),
                    50,
                    150,
                    "pref.exposure",
                ),
            ]);
            if matches!(look, "rtx" | "satin" | "cel" | "wiiu" | "switch") {
                items.push(opt("shadow", "Ombres"));
            }
            if matches!(look, "rtx" | "satin" | "cel" | "wiiu" | "switch" | "flat") {
                items.push(opt("post", "Post-traitement"));
                if p["post"] == true {
                    if look == "cel" {
                        items.push(slider(
                            "Épaisseur du trait (%)",
                            num(&p["ink_width"]),
                            0,
                            200,
                            "pref.ink_width",
                        ));
                    }
                    if matches!(look, "rtx" | "satin" | "cel") {
                        items.push(slider(
                            "Éclat des couleurs",
                            num(&p["vibrance"]),
                            0,
                            100,
                            "pref.vibrance",
                        ));
                    }
                    if matches!(look, "satin" | "rtx") {
                        items.extend([
                            opt("bloom", "Halo lumineux"),
                            opt("ao", "Occlusion ambiante"),
                        ]);
                    }
                    items.push(opt("fxaa", "Lissage des contours"));
                    if matches!(look, "rtx" | "satin" | "cel") {
                        items.push(opt("vignette", "Vignettage"));
                    }
                }
            }
            items.extend([
                section("Fluidité"),
                pick("limit",&["30 i/s","60 i/s","120 i/s"]),
                note("Plafond pour les gestes tactiles. La place et les animations gardent leur cadence réduite."),
                opt("adaptive", "Résolution adaptative"),
                note("Ajuste la définition des aperçus animés selon la charge. Les exports conservent leur résolution."),
            ]);
            items.push(section("Résolution des photos"));
            items.push(row(vec![
                chosen(
                    button("1080 px", "pref.photo_size", 1080),
                    p["photo_size"] != 2160,
                ),
                chosen(
                    button("2160 px", "pref.photo_size", 2160),
                    p["photo_size"] == 2160,
                ),
            ]));
            items.push(section("Vignettes"));
            items.push(opt("disk", "Garder les portraits en cache"));
            items.push(note(
                "Jusqu’à 128 miniatures sur cet appareil pour éviter de les recalculer.",
            ));
            items.push(button(
                "Vider le cache des portraits",
                "native.cache.clear",
                "",
            ));
            items.push(button("Réinitialiser le rendu", "pref.reset_visual", ""));
            "Graphismes"
        }
        _ => {
            items.extend([
                section("Préférences"),
                icon(
                    "Interface et accessibilité",
                    "pref.tab",
                    "interface",
                    "settings",
                ),
                icon("Graphismes", "pref.tab", "visual", "quality"),
                icon("Musique et sons", "pref.tab", "sound", "music"),
                section("Données et appareil"),
                go("Sauvegardes", "share.backup", "file"),
                go("Énergie et stockage", "diag", "quality"),
                go("Explorateur", "share.inspect", "search"),
                go("Mises à jour", "share.update", "receive"),
                go("Aide et crédits", "help", "reading"),
            ]);
            "Réglages"
        }
    };
    json!({"title":title,"id":format!("settings.{}",text(&s["settings_tab"])),"nav":"settings","scene":scene,"items":items})
}
