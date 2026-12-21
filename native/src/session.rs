//! One session per activity. The caller serializes commands on a worker, never
//! on the UI or GL threads. Persistent state is limited to the "db" subtree.
use crate::{app, create, share};
use serde_json::{json, Value};
use std::fs::{self, File};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

pub struct Session {
    root: PathBuf,
    state: Value,
    reserve: u64,
    free: u64,
    ram: u64,
    bytes: u64,
    frames: u64,
    count: usize,
}
const MIB: u64 = 1 << 20;
const GIB: u64 = 1024 * MIB;

fn valid(raw: &str) -> bool {
    serde_json::from_str::<Value>(raw).is_ok_and(|v| app::valid_db(&v))
}
fn replace(path: &Path, bytes: &[u8]) -> io::Result<()> {
    let tmp = path.with_added_extension("new");
    let mut f = File::create(&tmp)?;
    f.write_all(bytes)?;
    f.sync_all()?;
    fs::rename(tmp, path)?;
    File::open(path.parent().unwrap())?.sync_all()
}
fn as_create(id: &str) -> bool {
    matches!(id, "photo" | "animation" | "life" | "games" | "create") || id.starts_with("create.")
}

impl Session {
    pub fn open(root: &Path) -> Result<Self, String> {
        let mut read = None;
        let mut existed = false;
        for name in ["plaza.json", "plaza.json.bak"] {
            let path = root.join(name);
            if !path.try_exists().map_err(|e| e.to_string())? {
                continue;
            }
            existed = true;
            if let Ok(raw) = fs::read_to_string(path) {
                if let Some(db) = serde_json::from_str::<Value>(&raw)
                    .ok()
                    .filter(app::valid_db)
                {
                    read = Some((raw.len() as u64, db));
                    break;
                }
            }
        }
        if read.is_none() && existed {
            return Err("Sauvegarde illisible. Les fichiers d’origine ont été préservés.".into());
        }
        let (bytes, mut state) = match read {
            Some((size, db)) => (size, app::from_db(db)),
            None => (0, app::initial("")),
        };
        if state["db"]["settings"]["live"] == true {
            app::navigate(&mut state, "life");
        }
        let reserve = fs::read_to_string(root.join("plaza.reserve"))
            .ok()
            .and_then(|v| v.trim().parse().ok())
            .filter(|v| [1, 2, 5, 10].contains(v))
            .unwrap_or(2);
        let count = state["db"]["people"].as_array().map_or(0, Vec::len);
        Ok(Self {
            root: root.into(),
            state,
            count,
            reserve,
            free: 0,
            ram: 0,
            bytes,
            frames: 0,
        })
    }

    fn save(&mut self, restore: bool) -> io::Result<()> {
        let path = self.root.join("plaza.json");
        if !app::valid_db(&self.state["db"]) {
            return Err(io::Error::other("Données incomplètes"));
        }
        let raw = serde_json::to_string(&self.state["db"])?;
        let size = raw.len() as u64;
        let n = self.state["db"]["people"].as_array().map_or(0, Vec::len);
        let required = size + self.bytes * 2 + 4 * MIB;
        if n > self.count && self.free < self.reserve * GIB + required {
            return Err(io::Error::other(
                "Marge de stockage atteinte. Vérifie Énergie et stockage.",
            ));
        }
        if self.free < required {
            return Err(io::Error::other("Espace libre insuffisant"));
        }
        if self.bytes > 0 {
            // Validate before rotating. An interrupted write may have left only
            // the .bak, which must be snapshotted before the next edit, too.
            let fallback = self.root.join("plaza.json.bak");
            let primary = fs::read_to_string(&path).ok().filter(|v| valid(v));
            let recovered = primary.is_none();
            let prev = primary
                .or_else(|| fs::read_to_string(&fallback).ok().filter(|v| valid(v)))
                .ok_or_else(|| io::Error::other("Aucune copie saine. Fichiers préservés."))?;
            let backup = self.root.join("plaza.before-3.json");
            if !backup.try_exists()? {
                replace(&backup, prev.as_bytes())?;
            }
            if restore {
                replace(
                    &self.root.join("plaza.before-restore.json"),
                    prev.as_bytes(),
                )?;
            }
            if !recovered {
                replace(&fallback, prev.as_bytes())?;
            }
        }
        replace(&path, raw.as_bytes())?;
        self.count = n;
        self.bytes = size;
        Ok(())
    }
    fn diagnostics(&self) -> Value {
        let n = self.state["db"]["people"].as_array().map_or(0, Vec::len) as u64;
        let record = (self.bytes / n.max(1)).max(2400);
        let extra = self
            .free
            .saturating_sub(self.reserve * GIB + 4 * MIB + self.bytes * 2)
            / (record * 3);
        let room = if self.ram == 0 {
            extra
        } else {
            (self.ram / 64).saturating_sub(self.bytes) / record
        };
        let total = ((n + extra.min(room)) / 100 * 100).max(n);
        json!({"title":"Énergie et stockage","items":[
           {"type":"section","label":"Rendu à la demande"},
           {"type":"text","label":format!("{} images 3D dessinées depuis l’ouverture. Une scène immobile ne demande aucune image supplémentaire.",self.frames)},
           {"type":"button","label":"Actualiser la mesure","icon":"rotate","action":"diag.refresh"},
           {"type":"button","label":"Mesurer le rendu 3D","detail":"12 images hors écran • 640 × 640","icon":"quality","action":"native.bench","arg":self.state["avatar"].to_string()},
           {"type":"text","label":self.state["timing"].as_str().unwrap_or("Le test propose un profil sans modifier tes réglages.")},
           {"type":"section","label":"Capacité de la bibliothèque"},
           {"type":"text","label":format!("{n} Mii enregistrés • {:.2} Gio libres\nEstimation de capacité : {total} Mii",self.free as f64/GIB as f64)},
           {"type":"section","label":"Garder libre"},
           {"type":"row","items":([1u64,2,5,10]).iter().map(|&g|json!({"type":"button","label":format!("{} Gio",g),"action":"diag.reserve","arg":g.to_string(),"selected":self.reserve==g})).collect::<Vec<_>>()},
           {"type":"text","label":"La mesure prévoit trois copies sur disque et réserve de la mémoire pour la restauration. Le total est arrondi à la centaine inférieure."}
        ]})
    }
    pub fn step(&mut self, action: &str, arg: &str, free: u64, ram: u64, frames: u64) -> Value {
        self.free = free;
        self.ram = ram;
        self.frames = frames;
        let s = &mut self.state;
        let was_screen = s["route"] == "share.screen";
        let was_pass = s["route"] == "share.pass";
        let was_pack = s["route"] == "share.memes";
        let was_life = s["route"] == "life";
        let route = s["route"].as_str().unwrap_or_default();
        match action {
            "back" if s["confirm"].is_string() => app::update(s, action, arg),
            "pieces.scan" | "pieces.clean" if route == "dressing" => {
                app::pieces::run(s, &self.root, action)
            }
            "" | "diag.refresh" => {}
            "share.recover" | "share.legacy" if route == "share.backup" => {
                let name = if action == "share.recover" {
                    "plaza.before-restore.json"
                } else {
                    "plaza.before-3.json"
                };
                let path = self.root.join(name);
                let copy = fs::metadata(&path)
                    .ok()
                    .filter(|m| m.is_file() && m.len() <= ram / 64)
                    .and_then(|_| fs::read_to_string(path).ok());
                share::update(s, "share.event.backup", copy.as_deref().unwrap_or(""));
            }
            "share.event.backup_ready" => {
                // A fixed private path, never a path from the incoming document.
                let path = self.root.join("plaza-incoming.json");
                let pending = fs::metadata(&path)
                    .ok()
                    .filter(|m| route == "share.backup" && m.is_file() && m.len() <= ram / 64)
                    .and_then(|_| fs::read_to_string(&path).ok());
                let _ = fs::remove_file(path);
                share::update(s, "share.event.backup", pending.as_deref().unwrap_or(""));
            }
            "diag.result" if route == "diag" => {
                s["timing"] = json!(arg);
            }
            "diag.reserve" => {
                if let Ok(g @ (1 | 2 | 5 | 10)) = arg.parse::<u64>() {
                    if replace(&self.root.join("plaza.reserve"), arg.as_bytes()).is_ok() {
                        self.reserve = g;
                    }
                }
            }
            _ if action.starts_with("share.")
                || (action == "back" && route.starts_with("share")) =>
            {
                share::update(s, action, arg)
            }
            _ if action.starts_with("create.") || (action == "back" && as_create(route)) => {
                create::update(s, action, arg)
            }
            _ => app::update(s, action, arg),
        }
        if s["route"] == "share.backup" {
            s["can_recover"] = json!(self.root.join("plaza.before-restore.json").is_file());
            s["can_legacy"] = json!(self.root.join("plaza.before-3.json").is_file());
        }
        if was_screen && s["route"] != "share.screen" {
            share::screen::leave(s);
        }
        if was_pass && s["route"] != "share.pass" {
            s["pass"] = Value::Null;
        }
        if was_pack && s["route"] != "share.memes" {
            s["pack"] = Value::Null;
        }
        // Coalesce encounters with an existing write, a visit to a social
        // screen or departure. Panning alone must not rewrite 500 profiles.
        if was_life
            && (s["dirty"] == true
                || s["route"] != "life"
                || s["life"]["tab"].as_u64().unwrap_or_default() != 0)
        {
            crate::create::life::collect(s);
        }
        if was_life && s["route"] != "life" {
            crate::crowd::clear();
        }
        if s["route"] != "create.cinema" && s["film"].is_object() {
            s["film"]["audio"] = Value::Null;
            s["film"]["single"] = Value::Null;
            s["film"]["duo"] = Value::Null;
            s["film"]["mixer"] = json!(false);
            s["film"]["playing"] = json!(false);
        }
        let dirty = s["dirty"].take() == true;
        let restore = s["restore"].take() == true;
        if dirty {
            if let Err(e) = self.save(restore) {
                let msg = format!("Enregistrement impossible. {e}");
                if let Ok(old) = Self::open(&self.root) {
                    self.state = old.state;
                }
                self.state["toast"] = json!(msg);
                self.state["effect"] = Value::Null;
            }
        }
        let s = &self.state;
        let route = s["route"].as_str().unwrap_or("home");
        let mut page = if s["confirm"].is_string() {
            app::screen(s)
        } else if route == "diag" {
            self.diagnostics()
        } else if route.starts_with("share") {
            share::screen(s)
        } else if as_create(route) {
            create::screen(s)
        } else {
            app::screen(s)
        };
        let opts = &s["db"]["settings"];
        if page["id"].is_null() {
            page["id"] = json!(route);
        }
        if let Some(obj) = page.as_object_mut() {
            obj.retain(|_, v| !v.is_null());
        }
        page["route"] = json!(route);
        page["settings"] = opts.clone();
        for key in ["dark", "accent", "contrast", "reading"] {
            page[key] = opts[key].clone();
        }
        if let Some(obj) = page["scene"].as_object_mut() {
            for field in [
                "limit",
                "adaptive",
                "quality",
                "light",
                "post",
                "bloom",
                "ao",
                "shadow",
                "fxaa",
                "vignette",
                "vibrance",
                "ink_width",
                "region",
                "display_mode",
                "retro_scale",
            ] {
                if !opts[field].is_null() {
                    obj.entry(field).or_insert_with(|| opts[field].clone());
                }
            }
            obj.entry("avatar").or_insert_with(|| s["avatar"].clone());
            let styles = [
                "satin", "nes", "snes", "gb", "n64", "wii", "3ds", "wiiu", "vb", "switch",
            ];
            let style = styles
                .get(opts["console"].as_u64().unwrap_or(0) as usize)
                .unwrap_or(&"satin");
            obj.entry("style")
                .or_insert_with(|| json!(opts["style"].as_str().unwrap_or(style)));
            obj.entry("exposure")
                .or_insert_with(|| json!(opts["exposure"].as_f64().unwrap_or(100.) / 100.));
        }
        for k in ["toast", "effect", "cue", "arrival"] {
            let v = self.state[k].take();
            if !v.is_null() {
                page[k] = v;
            }
        }
        page
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn folder(id: &str) -> PathBuf {
        let p = std::env::temp_dir().join(format!("plaza-{}-{}", std::process::id(), id));
        fs::create_dir_all(&p).unwrap();
        p
    }
    fn step(session: &mut Session, a: &str, b: &str) -> Value {
        session.step(a, b, 24 * GIB, 6 * GIB, 1)
    }
    #[test]
    fn graphics_controls_survive_navigation_and_restore_defaults() {
        let root = folder("graphic-controls");
        let mut s = Session::open(&root).unwrap();
        step(&mut s, "go", "settings");
        step(&mut s, "pref.tab", "visual");
        step(&mut s, "pref.style", "cel");
        let cel = step(&mut s, "pref.ink_width", "240");
        assert_eq!(cel["scene"]["ink_width"], 200);
        assert!(cel.to_string().contains("pref.ink_width"));
        assert_eq!(step(&mut s, "pref.vibrance", "-30")["scene"]["vibrance"], 0);
        let nes = step(&mut s, "pref.style", "nes");
        assert!(nes.to_string().contains("pref.region"));
        assert!(nes.to_string().contains("pref.retro_scale"));
        assert_eq!(nes["scene"]["retro_scale"], 1);
        assert_eq!(
            step(&mut s, "pref.retro_scale", "5")["scene"]["retro_scale"],
            2
        );
        step(&mut s, "pref.retro_scale", "0");
        assert!(!nes.to_string().contains("pref.ink_width"));
        assert_eq!(step(&mut s, "pref.region", "1")["scene"]["region"], 1);
        assert!(step(&mut s, "pref.style", "wiiu")
            .to_string()
            .contains("pref.display_mode"));
        step(&mut s, "pref.display_mode", "1");
        let mut s = Session::open(&root).unwrap();
        step(&mut s, "go", "settings");
        let page = step(&mut s, "pref.tab", "visual");
        assert_eq!(page["scene"]["display_mode"], 1);
        assert_eq!(page["scene"]["retro_scale"], 0);
        assert!(!page.to_string().contains("pref.retro_scale"));
        assert_eq!(page["scene"]["style"], "wiiu");
        let page = step(&mut s, "pref.reset_visual", "");
        for (key, n) in [
            ("ink_width", 100),
            ("vibrance", 65),
            ("region", 0),
            ("display_mode", 0),
            ("retro_scale", 1),
        ] {
            assert_eq!(page["scene"][key], n);
        }
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn saver_preference_survives_restart_and_recovery_requires_confirmation() {
        let root = folder("limit");
        let mut s = Session::open(&root).unwrap();
        assert_eq!(step(&mut s, "", "")["settings"]["power_saver"], true);
        step(&mut s, "pref.power_saver", "false");
        step(&mut s, "pref.quality", "2");
        let mut s = Session::open(&root).unwrap();
        let page = step(&mut s, "go", "share.backup");
        assert_eq!(page["settings"]["power_saver"], false);
        assert_eq!(page["settings"]["quality"], 2);
        assert!(page.to_string().contains("share.legacy"));
        assert_eq!(step(&mut s, "share.legacy", "")["route"], "share.restore");
        assert_eq!(step(&mut s, "back", "")["settings"]["quality"], 2);
        step(&mut s, "share.legacy", "");
        step(&mut s, "share.restore", "");
        step(&mut s, "go", "share.backup");
        assert_eq!(step(&mut s, "share.recover", "")["route"], "share.restore");
        assert_eq!(step(&mut s, "share.restore", "")["settings"]["quality"], 2);
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn install_edit_restart_then_trash() {
        let root = folder("fresh");
        let mut s = Session::open(&root).unwrap();
        assert_eq!(step(&mut s, "", "")["route"], "home");
        assert_eq!(step(&mut s, "go", "new")["route"], "new");
        for (k, v) in [
            ("template", "4"),
            ("category", "1"),
            ("set.island_hair", "8"),
            ("set.name", "Élodie"),
        ] {
            assert_eq!(step(&mut s, k, v)["route"], "editor");
        }
        let page = step(&mut s, "save", "");
        assert_eq!(page["route"], "profile", "{:?}", page["toast"]);
        let mut session = Session::open(&root).unwrap();
        assert_eq!(session.state["avatar"]["name"], "Élodie");
        assert_eq!(session.state["avatar"]["island_hair"], 8);
        assert!(app::valid_db(&session.state["db"]));
        for (k, v) in [
            ("go", "library"),
            ("favorite", "0"),
            ("trash", "0"),
            ("trash.confirm", ""),
            ("restore", "0"),
        ] {
            step(&mut session, k, v);
        }
        let r = Session::open(&root).unwrap();
        assert_eq!(r.state["db"]["people"][0]["fav"], true);
        assert_ne!(r.state["db"]["people"][0]["trash"], true);
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn import_file_requires_confirmation_and_never_uses_an_external_path() {
        let root = folder("incoming");
        let mut session = Session::open(&root).unwrap();
        let incoming = root.join("plaza-incoming.json");
        let mut other = session.state["db"].clone();
        other["people"] = json!([app::fresh(3)]);
        step(&mut session, "go", "share.backup");
        fs::write(&incoming, other.to_string()).unwrap();
        let page = step(&mut session, "share.event.backup_ready", "../plaza.json");
        assert!(!incoming.exists());
        assert_eq!(page["route"], "share.restore");
        assert_eq!(session.count, 0);
        step(&mut session, "share.restore", "");
        assert_eq!(Session::open(&root).unwrap().count, 1);
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn incomplete_primary_and_untitled_draft() {
        let root = folder("incomplete");
        let mut old = app::initial("")["db"].clone();
        old["people"] = json!([app::fresh(1)]);
        old["draft"] = app::fresh(0);
        old["draft"]["name"] = json!("");
        let b = old.to_string();
        fs::write(
            root.join("plaza.json"),
            r#"{"version":1,"people":[],"settings":{}}"#,
        )
        .unwrap();
        fs::write(root.join("plaza.json.bak"), &b).unwrap();
        let mut s = Session::open(&root).unwrap();
        assert_eq!(s.count, 1);
        s.free = 24 * GIB;
        s.save(true).unwrap();
        step(&mut s, "favorite", "0");
        for name in ["plaza.before-3.json", "plaza.before-restore.json"] {
            assert_eq!(fs::read_to_string(root.join(name)).unwrap(), b);
        }
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn preserve_legacy_and_broken_primary() {
        let root = folder("backup");
        let mut old = app::initial("")["db"].clone();
        old["people"] = json!([app::fresh(2), app::fresh(5)]);
        old["selected"] = json!(1.0);
        old["films"] = json!([{"label":"Vacances","shots":[1,4,0]}]);
        old["scores"]["best"] = json!(52);
        let b = old.to_string();
        fs::write(root.join("plaza.json"), "{").unwrap();
        assert!(Session::open(&root).is_err());
        fs::write(root.join("plaza.json.bak"), &b).unwrap();
        let mut s = Session::open(&root).unwrap();
        assert_eq!(s.state["avatar"]["name"], old["people"][1]["name"]);
        step(&mut s, "favorite", "1");
        assert_eq!(fs::read_to_string(root.join("plaza.json.bak")).unwrap(), b);
        step(&mut s, "go", "settings");
        step(&mut s, "pref.quality", "2");
        step(&mut s, "pref.style", "cel");
        let r = Session::open(&root).unwrap();
        assert_eq!(r.state["db"]["films"], old["films"]);
        assert_eq!(r.state["db"]["scores"], old["scores"]);
        assert_eq!(r.state["db"]["settings"]["style"], "cel");
        assert!(root.join("plaza.before-3.json").exists());
        fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn screens_and_back() {
        let root = folder("views");
        for dest in [
            "settings",
            "library",
            "new",
            "dressing",
            "share",
            "share.face",
            "share.backup",
            "share.guide",
            "share.console",
            "share.local",
            "share.inspect",
            "photo",
            "animation",
            "life",
            "games",
            "diag",
        ] {
            let mut s = Session::open(&root).unwrap();
            let page = step(&mut s, "go", dest);
            assert_eq!(page["route"], dest);
            assert!(
                page["title"].is_string() && page["items"].is_array(),
                "{dest}"
            );
            if let Some(obj) = page["scene"].as_object() {
                assert!(obj.get("avatar").is_some_and(|a| a.is_object()));
            }
            step(&mut s, "back", "");
            if dest == "dressing" {
                step(&mut s, "discard", "");
            }
            assert_eq!(s.state["route"], "home", "{dest}");
        }
        fs::remove_dir_all(root).unwrap();
    }
}
