//! Pass-and-play duels. Both players get the same five generated challenges.
//! No input timestamps depend on a second device or a network service.
use super::*;

const GAMES: [(&str, &str, &str); 5] = [
    (
        "Course d’obstacles",
        "Saute au passage de la haie sur le repère.",
        "body",
    ),
    ("Bowling", "Lance la boule au centre de la piste.", "center"),
    (
        "Calcul express",
        "Trouve la somme en moins de cinq secondes.",
        "plus",
    ),
    (
        "Réflexes",
        "Attends le signal avant de toucher le bouton.",
        "star",
    ),
    (
        "Piste de danse",
        "Répète la direction quand le point arrive au centre.",
        "music",
    ),
];
const ARROWS: [&str; 4] = ["←", "→", "↑", "↓"];

fn participants(s: &Value) -> [Value; 2] {
    let first = person(s);
    let mut second = life::friend(s)
        .map(|id| people(s)[id].clone())
        .unwrap_or_else(|| app::data::starter(0));
    if second == first {
        second = app::data::starter(2);
    }
    [first, second]
}
fn menu(s: &Value) -> Value {
    let players = participants(s);
    let mut host = players[0].clone();
    host["guests"] = json!([players[1]]);
    let mut items =
        vec![section(format!("{} et {}",label(&players[0]["name"]),label(&players[1]["name"]))),
        text("Cinq essais chacun. Passe le téléphone au deuxième joueur après ton dernier essai.")];
    for (i, (name, desc, icon)) in GAMES.iter().enumerate() {
        let mut b = btn(name, "create.party.start", i);
        b["icon"] = json!(icon);
        b["detail"] = json!(desc);
        items.push(b);
    }
    items.push(go(
        "Choisir son voisin",
        "life",
        "home",
        "Adversaire de la place",
    ));
    json!({"title":"Mii Party","subtitle":"Duel sur un téléphone","scene":{"avatar":host,"height":186,"light":"day"},"items":items})
}
fn challenges() -> Value {
    let mut rng = games::Dice::new();
    let mut rounds = Vec::new();
    for _ in 0..5 {
        let a = 3 + rng.roll(25);
        let b = 5 + rng.roll(20);
        let mut choices = vec![a + b];
        while choices.len() < 4 {
            let value = (a + b + 1 + rng.roll(15)).saturating_sub(8);
            if !choices.contains(&value) {
                choices.push(value);
            }
        }
        rng.mix(&mut choices);
        rounds.push(json!({"a":a,"b":b,"choices":choices,"arrow":rng.roll(4),"start":rng.roll(4),"wait":1100+rng.roll(1900)}));
    }
    json!(rounds)
}
fn cursor(r: &Value, tick: usize, kind: usize) -> usize {
    match kind {
        0 => 9usize.saturating_sub(tick + idx(&r["start"]) / 2),
        1 => {
            let pos = (tick + idx(&r["start"])) % 16;
            pos.min(16 - pos)
        }
        _ => tick,
    }
}
/// Scores are normalized to 100 for all five challenges.
fn evaluate(kind: usize, tick: usize, r: &Value, choice: usize) -> usize {
    let distance = cursor(r, tick, kind).abs_diff(4);
    match kind {
        0 => 100usize.saturating_sub(40 * distance),
        1 => 100usize.saturating_sub(25 * distance),
        2 if choice < 4 && idx(&r["choices"][choice]) == idx(&r["a"]) + idx(&r["b"]) => 100,
        3 if tick == 1 => 100,
        4 if choice == idx(&r["arrow"]) => 100usize.saturating_sub(55 * distance),
        _ => 0,
    }
}
fn bank(s: &mut Value) {
    let game = idx(&s["party"]["id"]);
    let points = &s["party"]["scores"];
    let best = idx(&points[0]).max(idx(&points[1]));
    if !s["db"]["scores"].is_object() {
        s["db"]["scores"] = json!({});
    }
    let key = format!("party{game}");
    s["db"]["scores"][&key] = json!(best.max(idx(&s["db"]["scores"][&key])));
    if best > 0 {
        s["db"]["points"] = json!((idx(&s["db"]["points"]) + 2).min(1_000_000_000));
        s["db"]["scores"]["plaza_day"] = json!(life::day());
    }
    if life::friend(s).is_some() {
        life::meet(s, life::day(), 6);
    }
    saved(s);
}
pub(super) fn update(s: &mut Value, key: &str, arg: &str) {
    if s["route"] != "create.party" {
        return;
    }
    let n = arg_index(arg).unwrap_or(usize::MAX);
    if key == "quit" {
        s["party"] = Value::Null;
        return;
    }
    if key == "start" && n < GAMES.len() {
        s["party"] = json!({"id":n,"players":participants(s),"rounds":challenges(),"turn":0,"round":0,
            "scores":[0,0],"tick":0,"state":"ready"});
        return;
    }
    let g = &mut s["party"];
    if !g.is_object() {
        return;
    }
    let round = idx(&g["round"]);
    let game = idx(&g["id"]);
    let turn = idx(&g["turn"]);
    let tick = idx(&g["tick"]);
    match (label(&g["state"]), key) {
        ("ready", "go") => {
            g["tick"] = json!(0);
            g["state"] = json!("play");
        }
        ("scored", "next") => {
            g["tick"] = json!(0);
            if round < 4 {
                g["round"] = json!(round + 1);
                g["state"] = json!("play");
            } else if turn == 0 {
                g["round"] = json!(0);
                g["turn"] = json!(1);
                g["state"] = json!("ready");
            } else {
                g["state"] = json!("done");
                bank(s);
            }
        }
        ("play", "tick" | "answer") => {
            let last = [8, 15, 0, 1, 8][game];
            if key == "tick" && tick < last {
                g["tick"] = json!(tick + 1);
                return;
            }
            let amount = if key == "tick" {
                0
            } else {
                evaluate(game, tick, &g["rounds"][round], n)
            };
            g["last"] = json!(amount);
            g["scores"][turn] = json!(idx(&g["scores"][turn]) + amount);
            g["state"] = json!("scored");
        }
        _ => {}
    }
}
pub(super) fn screen(s: &Value) -> Value {
    let g = &s["party"];
    if !g.is_object() {
        return menu(s);
    }
    let id = idx(&g["id"]);
    let round = idx(&g["round"]);
    let r = &g["rounds"][round];
    let tick = idx(&g["tick"]);
    let turn = idx(&g["turn"]);
    let player = &g["players"][turn];
    let name = label(&player["name"]);
    let mut page = json!({"title":GAMES[id].0,"subtitle":format!("J{} · {name}   ·   {}/5   ·   {} pts",turn+1,round+1,idx(&g["scores"][turn])),
        "scene":{"avatar":player,"height":176,"light":"day"}});
    let mut items = Vec::new();
    match label(&g["state"]) {
        "ready" => {
            items.push(section(format!("Au tour de {name}")));
            items.push(text(GAMES[id].1));
            items.push(cta("Commencer", "create.party.go", "", "arcade"));
        }
        "play" => {
            let pos = cursor(r, tick, id);
            let delay = match id {
                0 => 260,
                1 => 240,
                2 => 5000,
                3 if tick == 0 => idx(&r["wait"]),
                3 => 760,
                _ => 300,
            };
            page["delay_ms"] = json!(delay);
            match id {
                2 => {
                    items.push(section(format!("{} + {} = ?", idx(&r["a"]), idx(&r["b"]))));
                    items.push(grid(
                        (0..4).map(|i| {
                            btn(&idx(&r["choices"][i]).to_string(), "create.party.answer", i)
                        }),
                        2,
                    ));
                }
                3 => {
                    items.push(section(if tick == 0 {
                        "Patience…"
                    } else {
                        "Maintenant !"
                    }));
                    items.push(cta("Toucher", "create.party.answer", "0", "center"));
                }
                _ => {
                    let marks = (0..9)
                        .map(|i| match (i == pos, i == 4) {
                            (true, true) => "◉",
                            (true, false) => "●",
                            (false, true) => "◎",
                            _ => "○",
                        })
                        .collect::<Vec<_>>()
                        .join(" ");
                    items.push(section(marks));
                    if id == 4 {
                        items.push(section(ARROWS[idx(&r["arrow"])]));
                        items.push(row(ARROWS
                            .iter()
                            .enumerate()
                            .map(|(i, a)| btn(a, "create.party.answer", i))));
                    } else {
                        items.push(cta(
                            if id == 0 { "Sauter" } else { "Lancer" },
                            "create.party.answer",
                            "0",
                            "arcade",
                        ));
                    }
                }
            }
        }
        "scored" => {
            let score = idx(&g["last"]);
            page["scene"]["avatar"]["pose"] = json!(if score > 0 { 2 } else { 0 });
            items.push(section(format!("+ {score} points")));
            if id == 2 {
                items.push(text(format!(
                    "{} + {} = {}",
                    idx(&r["a"]),
                    idx(&r["b"]),
                    idx(&r["a"]) + idx(&r["b"])
                )));
            }
            items.push(cta(
                if round < 4 {
                    "Essai suivant"
                } else if turn == 0 {
                    "Passer le téléphone"
                } else {
                    "Résultat"
                },
                "create.party.next",
                "",
                "arcade",
            ));
        }
        _ => {
            let a = idx(&g["scores"][0]);
            let b = idx(&g["scores"][1]);
            page["subtitle"] = json!("Résultat du duel");
            page["scene"]["avatar"] = g["players"][usize::from(b > a)].clone();
            page["scene"]["avatar"]["pose"] = json!(2);
            let one = label(&g["players"][0]["name"]);
            let two = label(&g["players"][1]["name"]);
            items.push(section(if a == b {
                "Égalité".to_string()
            } else {
                format!("Bravo, {} !", if a > b { one } else { two })
            }));
            items.push(text(format!("{one}   ·   {a} pts\n{two}   ·   {b} pts")));
            if a.max(b) > 0 {
                items.push(text("Deux étoiles gagnées"));
            }
            items.push(cta("Rejouer", "create.party.start", id, "rotate"));
        }
    }
    items.push(btn("Retour aux duels", "create.party.quit", ""));
    page["items"] = json!(items);
    page
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn identical_duels_and_single_settlement() {
        let mut s = super::super::tests::roster(2);
        s["route"] = json!("create.party");
        for game in 0..5 {
            update(&mut s, "start", &game.to_string());
            let rounds = s["party"]["rounds"].clone();
            for turn in 0..2 {
                assert!(screen(&s)["delay_ms"].is_null());
                assert_eq!(s["party"]["turn"], turn);
                assert_eq!(s["party"]["rounds"], rounds);
                update(&mut s, "go", "");
                for i in 0..5 {
                    let r = &rounds[i];
                    let (tick, n) = match game {
                        2 => (
                            0,
                            r["choices"]
                                .as_array()
                                .unwrap()
                                .iter()
                                .position(|v| idx(v) == idx(&r["a"]) + idx(&r["b"]))
                                .unwrap(),
                        ),
                        3 => (1, 0),
                        4 => (4, idx(&r["arrow"])),
                        _ => ((0..9).find(|&t| cursor(r, t, game) == 4).unwrap(), 0),
                    };
                    assert!(screen(&s)["delay_ms"].is_number());
                    for _ in 0..tick {
                        update(&mut s, "tick", "");
                    }
                    update(&mut s, "answer", &n.to_string());
                    assert!(screen(&s)["delay_ms"].is_null());
                    assert_eq!(s["party"]["last"], 100);
                    update(&mut s, "next", "");
                }
            }
            update(&mut s, "next", "");
            assert_eq!(s["party"]["state"], "done");
            assert_eq!(s["db"]["points"], (game + 1) * 2);
        }
        assert_eq!(s["db"]["moments"].as_array().unwrap().len(), 1);
    }
}
