//! Capture the Android scene graph on a Linux EGL pbuffer, without a display.
//! From native/: cargo run --example capture -- --out /tmp/portraits
//! Use --assets /tmp/unpacked-apk/assets to exercise exactly the shipped files,
//! or --scene file.json for a single scene descriptor from the Android bridge.
//! --rtx captures five lit portraits. Use --rtx --crowd for the five plaza views.
//! --matrix exercises styles, lighting, guests, animation, quality and caches.
//! --crowd exercises the plaza, 500 residents, camera and two-person gestures.
//! --crowd-unique profiles the initial upload and reuse of 500 distinct looks.
use glow::HasContext;
use plaza::{app, scene::Scene};
use serde_json::{json, Value};
use std::ffi::{c_char, c_void, CString};
use std::path::{Path, PathBuf};
use std::time::Instant;
use std::{env, fs, ptr};

#[link(name = "libEGL.so.1", kind = "dylib", modifiers = "+verbatim")]
extern "C" {
    fn eglGetDisplay(d: usize) -> usize;
    fn eglInitialize(d: usize, a: *mut i32, b: *mut i32) -> i32;
    fn eglChooseConfig(d: usize, atts: *const i32, cfg: &mut usize, max: i32, n: &mut i32) -> i32;
    fn eglCreatePbufferSurface(d: usize, cfg: usize, atts: *const i32) -> usize;
    fn eglCreateContext(d: usize, cfg: usize, shared: usize, atts: *const i32) -> usize;
    fn eglMakeCurrent(d: usize, s: usize, r: usize, c: usize) -> i32;
    fn eglGetProcAddress(name: *const c_char) -> *const c_void;
    fn eglDestroySurface(display: usize, surface: usize) -> i32;
    fn eglDestroyContext(display: usize, context: usize) -> i32;
    fn eglTerminate(display: usize) -> i32;
}
struct Pbuffer {
    display: usize,
    surface: usize,
    context: usize,
}
impl Pbuffer {
    unsafe fn open(w: i32, h: i32) -> Self {
        const END: i32 = 0x3038;
        let display = eglGetDisplay(0);
        assert_ne!(
            eglInitialize(display, ptr::null_mut(), ptr::null_mut()),
            0,
            "EGL unavailable"
        );
        // ES 3, pbuffer, 24-bit depth, 8 bits per primary.
        let attrs = [
            0x3040, 64, 0x3033, 1, 0x3025, 24, 0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, END,
        ];
        let (mut n, mut config) = (0, 0);
        assert_ne!(
            eglChooseConfig(display, attrs.as_ptr(), &mut config, 1, &mut n),
            0
        );
        assert_eq!(n, 1, "No suitable GLES 3 pbuffer configuration");
        let surface =
            eglCreatePbufferSurface(display, config, [0x3057, w, 0x3056, h, END].as_ptr());
        let context = eglCreateContext(display, config, 0, [0x3098, 3, END].as_ptr());
        assert_ne!(surface, 0);
        assert_ne!(context, 0);
        assert_ne!(eglMakeCurrent(display, surface, surface, context), 0);
        Self {
            display,
            surface,
            context,
        }
    }
    unsafe fn gl(&self) -> glow::Context {
        glow::Context::from_loader_function(|name| {
            eglGetProcAddress(CString::new(name).unwrap().as_ptr())
        })
    }
}
impl Drop for Pbuffer {
    fn drop(&mut self) {
        unsafe {
            eglMakeCurrent(self.display, 0, 0, 0);
            eglDestroySurface(self.display, self.surface);
            eglDestroyContext(self.display, self.context);
            eglTerminate(self.display);
        }
    }
}

fn presets() -> Vec<(String, Value)> {
    let mut list = Vec::new();
    for (name, avatar) in [
        ("fresh0", app::fresh(0)),
        ("fresh2", app::fresh(2)),
        ("fresh7", app::fresh(7)),
        ("initial", app::initial("")["avatar"].clone()),
    ] {
        for view in ["head", "body"] {
            list.push((
                format!("{name}-{view}"),
                json!({"avatar":avatar,"view":view,"quality":2}),
            ));
        }
    }
    list
}
fn matrix() -> Vec<(String, Value)> {
    let subject = app::initial("")["avatar"].clone();
    let mut list = Vec::new();
    for style in [
        "satin", "rtx", "cel", "flat", "wiiu", "wii", "3ds", "switch", "n64", "nes", "snes", "gb",
        "vb",
    ] {
        list.push((
            format!("style-{style}"),
            json!({"avatar":subject,"view":"head","quality":2,"style":style,"yaw":-17}),
        ));
    }
    for light in ["studio", "day", "sunset", "night"] {
        list.push((
            format!("light-{light}"),
            json!({"avatar":subject,"quality":2,"light":light,"yaw":14}),
        ));
    }
    for quality in [0, 1, 2] {
        list.push((
            format!("tier-{quality}"),
            json!({"avatar":subject,"quality":quality,"view":"head","yaw":25}),
        ));
    }
    list.push((
        "direct".into(),
        json!({"avatar":subject,"quality":2,"post":false,"shadow":false}),
    ));
    list.push((
        "backdrop".into(),
        json!({"avatar":subject,"background":"art/set0.webp","quality":2}),
    ));
    let mut cast = subject.clone();
    cast["guests"] = json!([app::data::starter(0), app::data::starter(2)]);
    list.push(("guests".into(), json!({"avatar":cast,"quality":2})));
    for set in ["room", "square"] {
        cast["diorama"] = json!(set);
        list.push((
            set.into(),
            json!({"avatar":cast,"quality":2,"pitch":10,"zoom":1.10}),
        ));
    }
    for (n, time) in [0.0, 1.0, 2.0].into_iter().enumerate() {
        list.push((format!("pose-{n}"),json!({"avatar":subject,"track":plaza::create::pose::preset(1),"quality":2,"time":time})));
    }
    // The full rebuild must match the first frame after reusing and
    // discarding camera targets, material maps and another cast's geometry.
    list.push(("reloaded".into(), list[0].1.clone()));
    list.push((
        "alpha".into(),
        json!({"avatar":app::fresh(1),"view":"head","quality":2,"transparent":true}),
    ));
    list
}
fn crowd(rtx: bool) -> Vec<(String, Value)> {
    // The smoke test reuses eight outfits to check deduplication. Use --scene
    // with an arbitrary roster to profile a full library with unique assets.
    let mut list = Vec::new();
    for (name, count, light, tier, weather, setup) in [
        ("village", 5, "day", 2, 4, json!({})),
        ("rain", 5, "night", 2, 2, json!({"fountain":true})),
        (
            "duo",
            5,
            "night",
            2,
            2,
            json!({"focus":0,"duo":2,"gesture":3}),
        ),
        ("fountain", 5, "sunset", 2, 1, json!({"fountain":true})),
        (
            "chat",
            5,
            "night",
            2,
            3,
            json!({"focus":0,"duo":2,"gesture":3}),
        ),
        ("500", 500, "day", 1, 1, json!({})),
        ("zoom", 500, "day", 2, 1, json!({"zoom":6.2})),
        ("focus", 500, "sunset", 2, 1, json!({"focus":27})),
        ("low", 500, "night", 0, 2, json!({})),
    ] {
        let special = matches!(name, "rain" | "duo");
        if rtx && !special && !matches!(name, "fountain" | "village" | "500") || !rtx && special {
            continue;
        }
        let people = (0..count).map(app::data::starter).collect::<Vec<_>>();
        let mut c = json!({"people":people,"cache":9000+count,"live":true,"motion":false,"weather":weather});
        c.as_object_mut()
            .unwrap()
            .extend(setup.as_object().unwrap().clone());
        if rtx {
            list.push((
                format!("rtx-{name}"),
                json!({"quality":2,"style":"rtx","light":light,"crowd":c}),
            ));
        } else {
            list.push((
                format!("crowd-{name}"),
                json!({"quality":tier,"light":light,"crowd":c}),
            ));
        }
    }
    if rtx {
        return list;
    }
    // Return to the regular portrait with every GL cache in a valid state.
    list.push((
        "after-crowd".into(),
        json!({"avatar":app::fresh(0),"view":"head","quality":2}),
    ));
    list
}
fn validate_sources(assets: &Path) -> Result<(), String> {
    let read = |name: &str| fs::read(assets.join(name)).ok();
    for name in ["skin", "cotton", "denim", "wool", "leather"] {
        let file = format!("art/materials/{name}.png");
        let texture = read(&file).ok_or_else(|| format!("Missing {file}"))?;
        if !image::load_from_memory(&texture).is_ok_and(|im| im.color().has_alpha()) {
            return Err(format!("Missing roughness channel in {file}"));
        }
    }
    for i in [0, 2, 7] {
        let parts = plaza::model::build(&app::fresh(i), &read);
        for id in ["skin", "hair", "mask", "shirt"] {
            if !parts.iter().any(|p| p.name == id && !p.indices.is_empty()) {
                return Err(format!(
                    "Missing {id} geometry for fresh({i}) in {}",
                    assets.display()
                ));
            }
        }
    }
    Ok(())
}
fn main() -> Result<(), String> {
    if env::var_os("EGL_PLATFORM").is_none() {
        env::set_var("EGL_PLATFORM", "surfaceless");
    }
    let mut assets = Path::new(env!("CARGO_MANIFEST_DIR")).join("../android/build/stage");
    let mut out = env::temp_dir().join("plaza-captures");
    let mut files = Vec::<PathBuf>::new();
    let mut dimensions = (640, 640);
    let mut args = env::args().skip(1);
    let mut verify = false;
    let mut expanded = false;
    let mut plaza = false;
    let mut rtx = false;
    let mut stress = false;
    while let Some(k) = args.next() {
        if k == "--rtx" {
            rtx = true;
            continue;
        }
        if k == "--crowd-unique" {
            stress = true;
            continue;
        }
        if k == "--crowd" {
            plaza = true;
            continue;
        }
        if k == "--matrix" {
            expanded = true;
            continue;
        }
        if k == "--verify" {
            verify = true;
            continue;
        }
        let v = args
            .next()
            .ok_or_else(|| format!("Missing value for {k}"))?;
        match k.as_str() {
            "--assets" => assets = v.into(),
            "--out" => out = v.into(),
            "--scene" => files.push(v.into()),
            "--size" => {
                let (w, h) = v.split_once('x').ok_or("Expected WIDTHxHEIGHT")?;
                dimensions = (
                    w.parse().map_err(|_| "Invalid width")?,
                    h.parse().map_err(|_| "Invalid height")?,
                )
            }
            _ => return Err(format!("Unknown argument {k}")),
        }
    }
    if !assets.join("portraits").is_dir() {
        return Err(format!("No portraits in {}", assets.display()));
    }
    let (w, h) = dimensions;
    if !(32..=4096).contains(&w) || !(32..=4096).contains(&h) {
        return Err("Size outside 32..4096".into());
    }
    fs::create_dir_all(&out).map_err(|e| e.to_string())?;
    if verify {
        validate_sources(&assets)?;
    }
    let mut list = if files.is_empty() && (!(plaza || stress) || expanded) {
        presets()
    } else {
        vec![]
    };
    if expanded {
        list.extend(matrix());
    }
    if plaza {
        list.extend(crowd(false));
        list.extend(crowd(true));
    }
    if stress {
        let people = (0..500)
            .map(|i| {
                let mut avatar = app::data::starter(i);
                avatar["color"] = json!((i / 8) % 12);
                avatar["hair_color"] = json!(i / 96 + 1);
                avatar["brow_color"] = avatar["hair_color"].clone();
                avatar["glasses3d"] = json!(if i % 7 == 2 { 11 } else { 0 });
                avatar["height"] = json!((i * 73 + 17) % 128);
                avatar
            })
            .collect::<Vec<_>>();
        let mut cfg = json!({"quality":1,"light":"day","crowd":{"people":people,"live":true,"cache":123456789,"motion":false}});
        for (name, zoom) in [("unique", 1.), ("closer", 6.), ("reuse", 1.)] {
            cfg["crowd"]["zoom"] = json!(zoom);
            list.push((format!("crowd-{name}"), cfg.clone()));
        }
    }
    for path in files {
        let bytes = fs::read(&path).map_err(|e| e.to_string())?;
        let cfg: Value = serde_json::from_slice(&bytes).map_err(|e| e.to_string())?;
        let stem = path
            .file_stem()
            .and_then(|s| s.to_str())
            .ok_or("Scene name must be UTF-8")?;
        if let Some(items) = cfg.as_array() {
            for (i, item) in items.iter().enumerate() {
                list.push((format!("{stem}-{i}"), item.clone()));
            }
        } else {
            list.push((stem.into(), cfg));
        }
    }
    if rtx && plaza {
        list = crowd(true);
    } else if rtx {
        let subject = app::initial("")["avatar"].clone();
        list = ["studio", "sunset", "day", "night"].into_iter().enumerate().map(|(i,l)| {
            let a = if i==0 { subject.clone() } else { app::fresh([0,2,7,0][i]) };
            (format!("rtx-{l}"), json!({"avatar":a,"view":"head","quality":2,"style":"rtx","yaw":([0,19,-21,14][i]),"light":l}))
        }).collect();
        list.push((
            "rtx-body".into(),
            json!({"avatar":subject,"view":"body","quality":2,"style":"rtx","yaw":-17}),
        ));
    }
    let load = |name: &str| fs::read(assets.join(name)).ok();
    unsafe {
        let target = Pbuffer::open(w, h);
        let gl = target.gl();
        println!(
            "{} · {}",
            gl.get_parameter_string(glow::RENDERER),
            gl.get_parameter_string(glow::VERSION)
        );
        let mut scene = Scene::new(target.gl())?;
        let mut reference = None;
        for (name, cfg) in list {
            let residents = cfg["crowd"].is_object();
            if !residents && !cfg["avatar"].is_object() {
                return Err(format!("{name}: missing avatar object"));
            }
            let time = cfg["time"].as_f64().unwrap_or_default() as f32;
            let start = Instant::now();
            scene.frame(&cfg, w, h, time, &load);
            if residents {
                let mut passes = 1;
                while scene.pending() {
                    scene.frame(&cfg, w, h, time, &load);
                    passes += 1;
                    assert!(passes <= 512, "{name}: stalled atlas");
                }
                gl.finish();
                let warm = start.elapsed();
                let (people, kept, slots) = scene.crowd_stats().ok_or("Missing plaza")?;
                if verify {
                    assert!(
                        people != 0 && people <= 500 && kept <= 12 && slots <= 500,
                        "{name}: bad resident count"
                    );
                    match name.as_str() {
                        "crowd-500" | "crowd-low" | "rtx-500" => {
                            assert_eq!(people, 500);
                            assert_eq!(slots, 8);
                        }
                        "crowd-unique" | "crowd-reuse" => {
                            assert_eq!(people, 500);
                            assert_eq!(slots, 500);
                            if name == "crowd-reuse" {
                                assert_eq!(passes, 1);
                            }
                        }
                        "crowd-chat" | "rtx-duo" => assert_eq!(people, 2),
                        "crowd-focus" => assert!(kept > 0 && people < 500),
                        _ => {}
                    }
                }
                let mut steady = Vec::new();
                for i in 1..=7 {
                    let before = Instant::now();
                    scene.frame(&cfg, w, h, time + i as f32 / 30., &load);
                    gl.finish();
                    steady.push(before.elapsed());
                }
                steady.sort();
                println!("{name}: {people} visible, {kept} models, {slots} portraits, warm in {passes} passes ({warm:?}), median frame {:?} on this EGL host",steady[3]);
            } else if verify {
                assert!(
                    scene.crowd_stats().is_none(),
                    "Retained crowd resources outside plaza"
                );
            }
            assert_eq!(gl.get_error(), glow::NO_ERROR, "{name}: render");
            let mut frame = image::RgbaImage::new(w as u32, h as u32);
            gl.read_pixels(
                0,
                0,
                w,
                h,
                glow::RGBA,
                glow::UNSIGNED_BYTE,
                glow::PixelPackData::Slice(Some(frame.as_mut())),
            );
            assert_eq!(gl.get_error(), glow::NO_ERROR, "{name}: readback");
            image::imageops::flip_vertical_in_place(&mut frame);
            if verify {
                let first = *frame.get_pixel(0, 0);
                if name == "alpha" {
                    assert_eq!(first[3], 0);
                    assert!(frame.pixels().any(|pixel| pixel[3] == 255));
                }
                assert!(frame.pixels().any(|p| p != &first), "{name}: uniform frame");
                if expanded && name == "style-satin" {
                    reference = Some(frame.clone());
                }
                if expanded && name == "style-rtx" {
                    let before = reference.as_ref().unwrap();
                    let changed = frame
                        .pixels()
                        .zip(before.pixels())
                        .filter(|(p, q)| p[0].abs_diff(q[0]) > 8)
                        .count();
                    assert!(changed > frame.len() / 80, "RTX too close to Satin");
                }
                if expanded && name == "reloaded" && reference.as_ref() != Some(&frame) {
                    return Err("Cache reload changed the render".into());
                }
            }
            let dest = out.join(format!("{name}.png"));
            frame.save(&dest).map_err(|e| e.to_string())?;
            println!("{}", dest.display());
        }
        scene.release();
        assert_eq!(gl.get_error(), glow::NO_ERROR, "release");
    }
    Ok(())
}
