//! Local reconstruction from console screenshots. Keep pixels and guesses
//! outside the library. One capture changes only its selected category.
use super::tables::*;
use super::*;
use ::image::{imageops, ImageFormat, ImageReader, RgbImage};
use app::data::{BROW_ZERO, EYE_ZERO};
use std::io::Cursor;

const CATEGORIES: [&str; 8] = [
    "Portrait", "Visage", "Cheveux", "Sourcils", "Yeux", "Nez", "Bouche", "Lunettes",
];
const KEYS: [&str; 8] = [
    "", "face", "hair", "brow", "eye", "nose", "mouth", "glasses",
];

struct Sheet {
    models: &'static [i32],
    cols: usize,
    rows: usize,
}

impl Sheet {
    fn new(t: &Value) -> Self {
        let nx = t["source"] == 1;
        let (models, cols, rows): (&[i32], _, _) = match (num(&t["category"]), nx) {
            (1, false) => (&[0, 1, 2, 3, 4, 5, 6, 7], 2, 4),
            (1, true) => (&NX_FACE, 4, 3),
            (2, false) => (&WII_HAIR, 3, 4),
            (2, true) => (&NX_HAIR, 6, 5),
            (3, _) => (&BROWS, if nx { 6 } else { 3 }, 4),
            (4, false) => (&EYES[..48], 3, 4),
            (4, true) => (&EYES, 6, 5),
            (5, false) => (&NOSES[..12], 3, 4),
            (5, true) => (&NOSES, 6, 3),
            (6, false) => (&WII_MOUTH, 3, 4),
            (6, true) => (&NX_MOUTH, 6, 6),
            (7, false) => (&[0, 1, 2, 3, 4, 5, 6, 7, 8], 3, 3),
            (7, true) => (&NX_GLASSES, 5, 4),
            _ => (&[], 1, 1),
        };
        Self { models, cols, rows }
    }
    fn count(&self) -> usize {
        self.cols * self.rows
    }
    fn pages(&self) -> usize {
        self.models.len().div_ceil(self.count()).max(1)
    }
}

fn blank() -> Value {
    let mut d = app::fresh(4);
    d["name"] = json!("Mon Mii");
    d
}

pub fn page(s: &Value) -> Value {
    let t = &s["console_capture"];
    let g = Sheet::new(t);
    let category = num(&t["category"]) as usize;
    let mut items = vec![
        tabs(
            &["Wii", "Switch"],
            num(&t["source"]) as usize,
            "share.screen.source",
        ),
        tabs(&CATEGORIES, category, "share.screen.category"),
    ];
    if g.pages() > 1 {
        let mut pages = Vec::new();
        for n in 0..g.pages() {
            let mut b = btn(
                &format!("Page {}", n + 1),
                "share.screen.sheet",
                &n.to_string(),
                "",
            );
            b["selected"] = json!(n == num(&t["sheet"]) as usize);
            pages.push(b);
        }
        items.push(json!({"type":"tabs","items":pages}));
    }
    if t["png"].is_string() {
        items.push(
            json!({"type":"console_capture","base64":t["png"],"crop":t["crop"],
            "cols":g.cols,"rows":g.rows,"candidate":t["candidate"]}),
        );
        items.push(section(text(&t["result"])));
        if category != 0 {
            items.push(line("Touche une case pour corriger la sélection."));
        }
        items.push(btn(
            "Changer de capture",
            "share.screen.pick",
            "",
            "gallery",
        ));
    } else {
        items.push(line(if category == 0 {
            "Centre le portrait du Mii pour estimer le teint, la couleur des cheveux et les lunettes."
        } else {
            "Choisis la page de l’éditeur, puis recadre l’image sur les cases. Le contour coloré indique la sélection."
        }));
        items.push(cta(
            "Importer une capture",
            "share.screen.pick",
            "",
            "gallery",
        ));
    }
    items.push(line(
        "Change de rubrique pour compléter le même Mii. Les images restent sur cet appareil.",
    ));
    items.push(row([
        btn("Recommencer", "share.screen.reset", "", ""),
        cta("Retoucher", "share.screen.edit", "", "editor"),
    ]));
    let draft = if t["draft"].is_object() {
        t["draft"].clone()
    } else {
        blank()
    };
    json!({"title":"Console2Mii","subtitle":"Reconstitution guidée","items":items,
        "scene":{"avatar":draft,"view":"head","height":158}})
}

pub fn leave(s: &mut Value) {
    s["console_capture"] = Value::Null;
}

pub fn update(s: &mut Value, key: &str, arg: &str) {
    if s["route"] != "share.screen" {
        return;
    }
    let t = &mut s["console_capture"];
    if !t.is_object() {
        *t = json!({"draft": blank(),"category":0,"source":0,"sheet":0});
    }
    let n = arg.parse::<usize>().unwrap_or(usize::MAX);
    match key {
        "source" | "category" if n < if key == "source" { 2 } else { CATEGORIES.len() } => {
            if t[key] != n {
                *t = json!({"source": t["source"],"category": t["category"],"sheet":0,"draft":t["draft"]});
                t[key] = json!(n);
            }
        }
        "sheet" if n < Sheet::new(t).pages() => {
            t["sheet"] = json!(n);
            if t["png"].is_string() {
                select(t, t["candidate"].as_u64().map(|v| v as usize));
            }
        }
        "cell" if t["png"].is_string() && t["category"] != 0 && n < Sheet::new(t).count() => {
            select(t, Some(n))
        }
        "pick" => {
            t["pending"] = json!(true);
            effect(s, "pick", "extra_screen");
        }
        "crop" if t["png"].is_string() => {
            let Ok(rect) = serde_json::from_str::<[f64; 4]>(arg) else {
                return;
            };
            let Some(img) = decode(text(&t["png"])).and_then(|i| region(&i, rect)) else {
                return toast(s, "Cadre trop petit. Agrandis la sélection.");
            };
            t["crop"] = json!(rect);
            analyse(t, &img);
        }
        "edit" => {
            let draft = t["draft"].to_string();
            app::update(s, "import", &draft);
        }
        "reset" => leave(s),
        _ => {}
    }
}

fn decode(data: &str) -> Option<RgbImage> {
    // The Android picker decodes once at a maximum of 1024 px before sending PNG.
    if data.len() > 6_000_000 {
        return None;
    }
    let bytes = B64.decode(data).ok()?;
    let mut reader = ImageReader::with_format(Cursor::new(bytes), ImageFormat::Png);
    let mut limits = ::image::Limits::default();
    limits.max_image_width = Some(1024);
    limits.max_image_height = Some(1024);
    limits.max_alloc = Some(32 << 20);
    reader.limits(limits);
    let img = reader.decode().ok()?.into_rgb8();
    (img.width().min(img.height()) >= 8).then_some(img)
}

pub fn image(s: &mut Value, data: &str) {
    if s["route"] != "share.screen" || s["console_capture"]["pending"] != true {
        return;
    }
    s["console_capture"]["pending"] = Value::Null;
    let Some(img) = decode(data) else {
        return toast(s, "Capture illisible ou trop petite.");
    };
    let t = &mut s["console_capture"];
    t["before"] = t["draft"].clone();
    t["png"] = json!(data);
    t["crop"] = json!([0, 0, 1, 1]);
    analyse(t, &img);
}

fn region(img: &RgbImage, [x, y, w, h]: [f64; 4]) -> Option<RgbImage> {
    if x < 0. || y < 0. || w <= 0. || h <= 0. || x + w > 1.00001 || y + h > 1.00001 {
        return None;
    }
    let px = |f: f64, size: u32| (f * size as f64).round() as u32;
    let (a, b) = (px(x, img.width()), px(y, img.height()));
    let (dw, dh) = (
        px(x + w, img.width()).saturating_sub(a),
        px(y + h, img.height()).saturating_sub(b),
    );
    if dw.min(dh) < 8 {
        return None;
    }
    Some(imageops::crop_imm(img, a, b, dw, dh).to_image())
}

fn analyse(t: &mut Value, img: &RgbImage) {
    let g = Sheet::new(t);
    if !g.models.is_empty() {
        return select(t, highlighted(img, &g));
    }
    t["draft"] = t["before"].clone();
    portrait(&mut t["draft"], img);
    t["candidate"] = Value::Null;
    t["result"] = json!("Couleurs et lunettes estimées");
}

fn select(t: &mut Value, cell: Option<usize>) {
    // A previous guess must not survive an ambiguous crop or a blank cell.
    t["draft"] = t["before"].clone();
    let g = Sheet::new(t);
    let offset = num(&t["sheet"]) as usize * g.count();
    let Some(cell) = cell.filter(|&c| c < g.count() && c + offset < g.models.len()) else {
        t["candidate"] = Value::Null;
        t["result"] = json!("Sélectionne la case à reproduire");
        return;
    };
    let key = KEYS[num(&t["category"]) as usize];
    let id = g.models[cell + offset] as usize;
    let d = &mut t["draft"];
    d[key] = json!(id);
    match key {
        "eye" => d["eye_rot"] = json!(EYE_ZERO[id]),
        "brow" => d["brow_rot"] = json!(BROW_ZERO[id]),
        _ => {}
    }
    t["candidate"] = json!(cell);
    t["result"] = json!(format!(
        "Ligne {} · Case {}",
        cell / g.cols + 1,
        cell % g.cols + 1
    ));
}

fn highlighted(img: &RgbImage, g: &Sheet) -> Option<usize> {
    let (mut best, mut runner, mut winner) = (0.16, 0., None);
    for i in 0..g.count() {
        let mut score = 0.;
        for j in 0..28 {
            let t = 0.12 + 0.76 * j as f64 / 28.;
            for b in [0.04, 0.10, 0.90, 0.96] {
                for (u, v) in [(t, b), (b, t)] {
                    let x = ((i % g.cols) as f64 + u) * img.width() as f64 / g.cols as f64;
                    let y = ((i / g.cols) as f64 + v) * img.height() as f64 / g.rows as f64;
                    let c = img.get_pixel(x as u32, y as u32).0;
                    let hi = c[0].max(c[1]).max(c[2]);
                    let lo = c[0].min(c[1]).min(c[2]);
                    score += (hi - lo) as f64 / hi.max(1) as f64 / 224.;
                }
            }
        }
        if score > best {
            runner = best;
            best = score;
            winner = Some(i);
        } else if score > runner {
            runner = score;
        }
    }
    winner.filter(|_| best - runner > 0.045)
}

fn portrait(d: &mut Value, img: &RgbImage) {
    let img = imageops::resize(img, 100, 100, imageops::FilterType::Triangle);
    let value = |c: [u8; 3]| c[0].max(c[1]).max(c[2]);
    let median = |x0, x1, y0, y1| {
        let mut colors = vec![];
        for x in x0..x1 {
            for y in y0..y1 {
                colors.push(img.get_pixel(x, y).0);
            }
        }
        colors.sort_by_key(|&c| value(c));
        colors[colors.len() / 2]
    };
    let hair = median(32, 68, 12, 24);
    let skin = median(29, 44, 60, 69);
    for (key, [r, g, b]) in [("skin", skin), ("brow_color", hair), ("hair_color", hair)] {
        let hex = format!("{r:02x}{g:02x}{b:02x}");
        let palette: &[i32] = if key == "skin" {
            &NX_SKIN
        } else {
            console::slots(key)
        };
        d[key] = json!(console::nearest(key, &hex, palette));
        d["custom"][key] = json!(hex);
    }
    let mut dark = 0;
    for x in [20, 21, 22, 47, 48, 50, 51, 78, 79, 80] {
        for y in 42..59 {
            if (value(img.get_pixel(x, y).0) as f32) < value(skin) as f32 * 0.46 {
                dark += 1;
            }
        }
    }
    d["glasses"] = json!(i32::from(dark > 18));
}

#[cfg(test)]
mod tests {
    use super::*;
    use ::image::Rgb;

    fn start() -> Value {
        let mut s = app::initial("");
        app::update(&mut s, "go", "share.screen");
        assert_eq!(s["route"], "share.screen");
        s
    }

    fn png(i: &RgbImage) -> String {
        let mut output = Cursor::new(Vec::new());
        i.write_to(&mut output, ImageFormat::Png).unwrap();
        B64.encode(output.into_inner())
    }

    fn receive(s: &mut Value, data: &str) {
        super::super::update(s, "share.screen.pick", "");
        assert_eq!(s["effect"]["arg"], "extra_screen");
        super::super::update(s, "share.event.extra_screen", data);
    }

    #[test]
    fn closing_reader_clears_the_capture_and_ignores_late_callbacks() {
        let root = std::env::temp_dir().join(format!("plaza-capture-{}", std::process::id()));
        let mut session = crate::session::Session::open(&root).unwrap();
        let mut step = |action: &str, arg: &str| session.step(action, arg, 1 << 34, 1 << 33, 0);
        let data = png(&RgbImage::new(32, 32));
        step("go", "share");
        step("go", "share.screen");
        assert_eq!(
            step("share.screen.pick", "")["effect"]["arg"],
            "extra_screen"
        );
        let preview = step("share.event.extra_screen", &data);
        assert_eq!(preview["items"][2]["type"], "console_capture");
        assert_eq!(step("back", "")["route"], "share");
        step("go", "share.screen");
        let stale = step("share.event.extra_screen", &data);
        assert!(!stale.to_string().contains(&data));
        assert_eq!(stale["scene"]["avatar"], blank());
    }

    #[test]
    fn portrait_estimates_colors_and_glasses_without_saving_source() {
        let mut s = start();
        let db = s["db"].clone();
        let img = RgbImage::from_fn(100, 100, |x, y| {
            Rgb(match (x, y) {
                (_, 0..=28) => [74, 46, 16],
                (47..=51, 42..=58) => [0; 3],
                _ => [231, 157, 122],
            })
        });
        let data = png(&img);
        receive(&mut s, &data);
        assert!(page(&s)["items"][2]["base64"] == data);
        let d = &s["console_capture"]["draft"];
        assert_eq!(d["custom"]["hair_color"], "4a2e10");
        assert_eq!(d["custom"]["brow_color"], "4a2e10");
        assert_eq!(d["custom"]["skin"], "e79d7a");
        assert_eq!(d["glasses"], 1);
        assert!(app::valid_avatar(d));
        assert_eq!(s["db"], db);
        update(&mut s, "category", "3");
        assert!(s["console_capture"]["png"].is_null());
        update(&mut s, "edit", "");
        assert_eq!(s["route"], "editor");
        assert_eq!(s["avatar"]["custom"]["skin"], "e79d7a");
        assert!(!s["db"].to_string().contains(&data));
    }

    #[test]
    fn crop_rejects_ambiguous_grid_and_sheet_changes_reuse_manual_choice() {
        let mut s = start();
        update(&mut s, "category", "4");
        let img = RgbImage::from_fn(120, 160, |x, y| {
            if x / 40 == 1 && y / 40 == 2 && !(6..34).contains(&(x % 40)) {
                Rgb([170, 0, 15])
            } else {
                Rgb([224; 3])
            }
        });
        receive(&mut s, &png(&img));
        assert_eq!(s["console_capture"]["candidate"], 7);
        update(&mut s, "crop", "[0,0,1,0.5]");
        assert_eq!(s["console_capture"]["draft"], blank());
        assert!(s["console_capture"]["candidate"].is_null());
        update(&mut s, "cell", "6");
        update(&mut s, "sheet", "2");
        assert_eq!(s["console_capture"]["draft"]["eye"], EYES[30]);
        assert_eq!(
            s["console_capture"]["draft"]["eye_rot"],
            EYE_ZERO[EYES[30] as usize]
        );
        update(&mut s, "category", "3");
        receive(&mut s, &png(&img));
        assert_eq!(s["console_capture"]["draft"]["eye"], EYES[30]);
        assert_eq!(
            s["console_capture"]["draft"]["brow_rot"],
            BROW_ZERO[BROWS[7] as usize]
        );
    }

    #[test]
    fn each_console_sheet_maps_to_valid_editor_models_and_skips_blanks() {
        for source in 0..=1 {
            for (category, key) in KEYS.iter().enumerate().skip(1) {
                let mut t = json!({"source":source,"category":category,"before":blank()});
                let g = Sheet::new(&t);
                for i in 0..g.pages() * g.count() {
                    t["sheet"] = json!(i / g.count());
                    select(&mut t, Some(i % g.count()));
                    if i < g.models.len() {
                        assert_eq!(t["draft"][*key], g.models[i]);
                        assert!(app::valid_avatar(&t["draft"]));
                    } else {
                        assert_eq!(t["draft"], blank());
                        assert!(t["candidate"].is_null());
                    }
                }
            }
        }
    }

    #[test]
    fn malformed_stale_and_duplicate_captures_preserve_other_work() {
        let mut s = start();
        let picture = png(&RgbImage::new(32, 32));
        receive(&mut s, "not-png");
        assert!(s["console_capture"]["png"].is_null());
        image(&mut s, &picture);
        assert!(s["console_capture"]["png"].is_null());
        receive(&mut s, &picture);
        let after = s["console_capture"].clone();
        for arg in ["[1,2,3,4]", "[0,0,-1,1]", "[0,0,0.0001,1]", "NaN"] {
            update(&mut s, "crop", arg);
            assert_eq!(s["console_capture"], after);
        }
        update(&mut s, "pick", "");
        leave(&mut s);
        image(&mut s, &picture);
        assert!(s["console_capture"].is_null());
        assert!(decode(&png(&RgbImage::new(1025, 8))).is_none());
    }
}
