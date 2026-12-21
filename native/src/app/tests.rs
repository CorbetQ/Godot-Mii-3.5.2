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

#[test]
fn keep_catalogues_camera_and_shape_when_switching_modes() {
    let mut s = initial("");
    steps(
        &mut s,
        &[
            ("template", "4"),
            ("category", "1"),
            ("feature", "island_back"),
            ("edit.page", "4"),
            ("angle", "180"),
            ("zoom", "+"),
            ("go", "dressing"),
            ("ward", "4"),
            ("set.outfit.hat", "15"),
            ("set.outfit.hat_depth", "2"),
            ("adjust.reset", ""),
        ],
    );
    assert_eq!(s["avatar"]["accessory"], 4);
    assert_eq!(s["avatar"]["outfit"]["hat_depth"], 20);
    update(&mut s, "back", "");
    assert_eq!(s["route"], "editor");
    assert_eq!(s["edit_page"], 4);
    assert_eq!(s["feature"], "island_back");
    assert_eq!(s["yaw"], 180);
    assert_eq!(s["zoom"], 1.15);
    steps(
        &mut s,
        &[
            ("category", "3"),
            ("set.island_eye", "13"),
            ("set.eye_size", "1"),
            ("adjust.reset", ""),
        ],
    );
    assert_eq!(s["avatar"]["island_eye"], 13);
    assert_eq!(s["avatar"]["eye_size"], fresh(0)["eye_size"]);
    steps(&mut s, &[("go", "dressing"), ("ward", "4")]);
    assert_eq!(s["edit_page"], 2);
    steps(
        &mut s,
        &[("look.random", ""), ("looks.save", ""), ("looks.save", "")],
    );
    assert_eq!(s["db"]["looks"].as_array().unwrap().len(), 1);
    steps(
        &mut s,
        &[("set.outfit.island_top", "2"), ("look.random", "")],
    );
    assert!(valid_db(&s["db"]));
}
#[test]
fn fabric_alpha_and_stale_result_undo_mirror_and_flood() {
    use base64::{engine::general_purpose::STANDARD, Engine};
    let mut s = initial("");
    steps(
        &mut s,
        &[("template", "4"), ("go", "dressing"), ("ward", "6")],
    );
    let original = s["avatar"].clone();
    let raw: Vec<u8> = (0..144)
        .flat_map(|i| {
            if i % 12 < 6 {
                [0, 0, 0, 0]
            } else {
                [160, 80, 40, 255]
            }
        })
        .collect();
    let encoded = STANDARD.encode(raw);
    update(&mut s, "fabric", &encoded);
    assert_eq!(s["avatar"], original);
    steps(
        &mut s,
        &[
            ("pattern.import", ""),
            ("fabric", "bad"),
            ("pattern.import", ""),
        ],
    );
    assert_eq!(s["effect"]["arg"], "extra_fabric");
    update(&mut s, "fabric", &encoded);
    assert_eq!(s["avatar"]["outfit"]["art"], "000000111111".repeat(12));
    assert_eq!(s["avatar"]["outfit"]["ink1"], "a05028");
    assert!(!s["db"].to_string().contains(&encoded));
    steps(
        &mut s,
        &[("ink", "3"), ("pattern.fill", "true"), ("pixel", "4")],
    );
    assert_eq!(s["avatar"]["outfit"]["art"], "333333111111".repeat(12));
    steps(
        &mut s,
        &[
            ("pattern.fill", "false"),
            ("pattern.mirror", "true"),
            ("pixel", "0"),
        ],
    );
    assert_eq!(
        text(&s["avatar"]["outfit"]["art"])[..12].to_string(),
        "333333111113"
    );
    steps(&mut s, &[("undo", ""), ("undo", ""), ("undo", "")]);
    assert_eq!(s["avatar"], original);
}
#[test]
fn filtered_groups_are_accent_insensitive_and_searchable() {
    let mut s = initial("");
    s["db"]["people"] = json!([starter(1), starter(2), starter(3)]);
    for (i, name) in ["Été", "ETE", "Autre"].iter().enumerate() {
        s["db"]["people"][i]["group"] = json!(name);
    }
    steps(
        &mut s,
        &[
            ("go", "library"),
            ("filter", "group"),
            ("group.filter", "ete"),
        ],
    );
    assert_eq!(screen(&s)["subtitle"], "2 Mii");
    steps(&mut s, &[("profile", "0"), ("group", "Amis"), ("back", "")]);
    assert_eq!(s["avatar"]["group"], "Amis");
    assert_eq!(screen(&s)["subtitle"], "1 Mii");
    steps(&mut s, &[("go", "tools"), ("tools.search", "cinema")]);
    assert!(screen(&s).to_string().contains("create.cinema"));
    steps(&mut s, &[("tools.pref", "visual")]);
    assert_eq!(s["settings_tab"], "visual");
}
#[test]
fn two_parent_blend_preserves_originals_and_protects_existing_draft() {
    let mut s = initial("");
    s["db"]["people"] = json!([starter(3), starter(1), starter(6)]);
    s["db"]["people"][2]["trash"] = json!(true);
    s["db"]["people"][1]["height"] = json!(123);
    s["db"]["people"][1]["custom"]["iris"] = json!("010203");
    s["db"]["people"][1]["birthday"] = json!("01/03");
    let before = s["db"]["people"].clone();
    steps(
        &mut s,
        &[
            ("template", "2"),
            ("back", ""),
            ("keep", ""),
            ("go", "fusion"),
            ("fusion.ratio", "100"),
        ],
    );
    let result = screen(&s)["scene"]["avatar"].clone();
    assert_eq!(result["height"], 123);
    assert_eq!(result["custom"]["iris"], "010203");
    assert_eq!(result["birthday"], "");
    for ratio in [0, 20, 50, 80, 100] {
        update(&mut s, "fusion.ratio", &ratio.to_string());
        steps(&mut s, &[("fusion.reroll", ""), ("fusion.swap", "0")]);
        assert!(valid_avatar(&screen(&s)["scene"]["avatar"]));
    }
    update(&mut s, "fusion.edit", "");
    assert_eq!(s["confirm"], "replace");
    steps(&mut s, &[("replace", ""), ("save", "")]);
    assert_eq!(people(&s).len(), 4);
    assert_eq!(&people(&s)[..3], before.as_array().unwrap().as_slice());
}
#[test]
fn offline_manual_exports_only_guide_text_and_public_figures() {
    let mut s = initial("");
    s["avatar"]["name"] = json!("PRIVATE_TEST");
    for (id, count) in [("manual", 13), ("technical", 5)] {
        steps(
            &mut s,
            &[("go", "help"), ("book.open", id), ("book.pdf", "")],
        );
        let payload = text(&s["effect"]["arg"]);
        assert!(!payload.contains("PRIVATE_TEST"));
        let doc = serde_json::from_str::<Value>(payload).unwrap();
        assert_eq!(doc["pages"].as_array().unwrap().len(), count);
        for i in 0..count {
            update(&mut s, "book.read", &i.to_string());
            let g = &doc["pages"][i];
            assert_eq!(screen(&s)["items"][1]["label"], g["title"]);
            assert_eq!(g["steps"].as_array().unwrap().len(), 3);
        }
        update(&mut s, "book.pdf", "");
        let doc = serde_json::from_str::<Value>(text(&s["effect"]["arg"])).unwrap();
        assert_eq!(doc["pages"].as_array().unwrap().len(), 1);
        update(&mut s, "back", "");
        assert_eq!(s["route"], "help.book");
    }
}
#[test]
fn cleanup_rechecks_history_and_recovery_before_deleting() {
    use std::fs;
    let root = std::env::temp_dir().join(format!("plaza-unused-{}", std::process::id()));
    let dir = root.join("pieces");
    fs::create_dir_all(&dir).unwrap();
    let glb = |key: &str| dir.join(format!("{}.glb", key.repeat(64)));
    for key in ["a", "b", "c", "d", "z"] {
        fs::write(glb(key), b"test").unwrap();
    }
    fs::write(
        root.join("plaza.before-3.json"),
        json!({"model":"b".repeat(64)}).to_string(),
    )
    .unwrap();
    let mut s = initial("");
    s["undo"] = json!([{"outfit":{"model":"a".repeat(64)}}]);
    pieces::run(&mut s, &root, "pieces.clean");
    assert!(glb("c").exists());
    pieces::run(&mut s, &root, "pieces.scan");
    assert_eq!(s["confirm"], "pieces");
    assert_eq!(s["piece_candidates"].as_array().unwrap().len(), 2);
    s["avatar"]["outfit"]["model"] = json!("d".repeat(64));
    pieces::run(&mut s, &root, "pieces.clean");
    assert!(glb("c").exists());
    assert_eq!(s["piece_candidates"].as_array().unwrap().len(), 1);
    pieces::run(&mut s, &root, "pieces.clean");
    assert!(!glb("c").exists());
    for key in ["a", "b", "d", "z"] {
        assert!(glb(key).exists());
    }
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn returning_to_hair_restores_the_browsed_page_and_full_reset_is_reversible() {
    let mut s = initial("");
    steps(
        &mut s,
        &[
            ("template", "1"),
            ("category", "1"),
            ("feature", "island_back"),
            ("edit.page", "5"),
            ("category", "3"),
            ("set.island_eye", "13"),
            ("category", "1"),
        ],
    );
    assert_eq!(s["feature"], "island_back");
    assert_eq!(s["edit_page"], 5);
    let before = s["avatar"].clone();
    steps(&mut s, &[("reset.all", ""), ("back", "")]);
    assert_eq!(s["avatar"], before);
    steps(&mut s, &[("reset.all", ""), ("reset.confirm", "")]);
    assert_eq!(s["avatar"]["name"], "Mon Mii");
    update(&mut s, "undo", "");
    assert_eq!(s["avatar"], before);
}
