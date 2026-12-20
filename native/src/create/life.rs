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

fn utc() -> (i32, u64) {
    let seconds = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs();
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
fn blend(s: &Value, a: usize, b: usize) -> Value {
    let mut d = app::prepare(&people(s)[a]);
    let other = app::prepare(&people(s)[b]);
    for key in [
        "hair",
        "island_hair",
        "legacy_hair",
        "island_front",
        "island_back",
        "hair_color",
        "brow_color",
        "iris",
        "flip",
        "tips",
        "mouth",
        "island_mouth",
        "mouth_y",
        "mouth_size",
        "mouth_tall",
        "lip",
        "hide_lipstick",
        "color",
        "outfit",
        "shirt",
        "glasses",
        "glasses3d",
        "frame",
        "glass_size",
        "glass_y",
    ] {
        d[key] = other[key].clone();
        if let Some(map) = d["custom"].as_object_mut() {
            if other["custom"][key].is_string() {
                map.insert(key.into(), other["custom"][key].clone());
            } else {
                map.remove(key);
            }
        }
    }
    d["name"] = json!("Fusion");
    d["raw"] = json!("");
    if let Some(o) = d.as_object_mut() {
        for key in ["meme_id", "fav", "group", "trash", "stats", "closet"] {
            o.remove(key);
        }
    }
    d
}
fn memories(s: &Value, items: &mut Vec<Value>) {
    let mut count = 0;
    if let Some(rows) = s["db"]["moments"].as_array() {
        for e in rows.iter().take(60) {
            let (i, a, b, day) = (idx(&e[0]), idx(&e[1]), idx(&e[2]), idx(&e[3]));
            if i >= STORIES.len()
                || a == b
                || !people(s).get(a).is_some_and(active)
                || !people(s).get(b).is_some_and(active)
            {
                continue;
            }
            let (first, second) = (&people(s)[a], &people(s)[b]);
            items.push(text(format!(
                "{:02}/{:02}   ·   {} et {} {}",
                day % 100,
                (day / 100) % 100,
                label(&first["name"]),
                label(&second["name"]),
                STORIES[i]
            )));
            count += 1;
        }
    }
    if count == 0 {
        items.push(text(
            "Salue un voisin dans l’onglet Place pour ajouter un premier souvenir.",
        ));
    }
}
pub(super) fn screen(s: &Value) -> Value {
    let (today, hour) = utc();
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
    if tab != 3 {
        items.push(pick(s));
    }
    let free = balance(s);
    let main = selected(s);
    let other = friend(s);
    if tab < 2 {
        let mut guests: Vec<Value> = Vec::new();
        if let (Some(a), Some(b)) = (main, other) {
            let mut mate = people(s)[b].clone();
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
                    btn("Fusion", "create.life.fusion", ""),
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
            let room: [usize; 4] = std::array::from_fn(|i| {
                idx(&actor["stats"][format!("room{i}")]).min(if i == 3 { 2 } else { 3 })
            });
            actor["room"] = json!(room);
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
                    &format!("{}   ·   {score} %", label(&people(s)[i]["name"])),
                    "create.life.friend",
                    i,
                ));
            }
        } else {
            items.push(text("Enregistre ton Mii pour définir son caractère."));
        }
    } else if tab == 3 {
        scene["height"] = json!(164);
        items.push(section("Derniers souvenirs"));
        memories(s, &mut items);
    } else {
        let id = idx(&s["life"]["product"]).min(GOODS.len() - 1);
        actor = outfit(s, id);
        items.push(section(format!("{free} étoiles disponibles")));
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
        if num(&s["db"]["scores"]["plaza_day"], 0) == today
            && num(&s["db"]["scores"]["bonus"], 0) != today
        {
            items.push(btn("Réclamer le bonus quotidien", "create.life.claim", ""));
        }
    }
    scene["avatar"] = actor;
    json!({"title":"Ma Plaza","subtitle":format!("{free} étoiles"),"scene":scene,"items":items})
}
pub(super) fn day() -> i32 {
    utc().0
}
pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    let value = arg_index(arg).unwrap_or(0);
    if !s["db"]["scores"].is_object() {
        s["db"]["scores"] = json!({});
    }
    match key {
        "tab" => s["life"]["tab"] = json!(value.min(4)),
        "product" => s["life"]["product"] = json!(value.min(GOODS.len() - 1)),
        "invite" => s["life"]["invite"] = json!(arg == "true"),
        "search" => {
            s["life"]["query"] = json!(arg.trim().chars().take(32).collect::<String>());
            s["friend"] = Value::Null;
        }
        "district" => {
            let nearby = neighbors(s);
            if let Some(i) = nearby.get(value.saturating_mul(DISTRICT)) {
                s["friend"] = json!(*i);
            }
        }
        "friend" if people(s).get(value).is_some_and(active) && Some(value) != selected(s) => {
            if s["life"]["tab"] == 2 {
                s["life"]["query"] = Value::Null;
            }
            s["friend"] = json!(value);
            s["life"]["tab"] = json!(0);
        }
        "meet" if value < 4 => {
            meet(s, day(), value);
            if value == 1 {
                s["life"]["tab"] = json!(1);
                s["life"]["invite"] = json!(true);
            }
        }
        "duo" => {
            if let Some(b) = friend(s) {
                s["studio"]["guests"] = json!([b]);
                s["studio"]["mode"] = json!(0);
                app::navigate(s, "photo");
            }
        }
        "fusion" => {
            if let (Some(a), Some(b)) = (selected(s), friend(s)) {
                let joined = blend(s, a, b);
                app::update(s, "import", &joined.to_string());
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
}
