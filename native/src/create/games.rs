//! Finite rounds. A single delayed command advances timed puzzles. Menus,
//! paused games and all turn-based games have no refresh timer.
use super::*;
use std::time::{SystemTime, UNIX_EPOCH};

use crate::app::data::ARCADE_NAMES as TITLES;
const RULES: [&str; 6] = [
    "Retrouve le visage montré",
    "Retourne les paires de cartes",
    "Touche les bulles + et évite les pièges",
    "40 scènes et leurs Mii à gagner",
    "Répète la suite de notes",
    "Arrête le curseur sur la cible",
];
const GOALS: [[usize; 3]; 6] = [
    [3, 5, 7],
    [3, 4, 6],
    [8, 12, 16],
    [5, 10, 40],
    [3, 5, 7],
    [5, 8, 12],
];
const NOTES: [&str; 4] = ["Do", "Mi", "Sol", "Do +"];

pub(super) struct Dice(u64);
impl Dice {
    pub(super) fn new() -> Self {
        Self(
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_nanos() as u64
                | 1,
        )
    }
    pub(super) fn roll(&mut self, n: usize) -> usize {
        let mut x = self.0;
        x ^= x << 13;
        x ^= x >> 7;
        x ^= x << 17;
        self.0 = x;
        x as usize % n
    }
    pub(super) fn mix<T>(&mut self, values: &mut [T]) {
        for i in (1..values.len()).rev() {
            values.swap(self.roll(i + 1), i);
        }
    }
}
fn level(s: &Value) -> usize {
    idx(&s["difficulty"]).min(2)
}
fn record(game: usize, level: usize) -> String {
    format!("{} {}", TITLES[game], level + 1)
}
fn portrait(s: &Value, i: usize) -> Value {
    let mut m = people(s)
        .iter()
        .filter(|p| active(p))
        .nth(i)
        .cloned()
        .unwrap_or_else(|| app::data::starter(i));
    m["color"] = json!(i % 12);
    m["outfit"] = app::data::outfit();
    m["shirt"] = json!(0);
    m["pose"] = json!(0);
    if let Some(colors) = m["custom"].as_object_mut() {
        colors.remove("color");
    }
    m
}

fn next_quiz(g: &mut Value, rng: &mut Dice) {
    let target = idx(&g["order"][idx(&g["round"])]);
    let mut other: Vec<_> = (0..40).filter(|&x| x != target).collect();
    rng.mix(&mut other);
    other.truncate(3);
    other.push(target);
    rng.mix(&mut other);
    g["choices"] = json!(other);
    g["target"] = json!(target);
    g["answer"] = Value::Null;
}
fn start(s: &mut Value, game: usize, rng: &mut Dice) {
    let lv = level(s);
    let goal = GOALS[game][lv];
    let mut g = json!({"id":game,"goal":goal,"score":0,"errors":0,"round":0,"lives":4,"cursor":0});
    match game {
        0 => {
            // A consistent outfit differentiates duplicate faces in the same round.
            let mut ids = (0..[4, 6, 8][lv]).collect::<Vec<_>>();
            rng.mix(&mut ids);
            g["target"] = json!(rng.roll(ids.len()));
            g["deck"] = json!(ids);
        }
        1 => {
            let mut ids = (0..goal).chain(0..goal).collect::<Vec<_>>();
            rng.mix(&mut ids);
            g["deck"] = json!(ids);
            g["open"] = json!([]);
            g["first"] = json!(-1);
        }
        2 => g["target"] = json!(rng.roll(6)),
        3 => {
            let mut order = (0..40).collect::<Vec<_>>();
            rng.mix(&mut order);
            order.truncate(goal);
            g["order"] = json!(order);
            next_quiz(&mut g, rng);
        }
        4 => {
            g["sequence"] = json!([rng.roll(4), rng.roll(4)]);
            g["phase"] = json!("listen");
        }
        _ => {
            g["target"] = json!(2 + rng.roll(5));
            g["step"] = json!(1);
        }
    }
    s["game"] = g;
}

fn finish(s: &mut Value, won: bool) {
    if s["game"]["done"].is_boolean() {
        return;
    }
    let lv = level(s);
    let game = idx(&s["game"]["id"]);
    let points = idx(&s["game"]["score"]) * 100;
    let score = points.saturating_sub(idx(&s["game"]["errors"]) * 5);
    let stars = if won { (lv + 1) * 5 } else { 0 };
    let key = record(game, lv);
    if !s["db"]["scores"].is_object() {
        s["db"]["scores"] = json!({});
    }
    let best = idx(&s["db"]["scores"][&key]).max(score);
    s["db"]["scores"][key] = json!(best);
    if let Some(i) = selected(s) {
        let stats = &mut s["db"]["people"][i]["stats"];
        if !stats.is_object() {
            *stats = json!({});
        }
        let title = TITLES[game];
        stats[title] = json!(idx(&stats[title]).max(score));
    }
    s["db"]["points"] = json!((idx(&s["db"]["points"]) + stars).min(1_000_000_000));
    if won {
        s["db"]["scores"]["plaza_day"] = json!(life::day());
    }
    s["game"]["done"] = json!(won);
    s["game"]["points"] = json!(score);
    s["game"]["stars"] = json!(stars);
    s["game"]["record"] = json!(best);
    saved(s);
}
fn miss(g: &mut Value) {
    g["lives"] = json!(idx(&g["lives"]).saturating_sub(1));
    g["errors"] = json!(idx(&g["errors"]) + 1);
}
fn gain(g: &mut Value) {
    g["score"] = json!(idx(&g["score"]) + 1);
}

pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    if s["route"] != "games" {
        return;
    }
    let mut dice = Dice::new();
    let value = arg_index(arg).unwrap_or(usize::MAX);
    match key {
        "level" if value < 3 && !s["game"].is_object() => {
            s["difficulty"] = json!(value);
            return;
        }
        "start" if value < 6 => {
            start(s, value, &mut dice);
            return;
        }
        "quit" => {
            s["game"] = Value::Null;
            return;
        }
        _ => {}
    }
    let g = &mut s["game"];
    if !g.is_object() || g["done"].is_boolean() {
        return;
    }
    if key == "pause" {
        g["pause"] = json!(g["pause"] != true);
        return;
    }
    if g["pause"] == true {
        return;
    }
    let target = idx(&g["target"]);
    let goal = idx(&g["goal"]);
    let game = idx(&g["id"]);
    let cursor = idx(&g["cursor"]);
    let len = g["deck"].as_array().map_or(0, Vec::len);
    match (game, key) {
        (0, "hit") if value < len => {
            if value == target {
                gain(g);
                g["target"] = json!((target + 1 + dice.roll(len - 1)) % len);
            } else {
                miss(g);
            }
        }
        (1, "hit") if value < len && g["wrong"] != true => {
            let first = num(&g["first"], -1);
            if first == value as i32
                || g["open"]
                    .as_array()
                    .is_some_and(|v| v.contains(&json!(value)))
            {
                return;
            }
            if first < 0 {
                g["first"] = json!(value);
            } else if g["deck"][value] == g["deck"][first as usize] {
                gain(g);
                g["first"] = json!(-1);
                g["open"]
                    .as_array_mut()
                    .unwrap()
                    .extend([json!(first), json!(value)]);
            } else {
                g["wrong"] = json!(true);
                g["second"] = json!(value);
                g["errors"] = json!(idx(&g["errors"]) + 1);
            }
        }
        (1, "tick") if g["wrong"] == true => {
            g["wrong"] = json!(false);
            g["first"] = json!(-1);
        }
        (2, "hit" | "tick") => {
            if key == "hit" && value == target {
                gain(g);
            } else {
                miss(g);
            }
            g["target"] = json!((target + 1 + dice.roll(5)) % 6);
        }
        (3, "hit") if value < 4 && g["answer"].is_null() => {
            let hit = g["choices"][value] == target;
            if hit {
                gain(g);
            }
            g["answer"] = json!(value);
            let reward = if hit { cast::award(s, target) } else { "Raté" };
            s["game"]["reward"] = json!(reward);
            return;
        }
        (3, "next") if !g["answer"].is_null() => {
            let round = idx(&g["round"]) + 1;
            if round == goal {
                let won = idx(&g["score"]) * 5 >= goal * 3;
                finish(s, won);
                return;
            }
            g["round"] = json!(round);
            next_quiz(g, &mut dice);
        }
        (4, "tick") if g["phase"] == "listen" => {
            let n = g["sequence"].as_array().unwrap().len();
            if cursor + 1 < n {
                g["cursor"] = json!(cursor + 1);
            } else {
                g["phase"] = json!("echo");
                g["cursor"] = json!(0);
            }
        }
        (4, "hit") if value < 4 && g["phase"] == "echo" => {
            let hit = g["sequence"][cursor] == value;
            if hit && cursor + 1 < g["sequence"].as_array().unwrap().len() {
                g["cursor"] = json!(cursor + 1);
            } else {
                if hit {
                    gain(g);
                    g["sequence"]
                        .as_array_mut()
                        .unwrap()
                        .push(json!(dice.roll(4)));
                } else {
                    miss(g);
                }
                g["phase"] = json!("listen");
                g["cursor"] = json!(0);
            }
        }
        (5, "tick") => {
            let step = if cursor == 8 {
                -1
            } else if cursor == 0 {
                1
            } else {
                num(&g["step"], 1)
            };
            g["cursor"] = json!(cursor as i32 + step);
            g["step"] = json!(step);
        }
        (5, "hit") => {
            if cursor == target {
                gain(g);
            } else {
                miss(g);
            }
            g["target"] = json!(2 + (target + 4 + dice.roll(4)) % 5);
        }
        _ => return,
    }
    let won = idx(&g["score"]) >= goal;
    if won || idx(&g["lives"]) == 0 {
        finish(s, won);
    }
}

pub(super) fn screen(s: &Value) -> Value {
    let g = &s["game"];
    let lv = level(s);
    if !g.is_object() {
        let mut items = vec![tabs(
            "create.game.level",
            &["Facile", "Normal", "Expert"],
            lv,
        )];
        items.push(go(
            "Mii Party",
            "create.party",
            "arcade",
            "Cinq duels sur le même téléphone",
        ));
        items.push(go(
            "Mes mèmes",
            "share.memes",
            "gallery",
            "Créer, jouer et échanger des packs",
        ));
        for i in [3, 0, 1, 2, 4, 5] {
            let mut b = btn(TITLES[i], "create.game.start", i);
            b["icon"] = json!(["face", "library", "star", "gallery", "music", "center"][i]);
            let best = idx(&s["db"]["scores"][record(i, lv)]);
            b["detail"] = json!(if best == 0 {
                RULES[i].to_string()
            } else {
                format!("{}   ·   Record {best}", RULES[i])
            });
            items.push(b);
        }
        let count = (1..=40)
            .filter(|id| {
                people(s)
                    .iter()
                    .any(|a| active(a) && idx(&a["meme_id"]) == *id)
            })
            .count();
        return json!({"title":"Arcade","subtitle":format!("{count} / 40 Mii de mèmes"),"items":items});
    }
    let game = idx(&g["id"]);
    let score = idx(&g["score"]);
    let goal = idx(&g["goal"]);
    let target = idx(&g["target"]);
    let cursor = idx(&g["cursor"]);
    let mut items = Vec::new();
    let mut page = json!({"id":format!("games.{game}"),"title":TITLES[game]});
    let state = if game == 3 {
        format!(
            "Scène {} / {goal}   ·   {score} trouvés",
            idx(&g["round"]) + 1
        )
    } else if game == 1 {
        format!(
            "{score} / {goal} paires   ·   {} erreurs",
            idx(&g["errors"])
        )
    } else {
        format!("{score} / {goal}   ·   {} vies", idx(&g["lives"]))
    };
    page["subtitle"] = json!(state);
    if let Some(won) = g["done"].as_bool() {
        let mut actor = person(s);
        actor["pose"] = json!(if won { 2 } else { 0 });
        page["scene"] = json!({"avatar":actor,"height":190,"light":"day"});
        items.extend([
            section(if won { "Bravo !" } else { "Bien tenté !" }),
            text(format!(
                "{} points   ·   {} étoiles   ·   Record {}",
                idx(&g["points"]),
                idx(&g["stars"]),
                idx(&g["record"])
            )),
            cta("Rejouer", "create.game.start", game, "rotate"),
            btn("Retour à l’arcade", "create.game.quit", ""),
        ]);
    } else if g["pause"] == true {
        items.extend([
            section("Partie en pause"),
            cta("Reprendre", "create.game.pause", "", "arcade"),
            btn("Quitter", "create.game.quit", ""),
        ]);
    } else {
        match game {
            0 | 1 => {
                let deck = g["deck"].as_array().unwrap();
                if game == 0 {
                    page["scene"] = json!({"avatar":portrait(s,idx(&deck[target])),"height":149});
                } else if g["wrong"] == true {
                    page["delay_ms"] = json!(850);
                }
                let cards = deck.iter().enumerate().map(|(i, id)| {
                    let open = g["open"]
                        .as_array()
                        .is_some_and(|set| set.contains(&json!(i)));
                    let visible = game == 0
                        || open
                        || num(&g["first"], -1) == i as i32
                        || (g["wrong"] == true && i == idx(&g["second"]));
                    let mut b = btn(
                        if visible {
                            if open {
                                "✓"
                            } else {
                                "Choisir"
                            }
                        } else {
                            "?"
                        },
                        "create.game.hit",
                        i,
                    );
                    if visible {
                        b["avatar"] = portrait(s, idx(id));
                        b["view"] = json!("body");
                    } else {
                        b["icon"] = json!("brand");
                    }
                    b["selected"] = json!(open);
                    b
                });
                items.push(grid(
                    cards,
                    if deck.len() <= 4 {
                        2
                    } else if deck.len() % 3 == 0 {
                        3
                    } else {
                        4
                    },
                ));
            }
            2 => {
                page["delay_ms"] = json!([1450, 1100, 820][lv]);
                items.push(section("Touche le + avant qu’il disparaisse"));
                items.push(grid(
                    (0..6).map(|i| {
                        let mut b = btn(if i == target { "+" } else { "×" }, "create.game.hit", i);
                        b["primary"] = json!(i == target);
                        b
                    }),
                    2,
                ));
            }
            3 => {
                page["scene"] = cast::tableau(target);
                items.push(grid(
                    (0..4).map(|i| {
                        let id = idx(&g["choices"][i]);
                        let prefix = if g["answer"].is_null() {
                            ""
                        } else if id == target {
                            "✓ "
                        } else if idx(&g["answer"]) == i {
                            "× "
                        } else {
                            ""
                        };
                        let mut b = btn(
                            &format!("{prefix}{}", cast::TITLES[id]),
                            "create.game.hit",
                            i,
                        );
                        b["selected"] = json!(!g["answer"].is_null() && id == target);
                        b
                    }),
                    2,
                ));
                if !g["answer"].is_null() {
                    items.push(cta(
                        &format!(
                            "{}   ·   {}",
                            label(&g["reward"]),
                            if idx(&g["round"]) + 1 == goal {
                                "Résultats"
                            } else {
                                "Suivant"
                            }
                        ),
                        "create.game.next",
                        "",
                        "star",
                    ));
                }
            }
            4 => {
                let listen = g["phase"] == "listen";
                let note = idx(&g["sequence"][cursor]);
                if listen {
                    page["delay_ms"] = json!([940, 740, 570][lv]);
                    page["tone"] = json!(note);
                    page["tone_id"] = json!(format!("{score}-{cursor}-{}", idx(&g["errors"])));
                }
                let n = g["sequence"].as_array().unwrap().len();
                items.push(section(format!(
                    "{}   ·   {} / {n}",
                    if listen { "Écoute" } else { "À toi" },
                    cursor + 1
                )));
                items.push(grid(
                    NOTES.iter().enumerate().map(|(i, n)| {
                        let mut b = btn(n, "create.game.hit", i);
                        b["primary"] = json!(listen && i == note);
                        b
                    }),
                    2,
                ));
            }
            _ => {
                page["delay_ms"] = json!([340, 250, 180][lv]);
                let marks = (0..9)
                    .map(|i| {
                        if cursor == i && target == i {
                            "◉"
                        } else if i == cursor {
                            "●"
                        } else if i == target {
                            "◎"
                        } else {
                            "○"
                        }
                    })
                    .collect::<Vec<_>>()
                    .join(" ");
                items.extend([
                    section(&marks),
                    text("Arrête le point noir au centre du double cercle."),
                    cta("Stop !", "create.game.hit", "", "center"),
                ]);
            }
        }
        items.push(btn("Pause", "create.game.pause", ""));
    }
    page["items"] = json!(items);
    page
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn personal_best_survives_another_round() {
        let mut s = app::initial("");
        s["db"]["people"] = json!([app::fresh(0), app::fresh(1)]);
        app::select(&mut s, 1);
        for score in [4, 2] {
            s["game"] = json!({"id":1,"score":score});
            finish(&mut s, true);
        }
        assert_eq!(s["db"]["people"][1]["stats"][TITLES[1]], 400);
        assert!(s["db"]["people"][0]["stats"].is_null());
        app::update(&mut s, "profile", "1");
        assert!(app::screen(&s)
            .to_string()
            .contains("Mémoire express   ·   400"));
    }
    #[test]
    fn every_arcade_round_completes_and_pays_once() {
        let mut s = app::initial("");
        s["route"] = json!("games");
        for game in 0..6 {
            update(&mut s, "start", &game.to_string());
            update(&mut s, "pause", "");
            assert!(screen(&s)["delay_ms"].is_null());
            let paused = s.clone();
            update(&mut s, "tick", "");
            assert_eq!(s, paused);
            update(&mut s, "pause", "");
            for _ in 0..150 {
                if s["game"]["done"].is_boolean() {
                    break;
                }
                let g = &s["game"];
                let target = idx(&g["target"]);
                let cursor = idx(&g["cursor"]);
                let page = screen(&s);
                let mut key = "hit";
                let value = match game {
                    1 => {
                        let deck = g["deck"].as_array().unwrap();
                        let first = num(&g["first"], -1);
                        deck.iter()
                            .enumerate()
                            .find(|(i, id)| {
                                !g["open"].as_array().unwrap().contains(&json!(i))
                                    && (first < 0
                                        || (*i != first as usize && deck[first as usize] == **id))
                            })
                            .unwrap()
                            .0
                    }
                    3 => {
                        if g["answer"].is_null() {
                            g["choices"]
                                .as_array()
                                .unwrap()
                                .iter()
                                .position(|v| v == target)
                                .unwrap()
                        } else {
                            key = "next";
                            0
                        }
                    }
                    4 => {
                        if g["phase"] == "listen" {
                            key = "tick";
                            0
                        } else {
                            idx(&g["sequence"][cursor])
                        }
                    }
                    5 if cursor != target => {
                        key = "tick";
                        0
                    }
                    _ => target,
                };
                if key == "tick" {
                    assert!(page["delay_ms"].is_number());
                }
                update(&mut s, key, &value.to_string());
            }
            assert_eq!(s["game"]["done"], true, "game {game}");
            update(&mut s, "tick", "");
            update(&mut s, "hit", "0");
            assert_eq!(s["db"]["points"], (game + 1) * 5);
            assert!(screen(&s)["delay_ms"].is_null());
        }
    }
}
