//! Application state for the native mobile shell. Only db crosses the save
//! boundary. Navigation, selection previews and undo buffers are ephemeral.
use serde_json::{json, Value};
mod book;
mod catalogue;
pub mod data;
mod editor;
mod fabric;
mod fusion;
mod help;
pub(crate) mod pieces;
mod settings;
mod tools;
mod ui;
pub use data::{fresh, prepare, valid_avatar, valid_db, KEYS, MAX_VALUES};
use data::{integer, merge_defaults, num, options, starter, text};

fn people(s: &Value) -> &[Value] {
    s["db"]["people"].as_array().map_or(&[], Vec::as_slice)
}
fn active(p: &Value) -> bool {
    p.is_object() && p["trash"] != true
}
fn idx(v: &Value) -> Option<usize> {
    integer(v).and_then(|i| i.try_into().ok())
}
fn dirty(s: &mut Value) {
    s["dirty"] = json!(true);
}
fn toast(s: &mut Value, msg: &str) {
    s["toast"] = json!(msg)
}
fn has_draft(s: &Value) -> bool {
    s["db"]["draft"].as_object().is_some_and(|m| !m.is_empty())
}
fn index(s: &Value) -> Option<usize> {
    idx(&s["index"]).filter(|&i| people(s).get(i).is_some_and(active))
}
fn show_active(s: &mut Value, at: Option<usize>) {
    s["avatar"] = at
        .map(|i| prepare(&people(s)[i]))
        .unwrap_or_else(|| starter(4));
    s["index"] = at.map_or(json!(-1), |i| json!(i));
}
fn reset_active(s: &mut Value) {
    let at = idx(&s["db"]["selected"])
        .filter(|&i| people(s).get(i).is_some_and(active))
        .or_else(|| people(s).iter().position(active));
    show_active(s, at);
}
pub fn select(s: &mut Value, i: usize) {
    if !people(s).get(i).is_some_and(active) {
        return;
    }
    show_active(s, Some(i));
    if s["db"]["selected"] != i {
        s["db"]["selected"] = json!(i);
        dirty(s)
    }
}

pub fn initial(db: &str) -> Value {
    let saved = serde_json::from_str::<Value>(db)
        .ok()
        .filter(Value::is_object)
        .unwrap_or_else(|| json!({}));
    from_db(saved)
}

pub(crate) fn from_db(mut saved: Value) -> Value {
    let mut defaults = options();
    settings::extend(&mut defaults);
    // Do not reserialize through a closed schema. Backups also contain studio,
    // arcade, relationship data and fields added by future versions.
    if saved["settings"].is_object() {
        settings::extend(&mut saved["settings"]);
    }
    merge_defaults(
        &mut saved,
        json!({"version":1,"people":[],"scores":{},"points":0,"settings":defaults,
        "looks":[],"draft":{},"draft_index":-1,"selected":-1,"moments":[],"levels":[]}),
    );
    for k in ["people", "looks"] {
        if !saved[k].is_array() {
            saved[k] = json!([])
        }
    }
    if !saved["settings"].is_object() {
        saved["settings"] = options();
        settings::extend(&mut saved["settings"]);
    }
    let mut state = json!({"route":"home","trail":[],"dirty":false,"index":-1,"undo":[],"redo":[],
        "locks":{},"tab":0,"query":"","filter":"all","sort":false,"page":0,"ward":0,"feature":"island_face","yaw":0,"zoom":1.0,
        "settings_tab":"main","edit_page":0,"demo":4,"view_index":-1});
    state["db"] = saved;
    reset_active(&mut state);
    state
}

fn enter(s: &mut Value, target: &str) {
    if s["route"] == target {
        return;
    }
    if target == "home" {
        s["trail"] = json!([]);
    } else {
        let last = s["route"].take();
        if let Some(trail) = s["trail"].as_array_mut() {
            if let Some(at) = trail.iter().rposition(|r| r == target) {
                trail.truncate(at);
            } else {
                if trail.len() >= 32 {
                    trail.remove(0);
                }
                trail.push(last);
            }
        }
    }
    s["route"] = json!(target);
    if target == "settings" {
        s["settings_tab"] = json!("main");
    }
}
fn pop(s: &mut Value) {
    s["route"] = s["trail"]
        .as_array_mut()
        .and_then(Vec::pop)
        .unwrap_or_else(|| json!("home"));
}
fn clear_draft(s: &mut Value) {
    s["db"]["draft"] = json!({});
    s["db"]["draft_index"] = json!(-1);
    dirty(s);
}
fn draft(s: &mut Value) {
    s["db"]["draft"] = s["avatar"].clone();
    s["db"]["draft_index"] = s["index"].clone();
    dirty(s);
}
fn open_editor(s: &mut Value, d: Value, i: Option<usize>, target: &str) {
    s["avatar"] = prepare(&d);
    s["index"] = i.map_or(json!(-1), |i| json!(i));
    for k in ["undo", "redo"] {
        s[k] = json!([]);
    }
    s["locks"] = json!({});
    s["editor_views"] = json!({});
    s["tab_views"] = json!({});
    s["pattern.fill"] = json!(false);
    s["pattern.mirror"] = json!(false);
    s["fabric_pending"] = json!(false);
    for k in ["edit_page", "tab", "ward", "yaw", "ink"] {
        s[k] = json!(0);
    }
    s["zoom"] = json!(1.0);
    s["feature"] = json!(if target == "dressing" {
        "look"
    } else {
        "island_face"
    });
    editor::jump(s);
    s["confirm"] = Value::Null;
    s["pending"] = Value::Null;
    s["destination"] = Value::Null;
    s["origin"] = json!(target);
    enter(s, target);
    draft(s);
}
fn begin(s: &mut Value, d: Value, i: Option<usize>, target: &str) {
    if has_draft(s) {
        s["pending"] = json!({"d":d,"i":i,"target":target});
        s["confirm"] = json!("replace");
    } else {
        open_editor(s, d, i, target);
    }
}
fn resume(s: &mut Value, target: &str) {
    if !has_draft(s) {
        return;
    }
    let i = idx(&s["db"]["draft_index"]).filter(|&n| people(s).get(n).is_some_and(active));
    open_editor(s, s["db"]["draft"].clone(), i, target);
}
fn editing(s: &Value) -> bool {
    matches!(text(&s["route"]), "editor" | "dressing")
}
pub fn navigate(s: &mut Value, target: &str) {
    if target.is_empty() || target == s["route"] {
        return;
    }
    if editing(s) {
        if matches!(target, "editor" | "dressing") {
            editor::switch(s, target);
        } else {
            s["confirm"] = json!("leave");
            s["destination"] = json!(target);
        }
        return;
    }
    if matches!(target, "editor" | "dressing") {
        if has_draft(s) && (idx(&s["db"]["draft_index"]) == index(s) || s["route"] == "home") {
            resume(s, target);
        } else {
            begin(s, s["avatar"].clone(), index(s), target);
        }
        return;
    }
    if target == "fusion" {
        fusion::start(s);
    }
    if target == "home" {
        reset_active(s)
    }
    enter(s, target)
}

fn leave(s: &mut Value, keep: bool) {
    if keep {
        draft(s);
        toast(s, "Brouillon enregistré");
    } else {
        clear_draft(s);
        toast(s, "Brouillon supprimé");
    }
    s["confirm"] = Value::Null;
    s["undo"] = json!([]);
    s["redo"] = json!([]);
    let dest = s["destination"].take();
    pop(s);
    reset_active(s);
    if let Some(route) = dest.as_str() {
        navigate(s, route);
    }
}
fn back(s: &mut Value) {
    if !s["confirm"].is_null() {
        s["confirm"] = Value::Null;
        s["pending"] = Value::Null;
        s["piece_candidates"] = Value::Null;
        s["destination"] = Value::Null;
        return;
    }
    match text(&s["route"]) {
        "home" => s["effect"] = json!({"action":"native.exit","arg":""}),
        "settings" if s["settings_tab"] == "tracks" => s["settings_tab"] = json!("sound"),
        "settings" if s["settings_tab"] != "main" => s["settings_tab"] = json!("main"),
        "dressing" if s["origin"] == "editor" => navigate(s, "editor"),
        "editor" if s["origin"] == "dressing" => navigate(s, "dressing"),
        "editor" | "dressing" => {
            s["confirm"] = json!("leave");
            s["destination"] = Value::Null;
        }
        _ => pop(s),
    }
}
fn valid_birthday(value: &str) -> bool {
    if value.is_empty() {
        return true;
    }
    let Some((a, b)) = value.split_once('/') else {
        return false;
    };
    if a.len() > 2 || b.len() > 2 || !a.bytes().chain(b.bytes()).all(|b| b.is_ascii_digit()) {
        return false;
    }
    let Ok(day) = a.parse::<u8>() else {
        return false;
    };
    let Ok(month) = b.parse::<usize>() else {
        return false;
    };
    day > 0
        && [0, 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
            .get(month)
            .is_some_and(|&len| day <= len)
}
fn commit(s: &mut Value) {
    let mut d = s["avatar"].clone();
    if text(&d["name"]).trim().is_empty() {
        return toast(s, "Choisis un prénom dans Profil.");
    }
    if !valid_birthday(text(&d["birthday"])) {
        return toast(s, "Anniversaire attendu au format JJ/MM.");
    }
    if !valid_avatar(&d) {
        return toast(s, "Vérifie les champs du profil avant d’enregistrer.");
    }
    let i = index(s).unwrap_or_else(|| people(s).len());
    if let Some(old) = people(s).get(i) {
        for k in ["fav", "trash", "stats", "closet", "group"] {
            if let Some(v) = old.get(k) {
                d[k] = v.clone()
            }
        }
    } else {
        d["fav"] = json!(false);
        d["trash"] = json!(false);
        d["stats"] = json!({});
        d["group"] = json!("");
        d.as_object_mut().unwrap().remove("closet");
    }
    let Some(list) = s["db"]["people"].as_array_mut() else {
        return;
    };
    if i == list.len() {
        list.push(d);
    } else {
        list[i] = d;
    }
    select(s, i);
    clear_draft(s);
    s["view_index"] = json!(i);
    s["confirm"] = Value::Null;
    s["undo"] = json!([]);
    s["redo"] = json!([]);
    s["trail"] = json!(["home", "library"]);
    s["route"] = json!("profile");
    s["filter"] = json!("all");
    s["page"] = json!(0);
    s["query"] = json!("");
    toast(s, "Mii enregistré");
}
fn profile(s: &mut Value, i: usize) {
    if people(s).get(i).is_some_and(Value::is_object) {
        s["view_index"] = json!(i);
        select(s, i);
        enter(s, "profile");
    }
}
fn trash(s: &mut Value, i: usize) {
    if !people(s).get(i).is_some_and(Value::is_object) {
        return;
    }
    let trash = active(&people(s)[i]);
    s["db"]["people"][i]["trash"] = json!(trash);
    if trash {
        if idx(&s["db"]["draft_index"]) == Some(i) {
            s["db"]["draft_index"] = json!(-1);
        }
        if idx(&s["db"]["selected"]) == Some(i) {
            s["db"]["selected"] = json!(-1);
        }
        reset_active(s);
        toast(s, "Mii déplacé dans la corbeille");
    } else {
        select(s, i);
        toast(s, "Mii restauré");
    }
    s["confirm"] = Value::Null;
    s["trash_index"] = Value::Null;
    if s["route"] == "profile" {
        pop(s);
    }
    dirty(s)
}
fn cycle(s: &mut Value, step: i64) {
    let list = people(s)
        .iter()
        .enumerate()
        .filter_map(|(i, d)| active(d).then_some(i))
        .collect::<Vec<_>>();
    if list.is_empty() {
        let n = (num(&s["demo"]) + step).rem_euclid(8) as usize;
        s["demo"] = json!(n);
        s["avatar"] = starter(n);
    } else {
        let pos = list
            .iter()
            .position(|&i| index(s) == Some(i))
            .unwrap_or_default();
        select(
            s,
            list[(pos as i64 + step).rem_euclid(list.len() as i64) as usize],
        );
    }
}
pub fn update(s: &mut Value, action: &str, arg: &str) {
    let parsed = arg.parse::<usize>().ok();
    let i = parsed.unwrap_or(usize::MAX);
    match action {
        "back" | "cancel" => back(s),
        "go" => {
            if arg == "share" {
                s["share_receive"] = json!(false);
            }
            navigate(s, arg)
        }
        "receive" => {
            s["share_receive"] = json!(true);
            navigate(s, "share")
        }
        "cycle" => cycle(s, if arg == "prev" { -1 } else { 1 }),
        "template" if i < 8 => begin(s, starter(i), None, "editor"),
        "import" => {
            if let Ok(mut d) = serde_json::from_str::<Value>(arg) {
                if d["avatar"].is_object() {
                    d = d["avatar"].take();
                }
                if !d["name"].is_string() {
                    return toast(s, "Mii invalide.");
                }
                let d = prepare(&d);
                if valid_avatar(&d) {
                    begin(s, d, None, "editor")
                } else {
                    toast(s, "Mii invalide.")
                }
            } else {
                toast(s, "Mii invalide.")
            }
        }
        "select" => select(s, i),
        "profile" => profile(s, i),
        "resume" => resume(s, "editor"),
        "replace" => {
            let p = s["pending"].take();
            if p["d"].is_object() {
                open_editor(s, p["d"].clone(), idx(&p["i"]), text(&p["target"]));
            }
        }
        "edit" if people(s).get(i).is_some_and(active) => {
            if has_draft(s) && idx(&s["db"]["draft_index"]) == Some(i) {
                resume(s, "editor")
            } else {
                begin(s, people(s)[i].clone(), Some(i), "editor")
            }
        }
        "duplicate" if people(s).get(i).is_some_and(active) => {
            let mut d = people(s)[i].clone();
            d["raw"] = json!("");
            d["name"] = json!(format!(
                "{} 2",
                text(&d["name"]).chars().take(22).collect::<String>()
            ));
            begin(s, d, None, "editor");
        }
        "favorite" if people(s).get(i).is_some_and(active) => {
            s["db"]["people"][i]["fav"] = json!(people(s)[i]["fav"] != true);
            if index(s) == Some(i) {
                s["avatar"]["fav"] = s["db"]["people"][i]["fav"].clone();
            }
            dirty(s);
        }
        "trash" if people(s).get(i).is_some_and(active) => {
            s["confirm"] = json!("trash");
            s["trash_index"] = json!(i);
        }
        "trash.confirm" if s["confirm"] == "trash" => {
            if let Some(i) = idx(&s["trash_index"]) {
                trash(s, i);
            }
        }
        "restore" if people(s).get(i).is_some_and(|d| d["trash"] == true) => trash(s, i),
        "group" => {
            if let Some(i) = idx(&s["view_index"]).filter(|&n| n < people(s).len()) {
                s["db"]["people"][i]["group"] =
                    json!(arg.trim().chars().take(32).collect::<String>());
                if index(s) == Some(i) {
                    s["avatar"]["group"] = s["db"]["people"][i]["group"].clone();
                }
                dirty(s);
            }
        }
        "group.filter" => {
            s["group_filter"] = json!(arg);
            s["page"] = json!(0);
        }
        "filter" if matches!(arg, "all" | "fav" | "group" | "trash") => {
            s["filter"] = json!(arg);
            s["group_filter"] = json!("");
            s["page"] = json!(0);
        }
        "search" => {
            s["query"] = json!(arg.chars().take(64).collect::<String>());
            s["page"] = json!(0);
        }
        "clear" => {
            s["query"] = json!("");
            s["page"] = json!(0);
        }
        "sort" => {
            s["sort"] = json!(s["sort"] != true);
            s["page"] = json!(0);
        }
        "page" if parsed.is_some() => s["page"] = json!(i),
        "keep" if editing(s) => leave(s, true),
        "discard" if editing(s) => leave(s, false),
        "save" if editing(s) => commit(s),
        _ if s["route"] == "fusion" && action.starts_with("fusion.") => {
            fusion::update(s, action, arg)
        }
        _ if action.starts_with("book.") && text(&s["route"]).starts_with("help") => {
            book::update(s, action, arg)
        }
        _ if s["route"] == "tools" && action.starts_with("tools.") => tools::update(s, action, arg),
        "pref.style" => settings::update(s, action, arg),
        _ if editing(s) => editor::update(s, action, arg),
        _ if action.starts_with("pref.") => settings::update(s, action, arg),
        _ => {}
    }
}
pub fn screen(s: &Value) -> Value {
    if s["confirm"].is_string() {
        return ui::confirm(s);
    }
    match text(&s["route"]) {
        "library" => ui::library(s),
        "tools" => tools::screen(s),
        "profile" => ui::profile(s),
        "new" => ui::new(s),
        "fusion" => fusion::screen(s),
        "editor" | "dressing" => editor::screen(s),
        "settings" => settings::screen(s),
        "help.book" | "help.lesson" => book::screen(s),
        r if r == "help" || r.starts_with("help.") => help::screen(s),
        _ => ui::home(s),
    }
}

#[cfg(test)]
mod tests;
