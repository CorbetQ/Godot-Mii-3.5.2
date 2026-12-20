use super::*;
const VERSION: &str = env!("CARGO_PKG_VERSION");
fn version(v: &str) -> Option<[u32; 3]> {
    let mut parts = v.split('.');
    let mut out = [0; 3];
    for n in &mut out {
        let p = parts.next()?;
        if p.is_empty() || p.len() > 6 || !p.bytes().all(|c| c.is_ascii_digit()) {
            return None;
        }
        *n = p.parse().ok()?;
        if n.to_string() != p {
            return None;
        }
    }
    parts.next().is_none().then_some(out)
}
pub(super) fn check(v: &Value) -> Option<Value> {
    if v["draft"] != false || v["prerelease"] != false {
        return None;
    }
    let id = text(&v["tag_name"]).strip_prefix('v')?;
    if version(id)? <= version(VERSION)? {
        return Some(json!({"state":"current"}));
    }
    let name = format!("MiiPlaza-{id}.apk");
    let expected =
        format!("https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v{id}/{name}");
    for a in list(&v["assets"]) {
        if a["name"] != name || a["state"] != "uploaded" || a["browser_download_url"] != expected {
            continue;
        }
        let hash = text(&a["digest"]).strip_prefix("sha256:")?.to_lowercase();
        let size = a["size"].as_u64()?;
        if hash.len() != 64
            || !hash.bytes().all(|b| b.is_ascii_hexdigit())
            || !(1..=268435456).contains(&size)
        {
            continue;
        }
        return Some(json!({"state":"available","digest":hash,"version":id,"size":size}));
    }
    None
}

pub fn updates(s: &Value) -> Value {
    let ver = &s["update"];
    let mut items = vec![section(&format!("Mii Plaza {VERSION}"))];
    match text(&ver["state"]) {
        "checking" => items.push(line("Recherche sur GitHub…")),
        "available" => items.extend([
            line(format!(
                "Version {} · {:.1} Mio",
                text(&ver["version"]),
                num(&ver["size"]) as f64 / 1048576.
            )),
            cta("Télécharger", "share.update.fetch", "", "receive"),
        ]),
        "progress" => items.extend([
            line(format!("Téléchargement · {} %", text(&ver["detail"]))),
            btn("Annuler", "share.update.cancel", "", ""),
        ]),
        "ready" | "permission" => {
            items.push(line(if ver["state"] == "permission" {
                "Autorise l’installation depuis Mii Plaza puis relance l’installation."
            } else {
                "Signature et intégrité vérifiées."
            }));
            items.push(cta("Installer", "share.update.install", "", "receive"));
        }
        _ => {
            if ver["state"] == "current" {
                items.push(line("Ta version est à jour."))
            }
            if ver["state"] == "failed" {
                items.push(line(text(&ver["detail"])))
            }
            items.push(cta(
                "Rechercher une mise à jour",
                "share.update.check",
                "",
                "search",
            ));
        }
    }
    items.push(line("Seules les versions stables du dépôt du projet sont proposées. Ta bibliothèque ne quitte pas cet appareil."));
    json!({"title":"Mises à jour","items":items})
}

pub fn event(s: &mut Value, kind: &str, arg: &str) {
    if kind == "snapshot" {
        let Some((id, data)) = arg.split_once(':') else {
            return;
        };
        if id.parse::<i32>().ok() == Some(num(&s["share_id"])) && s["snapshot"].is_object() {
            s["snapshot"]["data"] = json!(data);
        }
        return;
    }
    if kind == "inspect_json" {
        let Some(v) = B64
            .decode(arg)
            .ok()
            .filter(|b| b.len() <= 1024 * 1024)
            .and_then(|b| serde_json::from_slice::<Value>(&b).ok())
        else {
            return toast(s, "JSON invalide.");
        };
        s["inspect_data"] = json!({"value":v});
        s["inspect_mode"] = json!(2);
        s["inspect_at"] = json!(0);
        return;
    }
    if kind == "release" {
        s["update"]=serde_json::from_str::<Value>(arg).ok().as_ref().and_then(check)
            .unwrap_or_else(||json!({"state":"failed","detail":"Version stable introuvable ou fichier incomplet."}));
    } else if let Some(state) = kind.strip_prefix("update_") {
        s["update"] = json!({"state":state,"detail":arg})
    }
}
pub fn update(s: &mut Value, action: &str, arg: &str) {
    match action {
        "share.update.check" => {
            s["update"] = json!({"state":"checking"});
            effect(s, "check", "")
        }
        "share.update.fetch" if s["update"]["state"] == "available" => {
            effect(s, "fetch", s["update"].clone());
            s["update"] = json!({"state":"progress","detail":"0"})
        }
        "share.update.cancel" => effect(s, "cancel", ""),
        "share.update.install" => effect(s, "install", ""),
        "share.inspect.mode" => {
            let mode = arg.parse::<usize>().unwrap_or(0).min(5);
            s["inspect_mode"] = json!(mode);
            if mode >= 4 {
                request_console(s, mode)
            } else {
                s["snapshot"] = Value::Null;
            }
            s["inspect_at"] = json!(0)
        }
        "share.inspect.layer" => {
            s["inspect_layer"] = json!(arg.parse::<u8>().unwrap_or(0).min(2));
            s["inspect_at"] = json!(0);
        }
        "share.inspect.page" => {
            s["inspect_at"] = json!(arg.parse::<usize>().unwrap_or(0).min(1_000_000))
        }
        "share.inspect.clear" => {
            s["inspect_data"] = Value::Null;
            s["inspect_at"] = json!(0)
        }
        "share.inspect.export" => {
            if let Some(raw) = console::char_bytes(&s["avatar"], None) {
                file(
                    s,
                    "CharInfo.bin",
                    "application/octet-stream",
                    &B64.encode(raw),
                    "save",
                )
            }
        }
        _ => {}
    }
}

fn table(value: &Value, prefix: &str, rows: &mut Vec<String>) {
    if rows.len() >= 4096 {
        return;
    }
    match value {
        Value::Array(a) if !a.is_empty() => {
            for (i, v) in a.iter().enumerate() {
                if rows.len() >= 4096 {
                    break;
                }
                table(v, &format!("{prefix}[{i}]"), rows)
            }
        }
        Value::Object(map) if !map.is_empty() => {
            for (k, v) in map {
                if rows.len() >= 4096 {
                    break;
                }
                table(
                    v,
                    &format!("{prefix}.{}", k.chars().take(40).collect::<String>()),
                    rows,
                )
            }
        }
        _ => rows.push(format!(
            "{}    {}",
            prefix.chars().take(90).collect::<String>(),
            value.to_string().chars().take(128).collect::<String>()
        )),
    }
}
pub fn screen(s: &Value) -> Value {
    let mut items = vec![picker(s)];
    let mode = num(&s["inspect_mode"]) as usize;
    items.push(tabs(
        &[
            "CharInfo",
            "QR Plaza",
            "JSON",
            "Tableau",
            "Wii U / 3DS",
            "Switch 2",
        ],
        mode,
        "share.inspect.mode",
    ));
    let file = codec::file(&s["avatar"]);
    let mut rows = Vec::new();
    if mode == 0 {
        // Show only stable fields. An avatar without a saved console ID receives
        // a new UUID at export, so those bytes have no stored value yet.
        if let Some(bytes) = console::char_bytes(&s["avatar"], None) {
            items.push(btn("Exporter .bin", "share.inspect.export", "", "file"));
            for (i, b) in bytes.iter().enumerate() {
                let name = field(i);
                let val = if i < 16 && text(&s["avatar"]["raw"]).is_empty() {
                    "Créé à l’export".into()
                } else {
                    format!("{b:02X}  ·  {b}")
                };
                rows.push(format!("{i:02}   {name}    {val}"));
            }
        }
    } else if mode == 1 {
        if let Some(encoded) = codec::pack("MP1:", &file) {
            items.push(line("MP1: identifie le format. Le reste est du JSON compressé avec zlib puis encodé en Base64."));
            rows.extend(
                encoded
                    .as_bytes()
                    .chunks(24)
                    .enumerate()
                    .map(|(i, b)| format!("{:04}   {}", i * 24, String::from_utf8_lossy(b))),
            );
        }
    } else if mode >= 4 {
        if s["snapshot"]["source"] == file && s["snapshot"]["mode"] == mode {
            console_rows(s, &mut items, &mut rows);
        } else {
            items.push(btn(
                "Préparer le QR",
                "share.inspect.mode",
                &mode.to_string(),
                "qr",
            ));
        }
    } else {
        items.push(btn(
            "Ouvrir un fichier JSON",
            "share.pick",
            "inspect_json",
            "file",
        ));
        let v = s["inspect_data"].get("value").unwrap_or(&file);
        if s["inspect_data"].is_object() {
            items.push(btn("Revenir au Mii", "share.inspect.clear", "", "portrait"))
        }
        if mode == 2 {
            let code = serde_json::to_string_pretty(v).unwrap_or_default();
            rows.extend(
                code.lines()
                    .map(|l| l.chars().take(256).collect::<String>())
                    .take(4096),
            )
        } else {
            table(v, "$", &mut rows)
        }
        if rows.len() == 4096 {
            items.push(line("Aperçu limité aux 4 096 premières lignes."))
        }
    }
    let pages = rows.len().div_ceil(16).max(1);
    let at = (num(&s["inspect_at"]) as usize).min(pages - 1);
    items.push(row([
        btn(
            "‹",
            "share.inspect.page",
            &at.saturating_sub(1).to_string(),
            "",
        ),
        btn(
            &format!("{} / {}", at + 1, pages),
            "share.inspect.page",
            "0",
            "",
        ),
        btn(
            "›",
            "share.inspect.page",
            &((at + 1).min(pages - 1)).to_string(),
            "",
        ),
    ]));
    items.push(line(
        rows[at * 16..((at + 1) * 16).min(rows.len())].join("\n"),
    ));
    json!({"title":"Explorateur","items":items})
}

fn request_console(s: &mut Value, mode: usize) {
    let avatar = &s["avatar"];
    let Some(base) = console::char_bytes(&console::convert(avatar, 1), Some(sex(s))) else {
        return;
    };
    let expanded = if mode == 5 {
        let Some(data) = console::char_bytes(&console::convert(avatar, 4), Some(sex(s))) else {
            return;
        };
        B64.encode(data)
    } else {
        String::new()
    };
    let record = codec::file(avatar);
    let id = sequence(s);
    s["snapshot"] = json!({"source":record,"mode":mode});
    s["inspect_layer"] = json!(0);
    s["inspect_at"] = json!(0);
    effect(
        s,
        "inspect",
        json!({"id":id,"base":B64.encode(base),"expanded":expanded}),
    );
}

fn field(n: usize) -> &'static str {
    match n {
        0..=15 => "Identifiant",
        16..=37 => "Nom UTF-16",
        38 => "Police",
        39 => "Couleur",
        40 => "Genre",
        41 => "Taille",
        42 => "Corpulence",
        43 => "Type",
        44 => "Région",
        45..=87 => super::tables::LABELS[n - 45],
        _ => "Réservé",
    }
}

fn describe_ver(i: usize, layout: &[u8]) -> String {
    if (48..72).contains(&i) {
        let at = (i - 48) * 8;
        let mut labels = Vec::new();
        for &offset in layout.get(at..at + 8).unwrap_or_default() {
            if offset >= 45 {
                let name = field(offset as usize);
                if !labels.contains(&name) {
                    labels.push(name)
                }
            }
        }
        if !labels.is_empty() {
            return labels.join(" / ");
        }
    }
    match i {
        0 => "Version",
        1 => "Droits",
        2..=3 => "Origine",
        4..=11 => "Identifiant système",
        12..=15 => "Identifiant Mii",
        16..=21 => "Identifiant de console",
        24 => "Genre",
        25 => "Couleur favorite",
        26..=45 => "Nom UTF-16",
        46 => "Taille",
        47 => "Corpulence",
        72..=91 => "Nom du créateur",
        94..=95 => "CRC-16",
        _ => "Réservé",
    }
    .into()
}

fn console_rows(s: &Value, items: &mut Vec<Value>, rows: &mut Vec<String>) {
    let snapshot = &s["snapshot"];
    let switch = s["inspect_mode"] == 5;
    let Some(data) = snapshot["data"].as_str() else {
        items.push(line("Préparation du QR…"));
        return;
    };
    let parts = data.split(':').collect::<Vec<_>>();
    if parts.len() != if switch { 6 } else { 4 } {
        items.push(line("Ce profil n’a pas pu être converti."));
        return;
    }
    let layer = num(&s["inspect_layer"]) as usize;
    let names = if switch {
        &["QR", "Ver3", "Extension"][..]
    } else {
        &["QR", "Ver3"][..]
    };
    items.push(tabs(names, layer, "share.inspect.layer"));
    if layer == 0 && !parts[0].is_empty() {
        items.push(image(&json!(parts[0])))
    }
    let bytes = |n: usize| {
        parts
            .get(n)
            .and_then(|b| B64.decode(b).ok())
            .unwrap_or_default()
    };
    let raw = bytes([1, 2, 4][layer.min(2)]);
    let layout = bytes(3);
    let extras = bytes(5);
    for (i, b) in raw.iter().enumerate() {
        let label = match layer {
            0 => match i {
                0..=7 => "Nonce",
                8..=95 => "Données Ver3 chiffrées",
                112 => "Switch 2",
                113..=127 => "Extension chiffrée",
                _ => "Authentification",
            },
            2 if (1..=8).contains(&i) => field(extras.get(i - 1).copied().unwrap_or(255) as usize),
            2 if i == 0 => "Version",
            2 => "Réservé",
            _ => {
                rows.push(format!("{i:03}   {b:02X}    {}", describe_ver(i, &layout)));
                continue;
            }
        };
        rows.push(format!("{i:03}   {b:02X}    {label}"));
    }
}
