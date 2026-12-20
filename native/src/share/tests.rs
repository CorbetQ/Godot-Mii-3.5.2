use super::*;
use crate::create::pose;
use app::data::starter;

fn enter(route: &str) -> Value {
    let mut s = app::initial("");
    app::navigate(&mut s, route);
    s
}

#[test]
fn qr_file_and_local_have_distinct_privacy_boundaries() {
    let mut d = starter(4);
    d["nick"] = json!("Alex");
    d["birthday"] = json!("28/06");
    d["stats"] = json!({"visits":25});
    d["group"] = json!("Famille");
    d["outfit"]["model"] = json!("a".repeat(64));
    let payload = codec::file(&d);
    assert_eq!(payload["avatar"]["nick"], "Alex");
    assert!(payload["avatar"].get("stats").is_none());
    assert!(payload["avatar"]["outfit"].get("model").is_none());
    let code = codec::pack("MP1:", &payload).unwrap();
    let received = codec::incoming("code", &code).unwrap();
    assert_eq!(
        received,
        codec::incoming("avatar", &B64.encode(payload.to_string())).unwrap()
    );
    assert_eq!(received["items"][0]["outfit"]["model"], "");
    let card = codec::card(&d, true);
    assert_eq!(card["nick"], "");
    assert_eq!(card["birthday"], "");
    assert!(card.get("group").is_none());
    let mut bundle = json!({"version":1,"kind":"mii","items":[card]});
    assert!(codec::validate_bundle(&bundle).is_some());
    bundle["items"][0]["outfit"]["anchor"] = json!(0);
    assert!(codec::validate_bundle(&bundle).is_none());
    let code = codec::pack("LOOK1:", &codec::look(&d)).unwrap();
    let outfit = codec::incoming("extra_look", &code).unwrap();
    assert_eq!(outfit["kind"], "look");
    assert!(outfit["items"][0].get("name").is_none());
    let mut huge = payload.clone();
    huge["padding"] = json!(" ".repeat(8193));
    assert!(codec::incoming("code", &codec::pack("MP1:", &huge).unwrap()).is_none());
}

#[test]
fn posture_qr_rejects_truncation_and_damage() {
    let mut track = pose::preset(1);
    track["frames"][0]["curve"] = json!(5);
    track["frames"][0]["ease"] = json!([8, 92]);
    track["frames"][0]["v"][35] = json!(-125);
    let code = codec::encode_clip(&track).unwrap();
    assert_eq!(
        codec::incoming("extra_animation", &code).unwrap()["items"][0],
        track
    );
    for end in 0..code.len() {
        assert!(codec::incoming("extra_animation", &code[..end]).is_none())
    }
    let mut bad = code.clone();
    bad.replace_range(9..11, "-!");
    assert!(codec::incoming("extra_animation", &bad).is_none());
}

#[test]
fn console_conversion_preserves_valid_bounds_and_guide_locations() {
    let mut sources = (0..8).map(starter).collect::<Vec<_>>();
    let mut extreme = app::fresh(0);
    for (i, key) in app::KEYS.iter().enumerate() {
        extreme[*key] = json!(app::MAX_VALUES[i])
    }
    extreme["name"] = json!("Zoé%😊abcdefghijkl");
    sources.push(extreme);
    for d in sources {
        for target in 0..5 {
            let tuned = console::convert(&d, target);
            assert!(app::valid_avatar(&tuned));
            let raw = console::char_bytes(&tuned, Some(1)).unwrap();
            assert_eq!(raw[40], 1);
            let restored = console::read_char(&raw).unwrap();
            for key in app::KEYS {
                assert_eq!(restored[key], tuned[key])
            }
            if target == 0 {
                let bytes = console::wii_write(&tuned, 1).unwrap();
                let wii = console::wii_read(&bytes).unwrap();
                for key in [
                    "name", "skin", "hair", "brow", "eye", "mouth", "beard", "frame",
                ] {
                    assert_eq!(wii[key], tuned[key])
                }
                assert!(console::wii_read(&[0; 76]).is_none());
            }
            let book = guide::steps(&tuned, target, 1);
            assert_eq!(list(&book["steps"]).len(), 10);
            for step in list(&book["steps"]) {
                let g = &step["grid"];
                if !g.is_null() {
                    assert!(num(&g["at"]) < num(&g["count"]))
                }
            }
        }
    }
}

#[test]
fn no_commit_without_approval_or_duplicates() {
    let mut s = enter("share");
    let d = starter(4);
    let code = codec::pack("MP1:", &codec::file(&d)).unwrap();
    update(&mut s, "share.event.code", &code);
    assert!(list(&s["db"]["people"]).is_empty());
    update(&mut s, "back", "");
    assert!(list(&s["db"]["people"]).is_empty());
    for _ in 0..2 {
        update(&mut s, "share.event.code", &code);
        assert_eq!(s["route"], "share.preview");
        update(&mut s, "share.accept", "");
    }
    assert_eq!(list(&s["db"]["people"]).len(), 1);
    assert_eq!(s["db"]["selected"], 0);
}

#[test]
fn local_receipt_waits_for_acceptance_and_old_tickets_are_inert() {
    let mut s = enter("share");
    update(&mut s, "share.local", "receive");
    let id = num(&s["share_id"]);
    update(
        &mut s,
        "share.event.extra_local_pair",
        &format!("{}:1234", id + 1),
    );
    assert_eq!(s["local_phase"], "starting");
    update(
        &mut s,
        "share.event.extra_local_pair",
        &format!("{id}:2345"),
    );
    assert_eq!(s["local_code"], "2345");
    update(&mut s, "share.local.reply", "approve");
    update(&mut s, "share.event.extra_local_moving", &format!("{id}:"));
    let bundle = json!({"version":1,"kind":"mii","items":[codec::card(&starter(2),true)]});
    update(
        &mut s,
        "share.event.extra_local_preview",
        &format!("{id}:{bundle}"),
    );
    assert_eq!(s["route"], "share.preview");
    assert_eq!(s["effect"]["arg"], "approve");
    assert!(list(&s["db"]["people"]).is_empty());
    update(&mut s, "share.accept", "");
    assert_eq!(s["dirty"], true);
    assert_eq!(s["effect"]["arg"], "saved");
    update(&mut s, "share.event.extra_local_saved", &format!("{id}:"));
    assert_eq!(s["local_live"], false);
    assert_eq!(s["local_phase"], "done");
}

#[test]
fn face_measures_and_editor_handoff() {
    let obs = json!({
        "skin":"#f5d6be","iris":"#335487","hair":"#ececec","hairStyle":"crop","frameColor":"#141218",
        "beardColor":"#fff7ef","browColor":"#d7c6bb","glasses":true,"frameShape":5,"frameSize":6,"beard":4,"stache":3,
        "ratio":1.28,"jaw":0.76,"chin":0.28,"temple":0.78,"eyes":0.18,"gap":0.28,"opening":0.061,
        "brow":0.091,"nose":0.25,"mouth":0.32,"teeth":0.0,"smile":0.0
    });
    let mut s = enter("share.face");
    update(&mut s, "share.event.face_ready", &obs.to_string());
    let portrait = s["face_result"].clone();
    assert_eq!(portrait["glasses"], 5);
    assert_eq!(portrait["beard"], 4);
    assert_eq!(portrait["custom"]["hair_color"], "ececec");
    update(&mut s, "share.face.lock", "1");
    update(&mut s, "share.face.variant", "2");
    assert_eq!(s["face_result"]["hair"], 67);
    update(&mut s, "share.face.add", "");
    let mut second = obs.clone();
    second["hairStyle"] = json!("long");
    second["compare"] = json!("JPEG");
    update(&mut s, "share.event.face_ready", &second.to_string());
    assert_eq!(s["face_samples"][1].get("compare"), None);
    assert_eq!(s["face_result"]["hair"], 67);
    update(&mut s, "share.retouch", "");
    assert!(!s.to_string().contains("JPEG"));
    assert_eq!(s["route"], "editor");
    assert_eq!(s["db"]["draft"]["hair"], 67);
}

#[test]
fn restoration_is_explicit_and_preserves_extension_data() {
    let mut s = enter("share.backup");
    let mut backup = s["db"].clone();
    backup["future"] = json!([2, 4, 8]);
    backup["people"] = json!([starter(1)]);
    update(&mut s, "share.event.backup", &backup.to_string());
    assert!(list(&s["db"]["people"]).is_empty());
    assert_eq!(s["route"], "share.restore");
    update(&mut s, "share.restore", "");
    assert_eq!(s["restore"], true);
    assert_eq!(s["dirty"], true);
    assert_eq!(s["db"]["future"], json!([2, 4, 8]));
}

#[test]
fn release_must_be_stable_and_match_project() {
    let major = env!("CARGO_PKG_VERSION_MAJOR").parse::<u32>().unwrap() + 1;
    let version = format!("{major}.0.0");
    let name = format!("MiiPlaza-{version}.apk");
    let mut data = json!({"tag_name":format!("v{version}"),"draft":false,"prerelease":false,
        "assets":[{"name":name,"size":10000,"state":"uploaded","digest":format!("sha256:{}","a".repeat(64)),
        "browser_download_url":format!("https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v{version}/{name}")}]});
    assert_eq!(inspect::check(&data).unwrap()["state"], "available");
    data["prerelease"] = json!(true);
    assert!(inspect::check(&data).is_none());
    data["prerelease"] = json!(false);
    data["assets"][0]["browser_download_url"] = json!("https://example.com");
    assert!(inspect::check(&data).is_none());
}

#[test]
fn qr_replies_are_one_shot_not_navigation_or_repainting() {
    let mut s = enter("share");
    assert_eq!(screen(&s)["share_music"], 1);
    update(&mut s, "share.qr", "mii");
    assert_eq!(screen(&s)["share_music"], 2);
    let id = num(&s["share_id"]);
    update(&mut s, "share.event.qr", &format!("{}:OLD", id - 1));
    assert!(s["qr"].is_null());
    update(&mut s, "share.event.qr", &format!("{id}:NEW"));
    assert_eq!(screen(&s)["share_music"], 3);
    assert_eq!(s["cue"].take(), "qr");
    update(&mut s, "share.event.qr", &format!("{id}:NEW"));
    assert!(s["cue"].is_null());
    update(&mut s, "back", "");
    assert_eq!(s["route"], "share");
    assert!(s["qr"].is_null());
}

#[test]
fn guide_request_contains_the_same_converted_avatar_as_the_preview() {
    let mut s = enter("share.console");
    for id in 0..5 {
        update(&mut s, "share.console", &id.to_string());
        let preview = screen(&s)["scene"]["avatar"].clone();
        update(&mut s, "share.guide", "");
        assert_eq!(s["effect"]["action"], "native.share.guide");
        let body: Value = serde_json::from_str(text(&s["effect"]["arg"])).unwrap();
        assert_eq!(preview, body["avatar"]);
        assert_eq!(list(&body["steps"]).len(), 10);
    }
}
