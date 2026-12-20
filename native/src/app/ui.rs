use super::*;
use data::PERSONALITIES;
pub(super) fn button(label: &str, action: &str, arg: impl ToString) -> Value {
    json!({"type":"button","label":label,"action":action,"arg":arg.to_string()})
}
pub(super) fn icon(label: &str, action: &str, arg: impl ToString, name: &str) -> Value {
    let mut b = button(label, action, arg);
    b["icon"] = json!(name);
    b
}
pub(super) fn go(label: &str, route: &str, name: &str) -> Value {
    icon(label, "go", route, name)
}
pub(super) fn primary(mut b: Value) -> Value {
    b["primary"] = json!(true);
    b
}
pub(super) fn chosen(mut b: Value, on: bool) -> Value {
    b["selected"] = json!(on);
    b
}
pub(super) fn portrait(mut b: Value, d: &Value, view: &str) -> Value {
    b["avatar"] = d.clone();
    b["view"] = json!(view);
    b
}
pub(super) fn grid(cols: usize, items: Vec<Value>) -> Value {
    json!({"type":"grid","columns":cols,"items":items})
}
pub(super) fn row(items: Vec<Value>) -> Value {
    json!({"type":"row","items":items})
}
pub(super) fn tabs(items: Vec<Value>) -> Value {
    json!({"type":"tabs","items":items})
}
pub(super) fn section(label: &str) -> Value {
    json!({"type":"section","label":label})
}
pub(super) fn note(label: &str) -> Value {
    json!({"type":"text","label":label})
}
pub(super) fn input(label: &str, value: &str, action: &str) -> Value {
    json!({"type":"input","label":label,"value":value,"action":action})
}
pub(super) fn toggle(label: &str, on: bool, action: &str) -> Value {
    json!({"type":"toggle","label":label,"value":on,"action":action})
}
pub(super) fn slider(label: &str, value: i64, min: i64, max: i64, action: &str) -> Value {
    json!({"type":"slider","label":label,"value":value.clamp(min,max),"min":min,"max":max,"action":action})
}
pub(super) fn pager(action: &str, page: usize, count: usize) -> Value {
    row(vec![
        button("‹", action, if page == 0 { count - 1 } else { page - 1 }),
        chosen(
            button(&format!("{} / {}", page + 1, count), action, page),
            true,
        ),
        button("›", action, (page + 1) % count),
    ])
}
pub(super) fn confirm(s: &Value) -> Value {
    let (title,mut items)=match text(&s["confirm"]){
        "replace"=>("Un brouillon existe déjà",vec![
            note("Le remplacer effacera les modifications en cours. Les Mii enregistrés restent dans la bibliothèque."),
            primary(button("Reprendre mon brouillon","resume","")),
            button("Remplacer le brouillon","replace","")]),
        "trash"=>("Placer dans la corbeille ?",vec![
            note("Tu pourras restaurer ce Mii dans la bibliothèque. Son historique sera conservé."),
            primary(button("Placer dans la corbeille","trash.confirm",""))]),
        _=>("Quitter l’Atelier ?",vec![
            note("Tu pourras reprendre ton brouillon depuis l’accueil. Ton Mii enregistré restera intact."),
            primary(button("Garder le brouillon","keep","")),
            button("Supprimer le brouillon","discard","")])
    };
    items.push(button("Annuler", "cancel", ""));
    json!({"title":title,"items":items})
}
pub(super) fn home(s: &Value) -> Value {
    let roster = people(s).iter().filter(|p| active(p)).count();
    let stars = num(&s["db"]["points"]);
    let sub = format!(
        "{} Mii • {} étoile{}",
        roster,
        stars,
        if stars > 1 { "s" } else { "" }
    );
    let mut items = Vec::new();
    if has_draft(s) {
        let mut b = icon("Reprendre le brouillon", "resume", "", "editor");
        b["detail"] = s["db"]["draft"]["name"].clone();
        items.push(b);
    }
    items.push(grid(
        2,
        vec![
            go("Bibliothèque", "library", "library"),
            go("Dressing", "dressing", "closet"),
            go("Studio photo", "photo", "photo"),
            go("Animations", "animation", "turn"),
            go("Ma Plaza", "life", "home"),
            go("Arcade", "games", "arcade"),
            go("Partage", "share", "share"),
            go("Face2Mii", "share.face", "scan"),
        ],
    ));
    items.push(go("Tous les loisirs", "create", "gallery"));
    let name = text(&s["avatar"]["name"]);
    let hero = if let Some(i) = index(s) {
        icon(&format!("Modifier {name}"), "edit", i, "editor")
    } else {
        icon("Créer mon Mii", "template", num(&s["demo"]), "plus")
    };
    if roster != 1 {
        items.push(row(vec![
            button("‹", "cycle", "prev"),
            button("Autre Mii", "go", "library"),
            button("›", "cycle", "next"),
        ]));
    }
    json!({"title":"Mii Plaza","subtitle":sub,"nav":"home","back":false,
       "scene":{"avatar":s["avatar"],"view":"body","height":260},"hero":primary(hero),"items":items})
}
pub(super) fn new(s: &Value) -> Value {
    let mut items = vec![];
    if has_draft(s) {
        items.push(primary(icon(
            "Reprendre le brouillon",
            "resume",
            "",
            "editor",
        )));
    }
    items.push(grid(
        2,
        vec![
            go("Face2Mii", "share.face", "portrait"),
            icon("Importer", "receive", "", "receive"),
        ],
    ));
    items.push(section("Choisis un modèle de départ"));
    items.push(grid(
        3,
        (0..8)
            .map(|i| {
                let d = starter(i);
                portrait(button(text(&d["name"]), "template", i), &d, "head")
            })
            .collect(),
    ));
    json!({"title":"Créer un Mii","nav":"new","items":items})
}
fn fold(s: &str) -> String {
    s.to_lowercase()
        .chars()
        .filter_map(|c| {
            Some(match c {
                'à' | 'â' | 'ä' | 'á' => 'a',
                'é' | 'è' | 'ê' | 'ë' => 'e',
                'î' | 'ï' | 'í' => 'i',
                'ô' | 'ö' | 'ó' => 'o',
                'ù' | 'û' | 'ü' | 'ú' => 'u',
                'ç' => 'c',
                'ÿ' => 'y',
                '\u{300}'..='\u{36f}' => return None,
                c => c,
            })
        })
        .collect()
}
pub(super) fn library(s: &Value) -> Value {
    let mode = text(&s["filter"]);
    let query = fold(text(&s["query"]).trim());
    let mut visible = people(s)
        .iter()
        .enumerate()
        .rev()
        .filter(|(_, p)| {
            if !p.is_object() || (p["trash"] == true) != (mode == "trash") {
                return false;
            }
            if mode == "fav" && p["fav"] != true {
                return false;
            }
            if mode == "group" && text(&p["group"]).trim().is_empty() {
                return false;
            }
            query.is_empty()
                || ["name", "nick", "group"]
                    .iter()
                    .any(|&k| fold(text(&p[k])).contains(&query))
        })
        .collect::<Vec<_>>();
    if mode == "group" {
        visible.sort_by_cached_key(|(_, p)| (fold(text(&p["group"])), fold(text(&p["name"]))));
    } else if s["sort"] == true {
        visible.sort_by_cached_key(|(_, p)| fold(text(&p["name"])));
    }
    let n = visible.len();
    let pages = n.div_ceil(12).max(1);
    let at = idx(&s["page"]).unwrap_or(0).min(pages - 1);
    let mut items = vec![
        input("Rechercher un Mii", text(&s["query"]), "search"),
        tabs(
            [
                ("Tous", "all"),
                ("Favoris", "fav"),
                ("Groupes", "group"),
                ("Corbeille", "trash"),
            ]
            .into_iter()
            .map(|(label, k)| chosen(button(label, "filter", k), mode == k))
            .collect(),
        ),
    ];
    let mut tools = vec![
        button(
            if s["sort"] == true {
                "A → Z"
            } else {
                "Récents"
            },
            "sort",
            "",
        ),
        primary(go("Créer", "new", "plus")),
    ];
    if !query.is_empty() {
        tools.push(button("Effacer", "clear", ""));
    }
    items.push(row(tools));
    if n == 0 {
        items.push(note(if !query.is_empty() {
            "Aucun résultat pour cette recherche."
        } else {
            match mode {
                "fav" => "Ajoute une étoile sur la fiche d’un Mii pour le retrouver ici.",
                "group" => "Donne un nom de groupe sur la fiche d’un Mii pour le classer ici.",
                "trash" => "La corbeille est vide.",
                _ => "Crée ton premier Mii ou importe celui d’un ami.",
            }
        }));
        if mode == "all" {
            items.push(icon("Importer un Mii", "receive", "", "receive"));
        }
    } else {
        let cells = visible
            .iter()
            .skip(at * 12)
            .take(12)
            .map(|&(i, d)| {
                let label = format!(
                    "{}{}",
                    if d["fav"] == true { "★ " } else { "" },
                    text(&d["name"])
                );
                let mut cell = portrait(button(&label, "profile", i), &prepare(d), "head");
                if mode == "group" {
                    cell["detail"] = d["group"].clone();
                }
                chosen(cell, index(s) == Some(i))
            })
            .collect();
        items.push(grid(3, cells));
        if pages > 1 {
            items.push(pager("page", at, pages));
        }
    }
    json!({"title":"Bibliothèque","subtitle":format!("{n} Mii"),"nav":"library","items":items})
}
pub(super) fn profile(s: &Value) -> Value {
    let Some(i) = idx(&s["view_index"]).filter(|&i| i < people(s).len()) else {
        return library(s);
    };
    let d = &people(s)[i];
    let mut lines = vec![text(&d["nick"]), text(&d["birthday"])];
    if let Some(&trait_name) = idx(&d["personality"]).and_then(|i| PERSONALITIES.get(i)) {
        lines.push(trait_name);
    }
    let subtitle = lines
        .into_iter()
        .filter(|v| !v.is_empty())
        .collect::<Vec<_>>()
        .join(" • ");
    let mut items = Vec::new();
    if d["trash"] == true {
        items.push(note("Ce Mii est dans la corbeille."));
        items.push(primary(button("Restaurer ce Mii", "restore", i)));
    } else {
        let label = if has_draft(s) && idx(&s["db"]["draft_index"]) == Some(i) {
            "Reprendre"
        } else {
            "Modifier"
        };
        items.push(row(vec![
            primary(icon(label, "edit", i, "editor")),
            chosen(icon("Favori", "favorite", i, "star"), d["fav"] == true),
        ]));
        items.push(grid(
            2,
            vec![
                go("Partager", "share", "share"),
                go("Studio photo", "photo", "photo"),
                go("Dressing", "dressing", "closet"),
                icon("Dupliquer", "duplicate", i, "plus"),
            ],
        ));
        items.push(input("Groupe", text(&d["group"]), "group"));
        items.push(icon("Placer dans la corbeille", "trash", i, "trash"));
    }
    json!({"title":d["name"],"subtitle":subtitle,"nav":"library","items":items,
       "scene":{"avatar":prepare(d),"view":"body","height":245}})
}
