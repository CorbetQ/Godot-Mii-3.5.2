use super::*;
use std::time::{SystemTime, UNIX_EPOCH};

const STORIES: [&str; 7] = [
    "se sont salués sur la place.",
    "ont passé l’après-midi à la maison.",
    "ont improvisé un pas de danse.",
    "ont partagé un fou rire.",
    "ont pris une photo ensemble.",
    "ont tourné un film.",
    "ont fini un duel.",
];
const GOODS: [(&str, i32, i32, i32, &str, &str); 7] = [
    ("Crépuscule", 8, 0, 9, "623785", "ffc044"),
    ("Citrus", 6, 1, 1, "fd7628", "ffea7d"),
    ("Jardin", 5, 5, 3, "56b182", "ffeced"),
    ("Flocons", 10, 6, 2, "7fb8fc", "eff7ff"),
    ("Confettis", 7, 4, 0, "f06a91", "fff6bf"),
    ("Bord de mer", 1, 3, 7, "168dbc", "f4f9ff"),
    ("Citrouille", 6, 2, 8, "f07b2a", "46334a"),
];

fn local_time() -> (i32, u64) {
    let seconds = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs();
    #[cfg(target_os = "android")]
    {
        let clock = seconds as libc::time_t;
        let mut time = std::mem::MaybeUninit::<libc::tm>::uninit();
        // localtime_r writes to the caller's tm. Android exposes the device
        // time zone without a settings permission or a Java callback.
        if !unsafe { libc::localtime_r(&clock, time.as_mut_ptr()) }.is_null() {
            let t = unsafe { time.assume_init() };
            return (
                (t.tm_year + 1900) * 10000 + (t.tm_mon + 1) * 100 + t.tm_mday,
                t.tm_hour as u64,
            );
        }
    }
    let mut days = (seconds / 86400).min(2_900_000) as i32;
    let leap = |year: i32| year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
    let mut y = 1970;
    while days >= 365 + leap(y) as i32 {
        days -= 365 + leap(y) as i32;
        y += 1;
    }
    let lengths = [
        31,
        28 + leap(y) as i32,
        31,
        30,
        31,
        30,
        31,
        31,
        30,
        31,
        30,
        31,
    ];
    let mut m = 0;
    while days >= lengths[m] {
        days -= lengths[m];
        m += 1;
    }
    (
        y * 10000 + (m as i32 + 1) * 100 + days + 1,
        (seconds / 3600) % 24,
    )
}
const DISTRICT: usize = 8;
fn neighbors(s: &Value) -> Vec<usize> {
    let main = selected(s);
    let search = label(&s["life"]["query"]).to_lowercase();
    people(s)
        .iter()
        .enumerate()
        .filter_map(|(i, p)| {
            if Some(i) == main || !active(p) {
                return None;
            }
            if search.is_empty()
                || label(&p["name"]).to_lowercase().contains(&search)
                || label(&p["group"]).to_lowercase().contains(&search)
            {
                Some(i)
            } else {
                None
            }
        })
        .collect()
}
fn district(s: &Value, nearby: &[usize]) -> (usize, usize) {
    let pages = nearby.len().div_ceil(DISTRICT).max(1);
    let friend = num(&s["friend"], -1) as usize;
    let page = nearby.iter().position(|&id| id == friend).unwrap_or(0) / DISTRICT;
    (page, pages)
}
pub(super) fn friend(s: &Value) -> Option<usize> {
    let host = selected(s)?;
    let choice = num(&s["friend"], -1) as usize;
    if choice != host && people(s).get(choice).is_some_and(active) {
        return Some(choice);
    }
    neighbors(s).first().copied()
}
fn trait_value(a: &Value, k: usize) -> i32 {
    let base = if k == 0 {
        [45, 84, 66, 72, 25, 61][idx(&a["personality"]).min(5)]
    } else {
        50
    };
    num(&a["stats"][format!("trait{k}")], base).clamp(0, 100)
}
fn bonus(s: &Value, a: usize, b: usize) -> i32 {
    let score = |i: usize, j: usize| num(&people(s)[i]["stats"][format!("friend_{j}")], 0);
    score(a, b).max(score(b, a)).clamp(0, 55)
}
fn affinity(s: &Value, a: usize, b: usize) -> i32 {
    let diff = (0..3)
        .map(|k| (trait_value(&people(s)[a], k) - trait_value(&people(s)[b], k)).abs())
        .sum::<i32>();
    (53 - diff / 5 + bonus(s, a, b)).clamp(0, 100)
}
fn stats(s: &mut Value, i: usize) -> &mut Value {
    let v = &mut s["db"]["people"][i]["stats"];
    if !v.is_object() {
        *v = json!({});
    }
    v
}
pub(super) fn meet(s: &mut Value, day: i32, kind: usize) {
    let (Some(a), Some(b)) = (selected(s), friend(s)) else {
        return;
    };
    meet_pair(s, day, kind, a, b)
}
pub(super) fn meet_pair(s: &mut Value, day: i32, kind: usize, a: usize, b: usize) {
    if kind >= STORIES.len()
        || a == b
        || !people(s).get(a).is_some_and(active)
        || !people(s).get(b).is_some_and(active)
    {
        return;
    }
    let (lo, hi) = (a.min(b), a.max(b));
    let key = format!("day{kind}_{hi}");
    s["life"]["last"] = json!([a, b, kind]);
    if num(&stats(s, lo)[&key], 0) == day {
        return notify(s, "Vous avez déjà partagé ce moment aujourd’hui.");
    }
    let amount = (bonus(s, a, b) + [3, 6, 6, 6, 4, 5, 5][kind]).min(55);
    stats(s, lo)[&key] = json!(day);
    stats(s, lo)[format!("friend_{hi}")] = json!(amount);
    if !s["db"]["moments"].is_array() {
        s["db"]["moments"] = json!([]);
    }
    if let Some(list) = s["db"]["moments"].as_array_mut() {
        list.insert(0, json!([kind, a, b, day]));
        list.truncate(60);
    }
    s["db"]["scores"][format!("activity{kind}")] = json!(day);
    saved(s);
    notify(s, "Souvenir ajouté au journal.");
}
fn balance(s: &Value) -> i32 {
    num(&s["db"]["points"], 0)
        .saturating_sub(num(&s["db"]["scores"]["spent"], 0))
        .max(0)
}
fn outfit(s: &Value, id: usize) -> Value {
    let mut d = app::prepare(&person(s));
    let (_, shirt, cut, shoe, top, trim) = GOODS[id];
    let mut suit = app::data::outfit();
    suit["cut"] = json!(cut);
    suit["shoe"] = json!(shoe);
    suit["top"] = json!(top);
    suit["trim"] = json!(trim);
    d["accessory"] = json!([1, 2, 3, 4, 5, 2, 5][id]);
    d["shirt"] = json!(shirt);
    d["outfit"] = suit;
    d
}
fn memory(s: &Value, index: usize) -> Option<(usize, usize, usize, usize)> {
    let e = s["db"]["moments"].as_array()?.get(index)?;
    let (kind, a, b, date) = (
        num(&e[0], -1) as usize,
        num(&e[1], -1) as usize,
        num(&e[2], -1) as usize,
        idx(&e[3]),
    );
    (kind < STORIES.len()
        && a != b
        && people(s).get(a).is_some_and(active)
        && people(s).get(b).is_some_and(active))
    .then_some((kind, a, b, date))
}

fn memories(s: &Value, items: &mut Vec<Value>) {
    let (main, mate) = (selected(s), friend(s));
    let filter = idx(&s["life"]["history"]).min(2);
    items.push(tabs(
        "create.life.history",
        &["Toute la place", "Mon Mii", "Ce duo"],
        filter,
    ));
    let mut count = 0;
    for index in 0..60 {
        let Some((kind, a, b, date)) = memory(s, index) else {
            continue;
        };
        if filter > 0 && !main.is_some_and(|id| id == a || id == b) {
            continue;
        }
        if filter == 2 && !mate.is_some_and(|id| id == a || id == b) {
            continue;
        }
        let mut bttn = btn(
            &format!(
                "{} et {}",
                label(&people(s)[a]["name"]),
                label(&people(s)[b]["name"])
            ),
            "create.life.revisit",
            index,
        );
        bttn["detail"] = json!(format!(
            "{:02}/{:02}   ·   {}",
            date % 100,
            (date / 100) % 100,
            STORIES[kind]
        ));
        bttn["icon"] =
            json!(["home", "home", "music", "portrait", "photo", "gallery", "arcade"][kind]);
        items.push(bttn);
        count += 1;
    }
    if count == 0 {
        items.push(text(
            "Salue un voisin dans l’onglet Place pour ajouter un premier souvenir.",
        ));
    }
}

const CHALLENGES: [(&str, &[usize]); 5] = [
    ("Rendre visite à un voisin", &[1]),
    ("Danser ou rire à deux", &[2, 3]),
    ("Préparer une photo à deux", &[4]),
    ("Tourner un film à deux", &[5]),
    ("Finir un duel Mii Party", &[6]),
];
fn ready(s: &Value, k: usize, date: i32) -> bool {
    CHALLENGES[k]
        .1
        .iter()
        .any(|id| s["db"]["scores"][format!("activity{id}")] == date)
}

fn challenges(s: &Value, date: i32, items: &mut Vec<Value>) {
    items.push(section("Défis entre amis"));
    items.push(text("Une étoile par défi, chaque jour."));
    for (i, (name, _)) in CHALLENGES.iter().enumerate() {
        let claimed = s["db"]["scores"][format!("prize{i}")] == date;
        let done = ready(s, i, date);
        let mut b = btn(name, "create.life.challenge", i);
        b["detail"] = json!(if claimed {
            "Étoile reçue"
        } else if done {
            "Récupérer une étoile"
        } else {
            "Essayer avec un voisin"
        });
        b["primary"] = json!(done && !claimed);
        b["disabled"] = json!(claimed);
        b["icon"] = json!(if claimed || done {
            "star"
        } else {
            ["home", "music", "photo", "gallery", "arcade"][i]
        });
        items.push(b);
    }
}
fn challenge(s: &mut Value, k: usize) {
    let today = day();
    let prize = format!("prize{k}");
    if s["db"]["scores"][&prize] == today {
        return;
    }
    if ready(s, k, today) {
        s["db"]["scores"][&prize] = json!(today);
        s["db"]["points"] = json!((idx(&s["db"]["points"]) + 1).min(1_000_000_000));
        saved(s);
        notify(s, "Défi réussi, une étoile gagnée !");
        return;
    }
    if friend(s).is_none() {
        s["life"]["tab"] = json!(0);
        s["life"]["query"] = Value::Null;
        notify(s, "Choisis deux Mii sur la place.");
        return;
    }
    match k {
        2 => update(s, "duo", ""),
        3 => update(s, "cinema", ""),
        4 => app::navigate(s, "create.party"),
        _ => {
            reset(s);
            s["life"]["tab"] = json!(0);
            s["life"]["focus"] = json!(friend(s));
            notify(
                s,
                if k == 0 {
                    "Choisis Visite pour inviter le voisin."
                } else {
                    "Choisis Danse ou Fou rire."
                },
            );
        }
    }
}

const SKY: [&str; 6] = ["Auto", "Soleil", "Pluie", "Neige", "Pétales", "Confettis"];
const CLOCK: [&str; 4] = ["Heure locale", "Midi", "Soir", "Nuit"];
const DEMO: usize = i32::MAX as usize - 10;

fn event(today: i32, avatars: &[(usize, &Value)]) -> Option<String> {
    let (month, day) = (today / 100 % 100, today % 100);
    for (_, p) in avatars {
        if let Some((d, m)) = label(&p["birthday"]).split_once('/') {
            if d.parse() == Ok(day) && m.parse() == Ok(month) {
                return Some(format!("Bon anniversaire, {} !", label(&p["name"])));
            }
        }
    }
    match (month, day) {
        (1, 1) => Some("Bonne année !"),
        (2, 14) => Some("Fête de l’amitié"),
        (6, 21) => Some("Fête de la musique"),
        (10, 31) => Some("Halloween"),
        (12, 25) => Some("Joyeuses fêtes !"),
        (12, 31) => Some("Réveillon"),
        _ => None,
    }
    .map(str::to_owned)
}

fn weather(today: i32, hour: u64, setting: usize, festival: bool) -> usize {
    if setting > 0 {
        return setting.min(5);
    }
    if festival {
        return 5;
    }
    let cycle = (today as u64 * 7 + hour * 2) % 11;
    if cycle < 6 {
        1
    } else {
        [3, 4, 2, 2][((today / 100 % 100) % 12 / 3) as usize]
    }
}

fn record_encounter(s: &mut Value, day: i32, a: usize, b: usize) {
    if a == b || !people(s).get(a).is_some_and(active) || !people(s).get(b).is_some_and(active) {
        return;
    }
    if num(&people(s)[a]["stats"][format!("met_{b}")], 0) == day
        || num(&people(s)[b]["stats"][format!("met_{a}")], 0) == day
    {
        return;
    }
    let score = (bonus(s, a, b) + 2).min(55);
    for (i, j) in [(a, b), (b, a)] {
        let v = stats(s, i);
        v[format!("met_{j}")] = json!(day);
        v[format!("friend_{j}")] = json!(score);
    }
    saved(s);
}
/// Only mutate the save on the session thread and once per pair per day.
pub(crate) fn collect(s: &mut Value) {
    let pending = crate::crowd::collect();
    if pending.is_empty() {
        return;
    }
    let now = day();
    for (a, b) in pending {
        record_encounter(s, now, a, b)
    }
}

fn focused(s: &Value) -> Option<usize> {
    let id = num(&s["life"]["focus"], -1);
    (id >= 0 && people(s).get(id as usize).is_some_and(active)).then_some(id as usize)
}
fn reset(s: &mut Value) {
    for key in [
        "focus", "duo", "gesture", "follow", "tour", "fountain", "pan", "zoom",
    ] {
        s["life"][key] = Value::Null;
    }
}
pub(super) fn changed_person(s: &mut Value) {
    reset(s);
    if s["life"]["tab"].as_u64().unwrap_or_default() == 0 {
        s["life"]["focus"] = json!(selected(s));
    }
}
pub(super) fn back(s: &mut Value) -> bool {
    if idx(&s["life"]["tab"]) != 0 {
        s["life"]["tab"] = json!(0);
        return true;
    }
    if s["life"]["map"] == true {
        s["life"]["map"] = json!(false);
        return true;
    }
    let life = &s["life"];
    if life["focus"].is_number()
        || life["zoom"].is_number()
        || life["pan"].is_array()
        || life["tour"] == true
        || life["fountain"] == true
    {
        reset(s);
        return true;
    }
    if s["life"]["expanded"] == true {
        s["life"]["expanded"] = json!(false);
        return true;
    }
    false
}
fn number(v: &Value, default: f64) -> f64 {
    v.as_f64().filter(|n| n.is_finite()).unwrap_or(default)
}
fn lens(s: &mut Value, key: &str, arg: &str) {
    // Coordinates are normalized to the radius of the plaza, irrespective
    // of resident count. Start free exploration in the middle.
    let mut zoom = number(&s["life"]["zoom"], 1.);
    let mut x = number(&s["life"]["pan"][0], 0.);
    let mut z = number(&s["life"]["pan"][1], 0.);
    if key == "zoom" {
        let factor = match arg {
            "in" | "+" => 1.65,
            "out" | "-" => 1. / 1.65,
            _ => match arg.parse::<f64>() {
                Ok(f) if f.is_finite() && f > 0. => f,
                _ => return,
            },
        };
        zoom = (zoom * factor).clamp(1., 20.);
    } else {
        zoom = zoom.max(1.6);
        let (dx, dz) = match arg {
            "left" => (-0.18, 0.),
            "right" => (0.18, 0.),
            "up" => (0., -0.18),
            "down" => (0., 0.18),
            _ => {
                let Some((x, z)) = arg.split_once(',') else {
                    return;
                };
                let (Ok(x), Ok(z)) = (x.parse::<f64>(), z.parse::<f64>()) else {
                    return;
                };
                if !x.is_finite() || !z.is_finite() {
                    return;
                }
                (x.clamp(-1., 1.), z.clamp(-1., 1.))
            }
        };
        x += dx * 2.35 / zoom;
        z += dz * 3.1 / zoom;
        let edge = x.hypot(z).max(1.);
        x /= edge;
        z /= edge;
    }
    reset(s);
    if zoom > 1.001 {
        s["life"]["zoom"] = json!(zoom);
        s["life"]["pan"] = json!([x, z]);
    }
}

fn shortcuts(items: &mut Vec<Value>) {
    items.push(section("Création et jeux"));
    items.push(grid(
        [
            go("Poses", "animation", "turn", "Gestes et expressions"),
            go("Cinéma", "create.cinema", "gallery", "Tourner un film"),
            go("Couture", "dressing", "closet", "Créer une tenue"),
            go("Studio photo", "photo", "photo", "Portraits de groupe"),
            btn("Qui est-ce ?", "create.life.guess", ""),
            go("Mèmes", "share.memes", "gallery", "Créer et jouer"),
        ],
        2,
    ));
    items.push(section("Échanges"));
    items.push(grid(
        [
            go("PlazaPass", "share.pass", "share", "Wi-Fi local"),
            go(
                "Console2Mii",
                "share.screen",
                "handheld",
                "Analyser un écran",
            ),
            go("Face2Mii", "share.face", "scan", "À partir d’une photo"),
            go("Partage", "share", "qr", "Fichiers et QR"),
        ],
        2,
    ));
}

fn plaza(s: &Value, today: i32, hour: u64, scene: &mut Value, items: &mut Vec<Value>) {
    let options = &s["db"]["settings"];
    let life = &s["life"];
    let limit = num(&options["crowd_limit"], 500).clamp(2, crate::crowd::CAPACITY as i32) as usize;
    let host = selected(s);
    let focus = focused(s);
    let duo = if life["duo"] == true && focus == host {
        friend(s)
    } else {
        None
    };
    let mut active_ids = people(s)
        .iter()
        .enumerate()
        .filter_map(|(i, p)| active(p).then_some(i));
    let total = active_ids.clone().count();
    let pages = total.div_ceil(limit).max(1);
    let page = idx(&life["zone"]).min(pages - 1);
    let mut avatars = active_ids
        .by_ref()
        .skip(page * limit)
        .take(limit)
        .map(|id| (id, &people(s)[id]))
        .collect::<Vec<_>>();
    // Preserve the atlas order on camera changes. Fetch a tracked resident
    // from another district only if they aren't already in this one.
    for id in [focus, duo].into_iter().flatten() {
        if !avatars.iter().any(|&(i, _)| i == id) {
            if avatars.len() >= limit {
                if let Some(k) = avatars
                    .iter()
                    .rposition(|&(i, _)| Some(i) != focus && Some(i) != duo)
                {
                    avatars.remove(k);
                }
            }
            avatars.push((id, &people(s)[id]));
        }
    }
    // This is the district's distinct roster, including any invited visitor.
    // Demo stand-ins and GL's progressive entrance are presentation only.
    let population = avatars.len();
    let demo;
    if avatars.is_empty() {
        demo = (0..5).map(app::data::starter).collect::<Vec<_>>();
        avatars.extend(demo.iter().enumerate().map(|(i, p)| (DEMO + i, p)));
    }
    let cache = crate::crowd::publish(&avatars);
    let celebration = event(today, &avatars);
    let selected_sky = idx(&options["weather"]).min(5);
    let sky = weather(today, hour, selected_sky, celebration.is_some());
    let motion = options["motion"] != false;
    let live = motion && life["paused"] != true;
    let zoom = number(&life["zoom"], 1.);
    let lens = zoom > 1.001 || life["tour"] == true || life["fountain"] == true || focus.is_some();
    scene["height"] = json!(if life["expanded"] == true { 1200 } else { 282 });
    scene["crowd"] = json!({
        "cache":cache,"count":avatars.len(),"population":population,
        "selected":host,"focus":focus,"duo":duo,
        "gesture":life["gesture"],"pan":life["pan"],"zoom":zoom,"motion":live,
        "live":live,"blur":options["blur"]!=false,"weather":sky,"arrive":live && !lens,
        "follow":live && life["follow"]==true,"tour":live && life["tour"]==true,
        "fountain":life["fountain"]==true,"festival":celebration.is_some()
    });
    let count = if total == 0 {
        "Démonstration".to_owned()
    } else {
        format!("{} Mii", avatars.len())
    };
    let subtitle = if let Some(i) = focus {
        let name = label(&people(s)[i]["name"]);
        if let Some(j) = duo {
            format!("{name} et {}", label(&people(s)[j]["name"]))
        } else if live && life["follow"] == true {
            format!("Balade avec {name}")
        } else {
            format!("{name}   ·   {}", SKY[sky])
        }
    } else if let Some(special) = celebration {
        special
    } else if life["fountain"] == true {
        "Fontaine".to_owned()
    } else if life["tour"] == true && live {
        "Visite guidée".to_owned()
    } else {
        format!("{count}   ·   {}", SKY[sky])
    };
    scene["crowd"]["label"] = json!(subtitle);
    let mut controls = vec![
        btn("−", "create.life.zoom", "out"),
        if lens {
            btn("Retour", "create.life.reset", "")
        } else {
            btn("Loupe", "create.life.zoom", "2.4")
        },
        btn("+", "create.life.zoom", "in"),
        btn(
            if life["map"] == true {
                "Fermer"
            } else {
                "Ville"
            },
            "create.life.map",
            "",
        ),
    ];
    if focus.is_some() && live && duo.is_none() {
        controls[0] = btn(
            if life["follow"] == true {
                "Arrêter"
            } else {
                "Suivre"
            },
            "create.life.follow",
            "",
        );
        controls.remove(2);
    }
    items.push(row(controls));
    if zoom > 1.001 {
        items.push(row([
            btn("←", "create.life.pan", "left"),
            btn("↑", "create.life.pan", "up"),
            btn("↓", "create.life.pan", "down"),
            btn("→", "create.life.pan", "right"),
        ]));
    }
    if let Some(id) = focus.filter(|i| Some(*i) != host && duo.is_none()) {
        items.push(btn(
            &format!(
                "Choisir {} comme Mii principal",
                label(&people(s)[id]["name"])
            ),
            "create.life.select",
            id,
        ));
    }
    if pages > 1 {
        items.push(row([
            btn("‹", "create.life.zone", (page + pages - 1) % pages),
            btn(
                &format!("Place {} / {pages}", page + 1),
                "create.life.zone",
                page,
            ),
            btn("›", "create.life.zone", (page + 1) % pages),
        ]));
    }
    if life["map"] == true {
        let mut places = vec![btn("Fontaine", "create.life.fountain", "")];
        if motion {
            if live {
                places.push(btn("Visite guidée", "create.life.tour", ""));
            }
            places.push(btn(
                if live { "Pause" } else { "Reprendre" },
                "create.life.pause",
                "",
            ));
        }
        items.push(row(places));
        items.push(btn(
            if life["expanded"] == true {
                "Réduire la place"
            } else {
                "Agrandir la place"
            },
            "create.life.expand",
            "",
        ));
        items.push(toggle(
            "Ouvrir Ma Plaza au démarrage",
            "create.life.landing",
            options["live"] == true,
        ));
        items.push(section("Ambiance de la ville"));
        items.push(tabs("create.life.weather", &SKY, selected_sky));
        items.push(tabs(
            "create.life.clock",
            &CLOCK,
            idx(&options["clock"]).min(3),
        ));
        items.push(section("Nombre de Mii par place"));
        items.push(row([25, 100, 250, 500].into_iter().map(|n| {
            let mut b = btn(&n.to_string(), "create.life.limit", n);
            b["selected"] = json!(n == limit);
            b
        })));
        items.push(text("La capacité de ta bibliothèque ne change pas. Touche un Mii pour le suivre, fais glisser la place pour l’explorer et pince pour zoomer."));
        shortcuts(items);
    }
}

fn relation(score: i32) -> &'static str {
    match score {
        90.. => "Inséparables",
        65..=89 => "Amis",
        0..=34 => "Rivaux",
        _ => "Voisins",
    }
}

fn trophy_count(s: &Value) -> usize {
    let points = idx(&s["db"]["points"]);
    [5, 15, 30].iter().filter(|&&limit| points >= limit).count()
}
fn badges(s: &Value) -> String {
    let total = idx(&s["db"]["points"]);
    if let Some((i, next)) = [5, 15, 30].iter().enumerate().find(|(_, n)| total < **n) {
        format!("{i} / 3 trophées   ·   Prochain à {next} étoiles")
    } else {
        "3 / 3 trophées   ·   Collection complète".to_owned()
    }
}

fn broadcast(s: &Value, today: i32, actor: &mut Value, items: &mut Vec<Value>) {
    let news = idx(&s["life"]["news"]) % 3;
    let events = s["db"]["moments"]
        .as_array()
        .into_iter()
        .flatten()
        .filter(|e| {
            e[3] == today
                && idx(&e[0]) < STORIES.len()
                && e[1] != e[2]
                && people(s).get(idx(&e[1])).is_some_and(active)
                && people(s).get(idx(&e[2])).is_some_and(active)
        })
        .nth(news);
    let details = if let Some(e) = events {
        let (i, a, b) = (idx(&e[0]), idx(&e[1]), idx(&e[2]));
        *actor = people(s)[a].clone();
        let mut visitor = people(s)[b].clone();
        actor["pose"] = json!([1, 0, 3, 2, 1, 3, 2][i]);
        visitor["pose"] = actor["pose"].clone();
        actor["guests"] = json!([visitor]);
        format!(
            "{} et {} {}",
            label(&people(s)[a]["name"]),
            label(&people(s)[b]["name"]),
            STORIES[i]
        )
    } else {
        let lines = [
            "a réussi à plier une pizza en forme de château.",
            "propose des cours de danse aux plantes du quartier.",
            "a battu le record de sieste dans un ascenseur.",
            "a confondu une répétition de théâtre avec une réunion de copropriété.",
            "a ouvert une boutique de chaussettes célibataires.",
            "annonce une pluie de confettis pour ce soir.",
            "a retrouvé ses clés dans une coupe de champion.",
        ];
        let mut residents = people(s).iter().filter(|p| active(p));
        let n = residents.clone().count().max(1);
        if let Some(host) = residents.nth((today as usize + news) % n) {
            *actor = host.clone();
        }
        let line = lines[(today as usize + news * 3 + idx(&actor["personality"])) % lines.len()];
        format!("Fiction du jour   ·   {} {}", label(&actor["name"]), line)
    };
    items.push(section(format!(
        "Plaza TV   ·   {:02}/{:02}   ·   Édition {} / 3",
        today % 100,
        (today / 100) % 100,
        news + 1
    )));
    items.push(text(details));
    items.push(btn("Sujet suivant  ›", "create.life.news", (news + 1) % 3));
}

pub(super) fn screen(s: &Value) -> Value {
    let (today, actual) = local_time();
    let hour = [actual, 12, 18, 23][idx(&s["db"]["settings"]["clock"]).min(3)];
    let tab = idx(&s["life"]["tab"]).min(4);
    let mut actor = person(s);
    let mut items = vec![tabs(
        "create.life.tab",
        &["Place", "Maison", "Caractère", "Journal", "Boutique"],
        tab,
    )];
    let daypart = match hour {
        0..=6 | 20..=23 => "night",
        17..=19 => "sunset",
        _ => "day",
    };
    let mut scene = json!({"height":250,"light":daypart,"pitch":10,"zoom":1.10});
    if tab != 3 && tab != 0 {
        items.push(pick(s));
    }
    let free = balance(s);
    let main = selected(s);
    let other = friend(s);
    if tab < 2 {
        let mut guests: Vec<Value> = Vec::new();
        if let (Some(a), Some(b)) = (main, other) {
            let mut mate = people(s)[b].clone();
            if let Some(obj) = mate.as_object_mut() {
                for key in ["stats", "closet", "raw"] {
                    obj.remove(key);
                }
            }
            let last = &s["life"]["last"];
            if idx(&last[0]) == a && idx(&last[1]) == b {
                let k = idx(&last[2]).min(3);
                actor["pose"] = json!([1, 0, 3, 2][k]);
                mate["pose"] = actor["pose"].clone();
                if k == 3 {
                    actor["mood"] = json!(1);
                    mate["mood"] = json!(1);
                }
            }
            if tab == 0 || s["life"]["invite"] == true {
                guests.push(mate);
            }
        }
        actor["diorama"] = json!(if tab == 0 { "square" } else { "room" });
        actor["guests"] = json!(guests);
        if tab == 0 {
            plaza(s, today, hour, &mut scene, &mut items);
            items.push(pick(s));
            let nearby = neighbors(s);
            let (page, pages) = district(s, &nearby);
            if people(s).len() > DISTRICT + 1 || !label(&s["life"]["query"]).is_empty() {
                items.push(json!({"type":"input","label":"Nom ou groupe","value":label(&s["life"]["query"]),"action":"create.life.search"}));
            }
            if pages > 1 {
                items.push(row([
                    btn("‹", "create.life.district", (page + pages - 1) % pages),
                    btn(
                        &format!("Quartier {} / {pages}", page + 1),
                        "create.life.district",
                        page,
                    ),
                    btn("›", "create.life.district", (page + 1) % pages),
                ]));
            }
            if let (Some(a), Some(b)) = (main, other) {
                let name = label(&people(s)[b]["name"]);
                items.push(section(format!(
                    "Avec {name}   ·   {} % d’entente",
                    affinity(s, a, b)
                )));
                let options = nearby
                    .iter()
                    .skip(page * DISTRICT)
                    .take(DISTRICT)
                    .map(|&i| {
                        let mut button = btn(label(&people(s)[i]["name"]), "create.life.friend", i);
                        button["selected"] = json!(i == b);
                        button
                    })
                    .collect::<Vec<_>>();
                items.push(json!({"type":"tabs","items":options}));
                items.push(grid(
                    ["Salut", "Visite", "Danse", "Fou rire"]
                        .iter()
                        .enumerate()
                        .map(|(k, n)| btn(n, "create.life.meet", k)),
                    2,
                ));
                items.push(row([
                    btn("Photo à deux", "create.life.duo", ""),
                    btn("Film à deux", "create.life.cinema", ""),
                ]));
                items.push(row([
                    btn("Fusion", "create.life.fusion", ""),
                    btn("Souvenirs", "create.life.history", 2),
                ]));
            } else if !label(&s["life"]["query"]).is_empty() {
                items.push(text("Aucun voisin ne correspond à la recherche."));
                items.push(btn("Afficher tous les quartiers", "create.life.search", ""));
            } else {
                items.push(text("Enregistre deux Mii pour organiser une rencontre."));
                items.push(cta("Créer un Mii", "go", "new", "plus"));
            }
            items.push(go(
                "Mii Party",
                "create.party",
                "arcade",
                "Cinq duels à partager",
            ));
            items.push(go("Arcade", "games", "arcade", "Gagner des étoiles"));
        } else {
            scene["light"] = json!("studio");
            items.push(section(badges(s)));
            let room: [usize; 4] = std::array::from_fn(|i| {
                idx(&actor["stats"][format!("room{i}")]).min(if i == 3 { 2 } else { 3 })
            });
            actor["room"] = json!(room);
            actor["trophies"] = json!(trophy_count(s));
            if main.is_some() {
                let opts: [&[&str]; 4] = [
                    &["Pêche", "Menthe", "Lilas", "Ciel"],
                    &["Acajou", "Miel", "Chêne", "Ardoise"],
                    &["Cerise", "Azur", "Mangue", "Jade"],
                    &["Lampe", "Plante", "Pouf"],
                ];
                for (i, key) in ["Murs", "Sol", "Salon", "Objet"].iter().enumerate() {
                    items.push(section(*key));
                    items.push(tabs(&format!("create.life.room{i}"), opts[i], room[i]));
                }
                if other.is_some() {
                    items.push(toggle(
                        "Inviter le voisin",
                        "create.life.invite",
                        s["life"]["invite"] == true,
                    ));
                }
                items.push(btn("Exporter la photo", "native.photo", ""));
            } else {
                items.push(text("Enregistre un Mii avant de décorer sa maison."));
            }
        }
    } else if tab == 2 {
        if let Some(a) = main {
            for (i, key) in ["Énergie", "Sociabilité", "Malice"].iter().enumerate() {
                items.push(slider(
                    key,
                    &format!("create.life.trait{i}"),
                    trait_value(&actor, i),
                    0,
                    100,
                ));
            }
            let mut ranking = people(s)
                .iter()
                .enumerate()
                .filter(|(i, p)| *i != a && active(p))
                .map(|(i, _)| (i, affinity(s, a, i)))
                .collect::<Vec<_>>();
            ranking.sort_by_key(|(_, score)| -score);
            if !ranking.is_empty() {
                items.push(section("Entente des voisins"));
            }
            for (i, score) in ranking.into_iter().take(10) {
                items.push(btn(
                    &format!(
                        "{}   ·   {}   ·   {score} %",
                        label(&people(s)[i]["name"]),
                        relation(score)
                    ),
                    "create.life.friend",
                    i,
                ));
            }
        } else {
            items.push(text("Enregistre ton Mii pour définir son caractère."));
        }
    } else if tab == 3 {
        scene["height"] = json!(164);
        broadcast(s, today, &mut actor, &mut items);
        items.push(section("Derniers souvenirs"));
        memories(s, &mut items);
    } else {
        let id = idx(&s["life"]["product"]).min(GOODS.len() - 1);
        actor = outfit(s, id);
        items.push(section(format!("{free} étoiles disponibles")));
        items.push(text(badges(s)));
        let season = 3 + ((today / 100 % 100) % 12 / 3) as usize;
        items.push(btn(
            &format!("Tenue de saison  ·  {}", GOODS[season].0),
            "create.life.product",
            season,
        ));
        items.push(tabs(
            "create.life.product",
            &GOODS.iter().map(|r| r.0).collect::<Vec<_>>(),
            id,
        ));
        let own = idx(&s["db"]["scores"][format!("item{id}")]) == 1;
        items.push(cta(
            if own {
                "Essayer sur une copie"
            } else {
                "Acheter pour 3 étoiles"
            },
            "create.life.buy",
            id,
            "star",
        ));
        if !own && free < 3 {
            items.push(go(
                "Gagner des étoiles",
                "games",
                "arcade",
                "Défis de l’arcade",
            ));
        }
        items.push(section("Défi du jour"));
        items.push(text(if s["db"]["scores"]["bonus"] == today {
            "Bonus de 2 étoiles récupéré."
        } else {
            "Gagne une partie à l’Arcade ou à Mii Party pour obtenir 2 étoiles."
        }));
        items.push(btn("Mes trophées", "create.life.tab", 1));
        if num(&s["db"]["scores"]["plaza_day"], 0) == today
            && num(&s["db"]["scores"]["bonus"], 0) != today
        {
            items.push(btn("Réclamer le bonus quotidien", "create.life.claim", ""));
        }
        challenges(s, today, &mut items);
    }
    if let Some(obj) = actor.as_object_mut() {
        for key in ["stats", "closet", "raw"] {
            obj.remove(key);
        }
    }
    scene["avatar"] = actor;
    let subtitle = scene["crowd"]["label"]
        .as_str()
        .map_or_else(|| format!("{free} étoiles"), str::to_owned);
    json!({"title":"Ma Plaza","subtitle":subtitle,"scene":scene,"items":items})
}
pub(super) fn day() -> i32 {
    local_time().0
}
pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    let value = arg_index(arg).unwrap_or(0);
    if !s["db"]["scores"].is_object() {
        s["db"]["scores"] = json!({});
    }
    match key {
        "map" => s["life"]["map"] = json!(s["life"]["map"] != true),
        "news" => s["life"]["news"] = json!(value % 3),
        "expand" => {
            s["life"]["expanded"] = json!(s["life"]["expanded"] != true);
            s["life"]["map"] = json!(false);
        }
        "landing" => {
            s["db"]["settings"]["live"] = json!(arg == "true");
            saved(s);
        }
        "reset" => reset(s),
        "pause" => {
            s["life"]["paused"] = json!(s["life"]["paused"] != true);
            s["life"]["tour"] = Value::Null;
            s["life"]["follow"] = Value::Null;
        }
        "fountain" | "tour" => {
            reset(s);
            s["life"][key] = json!(true);
            s["life"]["map"] = json!(false);
        }
        "follow" if focused(s).is_some() => {
            s["life"]["duo"] = Value::Null;
            s["life"]["follow"] = json!(s["life"]["follow"] != true);
        }
        "zoom" | "pan" => lens(s, key, arg),
        "zone" => {
            s["life"]["zone"] = json!(value);
            reset(s);
        }
        "weather" | "clock" | "limit" => {
            let (field, n) = match key {
                "clock" => ("clock", value.min(3)),
                "weather" => ("weather", value.min(5)),
                _ => {
                    s["life"]["zone"] = json!(0);
                    ("crowd_limit", value.clamp(2, crate::crowd::CAPACITY))
                }
            };
            s["db"]["settings"][field] = json!(n);
            saved(s);
        }
        "focus" if value >= DEMO && selected(s).is_none() => {
            notify(s, "Enregistre un premier Mii pour le suivre sur la place.")
        }
        "focus" if arg_index(arg).is_some() && people(s).get(value).is_some_and(active) => {
            reset(s);
            s["life"]["map"] = json!(false);
            s["life"]["focus"] = json!(value);
            s["life"]["query"] = Value::Null;
            if selected(s) != Some(value) {
                s["friend"] = json!(value);
            }
        }
        "select" if arg_index(arg).is_some() && people(s).get(value).is_some_and(active) => {
            let previous = selected(s);
            app::select(s, value);
            s["friend"] = json!(previous);
            s["studio"]["guests"] = json!([]);
            changed_person(s);
        }
        "guess" => {
            app::navigate(s, "games");
            games::update(s, "start", "0");
        }
        "tab" => {
            s["life"]["tab"] = json!(value.min(4));
            s["life"]["map"] = json!(false);
        }
        "product" => s["life"]["product"] = json!(value.min(GOODS.len() - 1)),
        "invite" => s["life"]["invite"] = json!(arg == "true"),
        "search" => {
            reset(s);
            s["life"]["query"] = json!(arg.trim().chars().take(32).collect::<String>());
            s["friend"] = Value::Null;
        }
        "district" => {
            let nearby = neighbors(s);
            if let Some(i) = nearby.get(value.saturating_mul(DISTRICT)) {
                reset(s);
                s["friend"] = json!(*i);
            }
        }
        "friend" if people(s).get(value).is_some_and(active) && Some(value) != selected(s) => {
            if s["life"]["tab"] == 2 {
                s["life"]["query"] = Value::Null;
            }
            reset(s);
            s["friend"] = json!(value);
            s["life"]["focus"] = json!(value);
            s["life"]["tab"] = json!(0);
        }
        "meet" if value < 4 => {
            meet(s, day(), value);
            if value == 1 {
                s["life"]["tab"] = json!(1);
                s["life"]["invite"] = json!(true);
            } else if let (Some(a), Some(_)) = (selected(s), friend(s)) {
                reset(s);
                s["life"]["focus"] = json!(a);
                s["life"]["duo"] = json!(true);
                s["life"]["gesture"] = json!([1, 0, 2, 3][value]);
            }
        }
        "history" => {
            s["life"]["tab"] = json!(3);
            s["life"]["history"] = json!(value.min(2));
        }
        "revisit" if value < 60 => {
            if let Some((kind, a, b, _)) = memory(s, value) {
                reset(s);
                app::select(s, a);
                s["friend"] = json!(b);
                s["studio"]["guests"] = json!([]);
                s["life"]["tab"] = json!(0);
                s["life"]["query"] = Value::Null;
                s["life"]["focus"] = json!(a);
                s["life"]["duo"] = json!(true);
                s["life"]["gesture"] = json!([1, 4, 2, 3, 1, 2, 5][kind]);
            }
        }
        "challenge" if value < CHALLENGES.len() => challenge(s, value),
        "cinema" => {
            if let (Some(a), Some(b)) = (selected(s), friend(s)) {
                cinema::duo(s, a, b);
            }
        }
        "duo" => {
            if let Some(b) = friend(s) {
                meet(s, day(), 4);
                s["studio"]["guests"] = json!([b]);
                s["studio"]["mode"] = json!(0);
                app::navigate(s, "photo");
            }
        }
        "fusion" => {
            if let Some(b) = friend(s) {
                s["friend"] = json!(b);
                app::navigate(s, "fusion");
            }
        }
        "room0" | "room1" | "room2" | "room3" | "trait0" | "trait1" | "trait2" => {
            if let Some(i) = selected(s) {
                let max = if key == "room3" {
                    2
                } else if key.starts_with("room") {
                    3
                } else {
                    100
                };
                stats(s, i)[key] = json!(value.min(max));
                if key == "trait0" {
                    s["db"]["people"][i]["personality"] = json!(if value >= 70 {
                        1
                    } else if value <= 30 {
                        4
                    } else {
                        3
                    });
                }
                app::select(s, i);
                saved(s);
            }
        }
        "buy" if value < GOODS.len() => {
            let name = format!("item{value}");
            if idx(&s["db"]["scores"][&name]) == 1 {
                let mut d = outfit(s, value);
                if let Some(o) = d.as_object_mut() {
                    for key in ["meme_id", "stats", "fav", "raw", "group", "closet", "trash"] {
                        o.remove(key);
                    }
                }
                app::update(s, "import", &d.to_string());
            } else if balance(s) >= 3 {
                let spent = num(&s["db"]["scores"]["spent"], 0);
                s["db"]["scores"]["spent"] = json!(spent.saturating_add(3));
                s["db"]["scores"][name] = json!(1);
                saved(s);
                notify(s, "Tenue débloquée");
            } else {
                notify(s, "Gagne des étoiles à l’arcade.");
            }
        }
        "claim"
            if num(&s["db"]["scores"]["plaza_day"], 0) == day()
                && num(&s["db"]["scores"]["bonus"], 0) != day() =>
        {
            s["db"]["scores"]["bonus"] = json!(day());
            s["db"]["points"] = json!(num(&s["db"]["points"], 0)
                .saturating_add(2)
                .min(1_000_000_000));
            saved(s);
            notify(s, "Deux étoiles gagnées");
        }
        _ => {}
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn districts_have_no_artificial_library_limit() {
        let mut s = app::initial("");
        s["db"]["people"] = json!((0..501)
            .map(|i| json!({"name":format!("Membre {i}"),"trash":i==31}))
            .collect::<Vec<_>>());
        app::select(&mut s, 0);
        s["route"] = json!("life");
        update(&mut s, "district", "62");
        assert_eq!(friend(&s), Some(498));
        let page = screen(&s);
        assert_eq!(
            page["scene"]["avatar"]["guests"].as_array().unwrap().len(),
            1
        );
        update(&mut s, "search", "Membre 500");
        assert_eq!(friend(&s), Some(500));
        assert_eq!(neighbors(&s), vec![500]);
        update(&mut s, "search", "Membre 31");
        assert!(!neighbors(&s).contains(&31));
    }

    fn duo_state() -> Value {
        let mut s = app::initial("");
        s["db"]["people"] =
            json!([app::data::starter(0),app::data::starter(1),{"name":"Corbeille","trash":true}]);
        app::select(&mut s, 0);
        s["route"] = json!("life");
        s
    }

    #[test]
    fn plaza_population_excludes_demos_trash_and_other_districts() {
        let mut s = duo_state();
        s["db"]["people"] = json!([{"name":"Absent","trash":true}]);
        let empty = screen(&s);
        assert_eq!(empty["scene"]["crowd"]["population"], 0);
        assert_eq!(empty["scene"]["crowd"]["count"], 5);
        // Distinct residents can have identical names.
        s["db"]["people"] = json!(vec![json!({"name":"Alex"}); 506]);
        app::select(&mut s, 0);
        update(&mut s, "limit", "500");
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 500);
        update(&mut s, "zone", "1");
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 6);
        update(&mut s, "focus", "500");
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 6);
        update(&mut s, "focus", "0");
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 7);
        update(&mut s, "reset", "");
        for resident in s["db"]["people"]
            .as_array_mut()
            .unwrap()
            .iter_mut()
            .skip(15)
        {
            resident["trash"] = json!(true);
        }
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 15);
        s["db"]["people"][15]["trash"] = json!(false);
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 16);
    }

    #[test]
    fn plaza_music_only_follows_the_foreground_roster() {
        let mut s = duo_state();
        for (key, arg) in [
            ("focus", "0"),
            ("follow", ""),
            ("zoom", "2.1"),
            ("pan", "0.25,-0.5"),
            ("pause", ""),
            ("map", ""),
        ] {
            update(&mut s, key, arg);
            assert_eq!(screen(&s)["scene"]["crowd"]["population"], 2);
        }
        for tab in ["1", "2", "3", "4"] {
            update(&mut s, "tab", tab);
            assert!(screen(&s)["scene"].get("crowd").is_none());
        }
        update(&mut s, "tab", "0");
        assert_eq!(screen(&s)["scene"]["crowd"]["population"], 2);
    }

    #[test]
    fn lens_camera_navigation_and_roster_respect_saves() {
        let mut s = duo_state();
        let db = s["db"].clone();
        let cfg = screen(&s);
        let before = &cfg["scene"]["crowd"];
        assert_eq!(before["count"], 2);
        assert!(before.get("people").is_none());
        assert_eq!(before["live"], true);
        update(&mut s, "focus", "1");
        update(&mut s, "follow", "");
        let chosen = screen(&s);
        let current = &chosen["scene"]["crowd"];
        assert_eq!(current["focus"], 1);
        assert_eq!(current["follow"], true);
        assert_eq!(current["cache"], before["cache"]);
        assert!(back(&mut s));
        assert!(!back(&mut s));
        update(&mut s, "focus", "2");
        assert!(focused(&s).is_none());
        update(&mut s, "zoom", "2.1");
        update(&mut s, "pan", "0.25,-0.5");
        assert!(s["life"]["pan"][0].as_f64().unwrap() > 0.);
        let valid = s["life"].clone();
        update(&mut s, "pan", "NaN,2.0");
        update(&mut s, "zoom", "inf");
        assert_eq!(s["life"], valid);
        assert!(back(&mut s));
        update(&mut s, "pause", "");
        let paused = screen(&s);
        assert_eq!(paused["scene"]["crowd"]["live"], false);
        assert_eq!(s["db"], db);
        update(&mut s, "clock", "3");
        update(&mut s, "weather", "4");
        let page = screen(&s);
        assert_eq!(page["scene"]["light"], "night");
        assert_eq!(page["scene"]["crowd"]["weather"], 4);
        assert_eq!(page["scene"]["crowd"]["cache"], before["cache"]);
        s["db"]["people"][0]["hair"] = json!(76);
        assert_ne!(screen(&s)["scene"]["crowd"]["cache"], before["cache"]);
    }

    #[test]
    fn no_library_truncation_and_no_speed_dependent_social_rewards() {
        let mut s = duo_state();
        let points = s["db"]["points"].clone();
        let today = day();
        record_encounter(&mut s, today, 1, 0);
        record_encounter(&mut s, today, 0, 1);
        record_encounter(&mut s, today, 2, 1);
        assert_eq!(bonus(&s, 0, 1), 2);
        assert_eq!(bonus(&s, 2, 1), 0);
        assert_eq!(s["db"]["points"], points);
        for kind in 1..=6 {
            meet_pair(&mut s, today, kind, 0, 1);
            meet_pair(&mut s, today, kind, 1, 0);
        }
        assert_eq!(s["db"]["moments"].as_array().unwrap().len(), 6);
        for i in 0..5 {
            challenge(&mut s, i);
            challenge(&mut s, i);
        }
        assert_eq!(idx(&s["db"]["points"]), idx(&points) + 5);
        assert_eq!(trophy_count(&s), 1);
        let before = s["db"]["moments"].clone();
        update(&mut s, "history", "2");
        assert!(screen(&s)["items"]
            .to_string()
            .contains("create.life.revisit"));
        update(&mut s, "revisit", "0");
        assert_eq!(screen(&s)["scene"]["crowd"]["duo"], 1);
        assert_eq!(before, s["db"]["moments"]);
        s["db"]["people"] = json!((0..1001)
            .map(|id| json!({"name":format!("Mii {id}")}))
            .collect::<Vec<_>>());
        update(&mut s, "zone", "0");
        assert_eq!(screen(&s)["scene"]["crowd"]["count"], 500);
        update(&mut s, "zone", "2");
        assert_eq!(screen(&s)["scene"]["crowd"]["count"], 1);
        update(&mut s, "focus", "932");
        assert_eq!(screen(&s)["scene"]["crowd"]["focus"], 932);
        assert_eq!(people(&s).len(), 1001);
    }

    #[test]
    fn weather_birthdays_house_and_photo_challenge() {
        let mut s = duo_state();
        let mut a = app::data::starter(0);
        a["birthday"] = json!("1/3");
        let date = 20260301;
        assert!(event(date, &[(0, &a)]).unwrap().contains("anniversaire"));
        assert_eq!(weather(date, 13, 0, true), 5);
        assert_eq!(weather(date, 13, 3, true), 3);
        update(&mut s, "tab", "1");
        let mut metrics = Vec::new();
        for n in [0, 5, 15, 30] {
            s["db"]["points"] = json!(n);
            let page = screen(&s);
            let mut meshes = Vec::new();
            decor::append(&mut meshes, &page["scene"]["avatar"], 0.);
            let vertices = meshes.iter().map(|p| p.vertices.len()).sum::<usize>();
            metrics.push(vertices);
            assert!(meshes.iter().all(|p| p
                .indices
                .iter()
                .all(|i| (*i as usize) < p.vertices.len() / 8)));
        }
        assert!(metrics.windows(2).all(|p| p[1] > p[0]));
        update(&mut s, "duo", "");
        assert_eq!(s["route"], "photo");
        assert!(ready(&s, 2, day()));
        assert_eq!(s["studio"]["guests"], json!([1]));
    }
}
