//! Capture the Android scene graph on a Linux EGL pbuffer, without a display.
//! From native/: cargo run --example capture -- --out /tmp/portraits
//! Use --assets /tmp/unpacked-apk/assets to exercise exactly the shipped files,
//! or --scene file.json for a single scene descriptor from the Android bridge.
//! --matrix exercises styles, lighting, guests, animation, quality and caches.
use glow::HasContext;
use plaza::{app, scene::Scene};
use serde_json::{json, Value};
use std::ffi::{c_char, c_void, CString};
use std::path::{Path, PathBuf};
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
        "satin", "cel", "flat", "wiiu", "wii", "3ds", "switch", "n64", "nes", "snes", "gb", "vb",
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
    while let Some(k) = args.next() {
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
    let mut list = if files.is_empty() { presets() } else { vec![] };
    if expanded {
        list.extend(matrix());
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
            if !cfg["avatar"].is_object() {
                return Err(format!("{name}: missing avatar object"));
            }
            let time = cfg["time"].as_f64().unwrap_or_default() as f32;
            scene.frame(&cfg, w, h, time, &load);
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
