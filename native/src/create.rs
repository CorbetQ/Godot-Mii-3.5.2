//! Native recreation, photo and animation workspaces.
//! Camera state, guest lists and games are ephemeral. Only deliberate saves,
//! achievements, relationships and the draft animation enter plaza.json.
use crate::{app, Part};
use serde_json::{json, Value};

mod animation;
mod cast;
mod cinema;
mod decor;
mod games;
pub(crate) mod life;
mod party;
pub mod pose;
mod studio;
pub fn pose(avatar: &mut Value, track: &Value, elapsed: f32) {
    let offset = num(&track["offset"], 0).clamp(0, 1000) as f32
        * idx(&track["duration"]).min(12) as f32
        / 1000.;
    let elapsed = elapsed + offset;
    pose::apply(avatar, track, elapsed);
    if track["guest"].is_object() && avatar["guests"][0].is_object() {
        pose::apply(&mut avatar["guests"][0], &track["guest"], elapsed);
    }
    cinema::speak(avatar, track, elapsed);
}

pub(crate) fn custom_meme(avatar: &Value, id: usize, clip: usize) -> Value {
    let mut scene = cast::tableau(id.min(39));
    let mut d = avatar.clone();
    let track = cinema::gesture(clip.min(23));
    pose::apply(&mut d, &track, 0.42);
    scene["avatar"] = d;
    scene
}

/// Apply camera motion only to an explicit film preview or export.
pub fn camera(cfg: &Value, elapsed: f32) -> Option<Value> {
    let kind = idx(&cfg["camera"]);
    if !matches!(kind, 1 | 2) {
        return None;
    }
    let t = (elapsed / 3.).clamp(0., 1.);
    let ease = t * t * (3. - 2. * t);
    let mut scene = cfg.clone();
    if kind == 1 {
        scene["yaw"] = json!(num(&cfg["yaw"], 0) as f32 + (ease - 0.5) * 40.);
    } else {
        scene["zoom"] = json!(1.0 + ease * 0.28);
    }
    Some(scene)
}

fn num(v: &Value, default: i32) -> i32 {
    v.as_f64()
        .filter(|n| n.trunc() == *n && n.abs() < i32::MAX as f64)
        .map_or(default, |n| n as i32)
}
fn idx(v: &Value) -> usize {
    num(v, 0).max(0) as usize
}
fn arg_index(arg: &str) -> Option<usize> {
    arg.parse().ok()
}
fn label(v: &Value) -> &str {
    v.as_str().unwrap_or("")
}
fn btn(label: &str, action: &str, arg: impl ToString) -> Value {
    json!({"type":"button","label":label,"action":action,"arg":arg.to_string()})
}
fn cta(label: &str, action: &str, arg: impl ToString, icon: &str) -> Value {
    let mut b = btn(label, action, arg);
    b["primary"] = json!(true);
    b["icon"] = json!(icon);
    b
}
fn go(label: &str, route: &str, icon: &str, detail: &str) -> Value {
    json!({"type":"button","label":label,"action":"go","arg":route,"icon":icon,"detail":detail})
}
fn text(body: impl ToString) -> Value {
    json!({"type":"text","label":body.to_string()})
}
fn section(body: impl ToString) -> Value {
    json!({"type":"section","label":body.to_string()})
}
fn slider(label: &str, action: &str, value: i32, min: i32, max: i32) -> Value {
    json!({"type":"slider","label":label,"action":action,"value":value.clamp(min,max),"min":min,"max":max})
}
fn tabs(action: &str, labels: &[&str], selected: usize) -> Value {
    let buttons: Vec<_> = labels
        .iter()
        .enumerate()
        .map(|(i, name)| {
            let mut b = btn(name, action, i);
            b["selected"] = json!(i == selected);
            b
        })
        .collect();
    json!({"type":"tabs","items":buttons})
}
fn row(items: impl IntoIterator<Item = Value>) -> Value {
    json!({"type":"row","items":items.into_iter().collect::<Vec<_>>()})
}
fn grid(items: impl IntoIterator<Item = Value>, cols: usize) -> Value {
    json!({"type":"grid","columns":cols,"items":items.into_iter().collect::<Vec<_>>()})
}
fn toggle(name: &str, action: &str, on: bool) -> Value {
    json!({"type":"toggle","label":name,"action":action,"value":on})
}
fn saved(s: &mut Value) {
    s["dirty"] = json!(true);
}
fn notify(s: &mut Value, msg: impl ToString) {
    s["toast"] = json!(msg.to_string());
}

fn people(s: &Value) -> &[Value] {
    s["db"]["people"].as_array().map_or(&[], Vec::as_slice)
}
fn active(p: &Value) -> bool {
    p.is_object() && p["trash"] != true
}
fn selected(s: &Value) -> Option<usize> {
    let list = people(s);
    let at = num(&s["db"]["selected"], -1);
    if at >= 0 && list.get(at as usize).is_some_and(active) {
        Some(at as usize)
    } else {
        list.iter().position(active)
    }
}
fn person(s: &Value) -> Value {
    if let Some(i) = selected(s) {
        return people(s)[i].clone();
    }
    if s["avatar"].is_object() {
        return s["avatar"].clone();
    }
    app::data::starter(4)
}
fn pick(s: &Value) -> Value {
    let name = person(s)["name"].as_str().unwrap_or("Mii").to_string();
    if people(s).iter().filter(|p| active(p)).take(2).count() < 2 {
        return go(&name, "library", "library", "Choisir dans la bibliothèque");
    }
    row([
        btn("‹", "create.person", "-1"),
        btn(&name, "go", "library"),
        btn("›", "create.person", "1"),
    ])
}
fn cycle(s: &mut Value, forward: bool) {
    let Some(current) = selected(s) else { return };
    let all = people(s);
    for step in 1..all.len() {
        let next = if forward {
            (current + step) % all.len()
        } else {
            (current + all.len() - step) % all.len()
        };
        if active(&all[next]) {
            app::select(s, next);
            s["studio"]["guests"] = json!([]);
            s["friend"] = Value::Null;
            saved(s);
            return;
        }
    }
}

pub fn screen(s: &Value) -> Value {
    match label(&s["route"]) {
        "photo" => studio::screen(s),
        "create.cinema" => cinema::screen(s),
        "animation" => animation::screen(s),
        "life" => life::screen(s),
        "games" => games::screen(s),
        "create.party" => party::screen(s),
        _ => json!({
            "title":"Temps libre",
            "subtitle":format!("{} étoiles",num(&s["db"]["points"],0)),
            "scene":{"avatar":person(s),"light":"day","height":182},
            "items":[
                go("Studio photo","photo","photo","Portrait, groupe et lumières"),
                go("Animations","animation","body","Créer et jouer des poses"),
                go("Cinéma","create.cinema","gallery","Monter un film de neuf secondes"),
                go("Ma Plaza","life","home","Rencontres, journal et collection"),
                go("Arcade","games","arcade","Jeux et défis"),
                go("Dressing","dressing","closet","Changer de tenue")
            ]
        }),
    }
}
pub fn update(s: &mut Value, action: &str, arg: &str) {
    if action == "back" {
        if s["route"] == "photo" && studio::back(s) {
            return;
        }
        if s["route"] == "life" && life::back(s) {
            return;
        }
        if s["route"] == "create.cinema" && cinema::back(s) {
            return;
        }
        if s["route"] == "create.party" && s["party"].is_object() {
            s["party"] = Value::Null;
        } else if s["route"] == "games" && s["game"].is_object() {
            s["game"] = Value::Null;
        } else {
            s["playing"] = json!(false);
            s["film"]["playing"] = json!(false);
            app::update(s, "back", "");
        }
    } else if action == "create.person" {
        cycle(s, arg == "1");
        if s["route"] == "life" {
            life::changed_person(s);
        }
    } else if let Some(key) = action.strip_prefix("create.photo.") {
        studio::update(s, key, arg)
    } else if let Some(key) = action.strip_prefix("create.anim.") {
        animation::update(s, key, arg)
    } else if let Some(key) = action.strip_prefix("create.life.") {
        life::update(s, key, arg)
    } else if let Some(key) = action.strip_prefix("create.film.") {
        cinema::update(s, key, arg)
    } else if let Some(key) = action.strip_prefix("create.party.") {
        party::update(s, key, arg)
    } else if action == "create.game.tick" && s["route"] == "create.party" {
        party::update(s, "tick", arg)
    } else if action == "create.game.tick" && s["route"] == "create.cinema" {
        cinema::update(s, "tick", arg)
    } else if let Some(key) = action.strip_prefix("create.game.") {
        games::update(s, key, arg)
    }
}

/// Build a small group in one static batch. Vertices and normals are rotated
/// together. No recurring animation work is scheduled for a group shot.
pub fn group(
    parts: &mut Vec<Part>,
    avatar: &Value,
    read: &dyn Fn(&str) -> Option<Vec<u8>>,
    cache: &crate::model::Cache,
) {
    let Some(guests) = avatar["guests"].as_array() else {
        return;
    };
    if parts.is_empty() {
        return;
    }
    let mut low = f32::INFINITY;
    let mut high = f32::NEG_INFINITY;
    for v in parts.iter().flat_map(|p| p.vertices.chunks_exact(8)) {
        low = low.min(v[1]);
        high = high.max(v[1]);
    }
    let h = high - low;
    if !h.is_finite() || h < 0.0001 {
        return;
    }
    let n = 1 + guests.len().min(4);
    // Stagger the back row on a shallow arc. The selected subject stays central.
    let layout: &[(f32, f32)] = match n {
        1 => &[(0., 0.)],
        2 => &[(-0.26, 0.), (0.26, 0.)],
        3 => &[(0., 0.), (-0.48, -0.23), (0.48, -0.23)],
        4 => &[(-0.23, 0.), (0.23, 0.), (-0.67, -0.3), (0.67, -0.3)],
        _ => &[
            (0., 0.),
            (-0.44, -0.21),
            (0.44, -0.21),
            (-0.88, -0.44),
            (0.88, -0.44),
        ],
    };
    let mut start = 0;
    for (i, &(x, z)) in layout.iter().enumerate() {
        if i > 0 {
            let other = &guests[i - 1];
            if !other.is_object() {
                continue;
            }
            parts.extend(crate::model::build_cached(other, read, Some(cache)));
        }
        let performer = if i == 0 { avatar } else { &guests[i - 1] };
        let rotation = num(&performer["turn"], 0).clamp(-180, 180) as f32;
        let (sin, cos) = (rotation.to_radians() - x * 0.4).sin_cos();
        let x = x + num(&performer["offset_x"], 0).clamp(-100, 100) as f32 * 0.008;
        let z = z + num(&performer["offset_z"], 0).clamp(-100, 100) as f32 * 0.008;
        for part in &mut parts[start..] {
            for p in part.vertices.chunks_exact_mut(8) {
                let (vx, vz) = (p[0], p[2]);
                let (nx, nz) = (p[3], p[5]);
                p[0] = vx * cos + vz * sin + x * h;
                p[2] = -vx * sin + vz * cos + z * h;
                p[3] = nx * cos + nz * sin;
                p[5] = -nx * sin + nz * cos;
            }
        }
        start = parts.len();
    }
    decor::append(parts, avatar, low);
}

#[cfg(test)]
mod tests {
    use super::*;
    pub(super) fn roster(n: usize) -> Value {
        let mut s = app::initial("");
        s["db"]["people"] = json!((0..n).map(app::fresh).collect::<Vec<_>>());
        app::select(&mut s, 0);
        s
    }
    #[test]
    fn studio_groups_are_reversible_and_never_mutate_mii() {
        let mut s = roster(7);
        let before = s["db"].clone();
        s["route"] = json!("photo");
        for i in 0..7 {
            update(&mut s, "create.photo.guest", &i.to_string());
        }
        update(&mut s, "create.photo.pose", "3");
        update(&mut s, "create.photo.mood", "4");
        assert_eq!(
            screen(&s)["scene"]["avatar"]["guests"]
                .as_array()
                .unwrap()
                .len(),
            4
        );
        update(&mut s, "create.photo.mode", "2");
        let page = screen(&s);
        assert_eq!(page["scene"]["view"], "head");
        assert!(page["scene"]["avatar"]["guests"].is_null());
        update(&mut s, "create.photo.mode", "0");
        assert_eq!(
            screen(&s)["scene"]["avatar"]["guests"]
                .as_array()
                .unwrap()
                .len(),
            4
        );
        update(&mut s, "create.photo.backdrop", "3");
        assert_eq!(screen(&s)["scene"]["background"], "art/set2.webp");
        update(&mut s, "create.photo.quiet", "true");
        assert!(screen(&s)["scene"]["background"].is_null());
        assert_eq!(s["db"], before);
    }
    #[test]
    fn saved_clip_does_not_change_with_draft() {
        let mut s = roster(1);
        s["route"] = json!("animation");
        update(&mut s, "create.anim.preset", "0");
        update(&mut s, "create.anim.at", "500");
        update(&mut s, "create.anim.v1", "135");
        update(&mut s, "create.anim.save", "0");
        update(&mut s, "create.anim.v1", "16");
        update(&mut s, "create.anim.save", "0");
        assert_eq!(pose::sample(&s["db"]["sequences"][0], 500)[1], 135);
        assert_eq!(pose::sample(&s["db"]["pose_work"], 500)[1], 16);
        update(&mut s, "create.anim.replace", "0");
        assert_eq!(pose::sample(&s["db"]["sequences"][0], 500)[1], 16);
        update(&mut s, "create.anim.play", "");
        assert!(pose::valid(&screen(&s)["scene"]["track"]));
        update(&mut s, "back", "");
        assert_eq!(s["playing"], false);
    }
    #[test]
    fn friends_are_local_and_awarded_once() {
        let mut s = roster(3);
        s["route"] = json!("life");
        s["db"]["people"][1]["trash"] = json!(true);
        update(&mut s, "create.life.meet", "0");
        update(&mut s, "create.life.meet", "0");
        assert_eq!(s["db"]["moments"].as_array().unwrap().len(), 1);
        assert_eq!(s["db"]["people"][0]["stats"]["friend_2"], 3);
        update(&mut s, "create.life.tab", "1");
        update(&mut s, "create.life.room2", "2");
        assert_eq!(screen(&s)["scene"]["avatar"]["room"][2], 2);
        s["db"]["points"] = json!(5);
        update(&mut s, "create.life.buy", "2");
        update(&mut s, "create.life.buy", "2");
        assert_eq!(s["db"]["scores"]["spent"], 3);
    }
    #[test]
    fn dioramas_are_finite_and_batched() {
        for d in ["square", "room"] {
            let mut list = Vec::new();
            decor::append(&mut list, &json!({"diorama":d}), 0.);
            assert!(!list.is_empty() && list.len() < 16);
            for p in list {
                assert!(p.vertices.iter().all(|n| n.is_finite()));
                assert!(p
                    .indices
                    .iter()
                    .all(|&id| (id as usize) < p.vertices.len() / 8));
            }
        }
    }
}
