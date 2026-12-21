//! Reclaim only unreferenced private copies of imported accessories.
//! Both scans run on Session's serialized worker. File paths never come from UI.
use super::*;
use std::{
    collections::BTreeSet,
    fs,
    io::{self, BufRead, BufReader},
    path::Path,
};

fn hash(v: &str) -> bool {
    v.len() == 64 && v.bytes().all(|c| c.is_ascii_hexdigit())
}
fn mark(v: &Value, found: &mut BTreeSet<String>) {
    match v {
        Value::Array(a) => a.iter().for_each(|x| mark(x, found)),
        Value::Object(o) => o.values().for_each(|x| mark(x, found)),
        Value::String(x) if hash(x) => {
            found.remove(&x.to_ascii_lowercase());
        }
        _ => {}
    }
}
fn scan(s: &Value, root: &Path) -> io::Result<BTreeSet<String>> {
    let dir = root.join("pieces");
    let mut found = BTreeSet::new();
    if !dir.try_exists()? || !fs::symlink_metadata(&dir)?.is_dir() {
        return Ok(found);
    }
    for entry in fs::read_dir(dir)? {
        let file = entry?;
        let name = file.file_name();
        let Some(stem) = name.to_str().and_then(|n| n.strip_suffix(".glb")) else {
            continue;
        };
        if file.file_type()?.is_file()
            && hash(stem)
            && !stem.bytes().any(|b| b.is_ascii_uppercase())
        {
            found.insert(stem.to_string());
        }
    }
    mark(s, &mut found);
    // Keep references in the on-disk recovery copies. Scan quoted strings
    // incrementally instead of materialising four complete backup databases.
    for name in [
        "plaza.json",
        "plaza.json.bak",
        "plaza.before-restore.json",
        "plaza.before-3.json",
    ] {
        let path = root.join(name);
        if found.is_empty() || !path.try_exists()? {
            continue;
        }
        let reader = BufReader::new(fs::File::open(path)?);
        for part in reader.split(b'"') {
            let p = part?;
            if p.len() == 64 {
                if let Ok(key) = std::str::from_utf8(&p) {
                    found.remove(&key.to_ascii_lowercase());
                }
            }
        }
    }
    Ok(found)
}
pub(crate) fn run(s: &mut Value, root: &Path, action: &str) {
    let deleting = action == "pieces.clean";
    if deleting && s["confirm"] != "pieces" {
        return;
    }
    let previous = s["piece_candidates"].take();
    s["confirm"] = Value::Null;
    let Ok(unused) = scan(s, root) else {
        return toast(s, "Vérification impossible. Aucun nettoyage effectué.");
    };
    if unused.is_empty() {
        return toast(s, "Aucun accessoire inutilisé.");
    }
    if !deleting || previous != json!(unused) {
        s["piece_candidates"] = json!(unused);
        s["confirm"] = json!("pieces");
        return;
    }
    let count = unused
        .iter()
        .filter(|key| fs::remove_file(root.join("pieces").join(format!("{key}.glb"))).is_ok())
        .count();
    toast(
        s,
        &format!("{count} copie(s) supprimée(s) sur {}.", unused.len()),
    );
}
