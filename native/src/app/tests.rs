use super::*;
fn steps(s: &mut Value, plan: &[(&str, &str)]) {
    for &(k, a) in plan {
        update(s, k, a);
    }
}
#[test]
fn metadata_survives_draft_edit_and_trash() {
    let mut hero = starter(5);
    hero["stats"] = json!({"friend_1":29});
    hero["group"] = json!("Amis");
    hero["closet"] = json!([{"old":1}]);
    hero["future"] = json!({"key":123});
    let mut db = initial("")["db"].clone();
    db["people"] = json!([hero, starter(6)]);
    db["selected"] = json!(0.0);
    db["moments"] = json!([[0, 0, 1, 20261128]]);
    db["films"] = json!([{"name":"Ma scène","frames":[3,4]}]);
    db["settings"]["unrecognized"] = json!(89);
    let mut s = initial(&db.to_string());
    steps(
        &mut s,
        &[
            ("edit", "0"),
            ("set.name", "Ana"),
            ("back", ""),
            ("keep", ""),
        ],
    );
    assert_eq!(s["db"]["people"], db["people"]);
    let mut s = initial(&s["db"].to_string());
    steps(&mut s, &[("profile", "1"), ("go", "dressing")]);
    assert_eq!(s["confirm"], "replace");
    steps(
        &mut s,
        &[("cancel", ""), ("go", "home"), ("resume", ""), ("save", "")],
    );
    assert_eq!(s["db"]["people"][0]["name"], "Ana");
    for k in ["stats", "group", "closet", "future"] {
        assert_eq!(s["db"]["people"][0][k], db["people"][0][k]);
    }
    steps(
        &mut s,
        &[("trash", "0"), ("trash.confirm", ""), ("restore", "0")],
    );
    assert_eq!(index(&s), Some(0));
    assert_eq!(s["db"]["people"][1], db["people"][1]);
    for k in ["films", "moments", "settings"] {
        assert_eq!(s["db"][k], db[k]);
    }
}
#[test]
fn draft_replacement_and_branches() {
    let mut s = initial("");
    steps(
        &mut s,
        &[
            ("go", "new"),
            ("template", "4"),
            ("set.name", "Mia"),
            ("set.height", "127"),
            ("undo", ""),
        ],
    );
    assert_eq!(s["avatar"]["height"], 64);
    steps(
        &mut s,
        &[
            ("redo", ""),
            ("back", ""),
            ("cancel", ""),
            ("back", ""),
            ("keep", ""),
        ],
    );
    assert_eq!(s["db"]["draft"]["height"], 127);
    update(&mut s, "template", "7");
    assert_eq!(s["confirm"], "replace");
    steps(
        &mut s,
        &[
            ("back", ""),
            ("resume", ""),
            ("set.height", "42"),
            ("undo", ""),
            ("set.weight", "90"),
            ("redo", ""),
        ],
    );
    assert_eq!(s["avatar"]["height"], 127);
    assert_eq!(s["avatar"]["name"], "Mia");
    steps(&mut s, &[("back", ""), ("discard", "")]);
    assert!(!has_draft(&s));
    assert!(people(&s).is_empty());
}
#[test]
fn all_catalogues_render_without_mutating_the_mii() {
    let mut s = initial("");
    update(&mut s, "template", "6");
    let original = s["avatar"].clone();
    for (route, action, groups) in [
        ("editor", "category", &catalogue::PARTS[..]),
        ("dressing", "ward", &catalogue::WARD_PARTS[..]),
    ] {
        navigate(&mut s, route);
        for (i, &group) in groups.iter().enumerate() {
            update(&mut s, action, &i.to_string());
            for &(key, _) in group {
                update(&mut s, "feature", key);
                let ui = screen(&s);
                assert!(ui["scene"]["avatar"].is_object(), "{key}");
                for cell in ui["items"]
                    .as_array()
                    .unwrap()
                    .iter()
                    .filter_map(|i| i["items"].as_array())
                    .flatten()
                {
                    if let Some(d) = cell.get("avatar") {
                        assert!(valid_avatar(d), "invalid preview {key} {d}");
                    }
                }
            }
        }
    }
    assert_eq!(s["avatar"], original);
    assert_eq!(s["undo"], json!([]));
}
#[test]
fn hair_composition_and_colors_preserve_other_choices() {
    let mut s = initial("");
    steps(
        &mut s,
        &[
            ("template", "4"),
            ("set.island_hair", "90"),
            ("set.island_front", "8"),
            ("set.island_back", "56"),
            ("set.hair_part", "7"),
            ("dye.tips", "#d5a944"),
            ("cut.resume", ""),
            ("set.flip", "1"),
        ],
    );
    assert_eq!(s["avatar"]["island_hair"], 90);
    assert_eq!(s["avatar"]["custom"]["tips"], "d5a944");
    update(&mut s, "cut.compose", "");
    assert_eq!(s["avatar"]["island_front"], 8);
    assert_eq!(s["avatar"]["island_back"], 56);
    assert_eq!(s["avatar"]["hair_part"], 7);
    assert_eq!(s["avatar"]["flip"], 1);
    steps(
        &mut s,
        &[
            ("dye.eyeshadow", "cc33a5"),
            ("set.hide_eyeshadow", "true"),
            ("set.hide_lipstick", "false"),
        ],
    );
    assert_eq!(s["avatar"]["custom"]["eyeshadow"], "cc33a5");
    assert_eq!(s["avatar"]["hide_eyeshadow"], 1);
    assert_eq!(s["avatar"]["hide_lipstick"], 0);
    assert!(valid_avatar(&s["avatar"]));
}
#[test]
fn equipment_patterns_and_custom_looks_can_be_restored() {
    let mut s = initial("");
    steps(
        &mut s,
        &[
            ("template", "4"),
            ("go", "dressing"),
            ("set.outfit.hat", "13"),
            ("set.outfit.hat_lift", "34"),
            ("set.outfit.bag", "6"),
            ("dye.outfit.top", "33ffcc"),
            ("pattern", "3"),
            ("ink", "3"),
            ("pixel", "143"),
            ("looks.save", ""),
        ],
    );
    let original = s["avatar"].clone();
    assert_eq!(original["accessory"], 2);
    assert_eq!(original["outfit"]["hat"], 0);
    assert!(text(&original["outfit"]["art"]).ends_with('3'));
    assert!(valid_db(&s["db"]));
    steps(&mut s, &[("look", "6"), ("looks.use", "0")]);
    assert_eq!(s["avatar"], original);
    for i in 0..data::LOOKS.len() {
        update(&mut s, "look", &i.to_string());
        assert!(valid_avatar(&s["avatar"]));
    }
}
#[test]
fn preserve_settings_and_sort_without_moving_records() {
    let mut s = initial("");
    for i in 0..30 {
        let mut d = starter(i);
        d["name"] = json!(format!("Élodie {i}"));
        s["db"]["people"].as_array_mut().unwrap().push(d);
    }
    let before = s["db"]["people"].clone();
    steps(
        &mut s,
        &[
            ("go", "library"),
            ("search", "eloDie"),
            ("sort", ""),
            ("page", "1"),
        ],
    );
    let page = screen(&s);
    assert_eq!(page["subtitle"], "30 Mii");
    assert_eq!(page["items"][3]["items"].as_array().unwrap().len(), 12);
    assert_eq!(before, s["db"]["people"]);
    steps(
        &mut s,
        &[
            ("go", "settings"),
            ("pref.style", "wiiu"),
            ("pref.music_level", "0"),
            ("pref.share_music", "false"),
            ("pref.exposure", "142"),
        ],
    );
    let restored = initial(&s["db"].to_string());
    let p = &restored["db"]["settings"];
    assert_eq!(p["console"], 7);
    assert_eq!(p["music"], false);
    assert_eq!(p["share_music"], false);
    assert_eq!(p["sounds"], true);
    assert_eq!(p["exposure"], 142);
    assert!(valid_db(&restored["db"]));
}
#[test]
fn bounds_and_legacy_compatibility() {
    assert_eq!(fresh(0)["hide_lipstick"], 0);
    assert_eq!(starter(0)["hide_lipstick"], 1);
    for n in 0..8 {
        assert!(valid_avatar(&starter(n)) && valid_avatar(&fresh(n)));
    }
    let mut d = fresh(0);
    for &(k, _, _) in data::EXTRA {
        d.as_object_mut().unwrap().remove(k);
    }
    d.as_object_mut().unwrap().remove("outfit");
    assert!(valid_avatar(&d));
    assert_eq!(prepare(&d), fresh(0));
    d["eye"] = json!(-1);
    assert!(!valid_avatar(&d));
    let mut s = initial("");
    steps(
        &mut s,
        &[("template", "2"), ("set.birthday", "31/02"), ("save", "")],
    );
    assert_eq!(s["route"], "editor");
    steps(
        &mut s,
        &[
            ("set.birthday", "29/02"),
            ("set.eye", "999"),
            ("set.outfit.shoe", "-1"),
            ("save", ""),
        ],
    );
    assert_eq!(s["route"], "profile");
    assert!(valid_db(&s["db"]));
}
