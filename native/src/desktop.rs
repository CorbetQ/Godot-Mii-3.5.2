//! Windows/ARM64 ABI. WPF owns the EGL context and calls us on its STA thread.
//! Each returned string belongs to Rust until the caller calls plaza_free.
use crate::{model, scene::Scene, session::Session};
use base64::{engine::general_purpose::STANDARD, Engine};
use serde_json::Value;
use std::cell::RefCell;
use std::ffi::{c_char, c_void, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::{Component, Path, PathBuf};

struct Files {
    data: PathBuf,
    assets: PathBuf,
}
impl Files {
    fn read(&self, name: &str) -> Option<Vec<u8>> {
        if name.contains(['\\', ':'])
            || !Path::new(name)
                .components()
                .all(|c| matches!(c, Component::Normal(_)))
        {
            return None;
        }
        let path = if let Some(key) = name.strip_prefix("pieces/") {
            let hash = key.strip_suffix(".glb")?;
            if hash.len() != 64 || !hash.bytes().all(|b| b.is_ascii_hexdigit()) {
                return None;
            }
            let private = self.data.join(name);
            if private.metadata().ok()?.len() > 5_000_000 {
                return None;
            }
            private
        } else {
            self.assets.join(name)
        };
        std::fs::read(path).ok()
    }
}
type Load = unsafe extern "C" fn(*const c_char) -> *const c_void;
struct Desktop {
    files: Files,
    session: Session,
    load: Load,
    scenes: [Option<Scene>; 2],
}
thread_local! {
    static APP: RefCell<Option<Desktop>> = const { RefCell::new(None) };
}

unsafe fn utf8<'a>(s: *const c_char) -> &'a str {
    CStr::from_ptr(s).to_str().unwrap_or("")
}
fn output(s: String) -> *mut c_char {
    CString::new(s.replace('\0', "")).unwrap().into_raw()
}
fn run(f: impl FnOnce(&mut Desktop) -> Result<String, String>) -> *mut c_char {
    let result = catch_unwind(AssertUnwindSafe(|| {
        APP.with(|app| {
            let mut slot = app.borrow_mut();
            f(slot.as_mut().ok_or("Session fermée")?)
        })
    }));
    match result {
        Ok(Ok(s)) => output(s),
        Ok(Err(e)) => output(format!("!{e}")),
        Err(_) => output("!Erreur du moteur Rust".into()),
    }
}

#[no_mangle]
unsafe extern "C" fn plaza_free(s: *mut c_char) {
    if !s.is_null() {
        drop(CString::from_raw(s));
    }
}
#[no_mangle]
unsafe extern "C" fn plaza_open(
    root: *const c_char,
    assets: *const c_char,
    load: Load,
) -> *mut c_char {
    let result = catch_unwind(|| {
        APP.with(|app| {
            let files = Files {
                data: utf8(root).into(),
                assets: utf8(assets).into(),
            };
            let session = Session::open(&files.data)?;
            app.replace(Some(Desktop {
                session,
                files,
                load,
                scenes: [None, None],
            }));
            Ok::<_, String>(())
        })
    });
    match result {
        Ok(Ok(())) => output(String::new()),
        Ok(Err(e)) => output(format!("!{e}")),
        Err(_) => output("!Impossible de charger la bibliothèque".into()),
    }
}
#[no_mangle]
unsafe extern "C" fn plaza_step(
    action: *const c_char,
    arg: *const c_char,
    free: u64,
    ram: u64,
    frames: u64,
) -> *mut c_char {
    run(|app| {
        Ok(app
            .session
            .step(utf8(action), utf8(arg), free, ram, frames)
            .to_string())
    })
}
#[no_mangle]
unsafe extern "C" fn plaza_frame(
    config: *const c_char,
    w: i32,
    h: i32,
    t: f32,
    thumb: i32,
) -> *mut c_char {
    run(|app| {
        let cfg: Value = serde_json::from_str(utf8(config)).map_err(|e| e.to_string())?;
        let slot = &mut app.scenes[usize::from(thumb != 0)];
        if slot.is_none() {
            let gl = glow::Context::from_loader_function(|symbol| {
                (app.load)(CString::new(symbol).unwrap().as_ptr())
            });
            *slot = Some(Scene::new(gl)?);
        }
        let scene = slot.as_mut().unwrap();
        scene.frame(&cfg, w, h, t, &|s| app.files.read(s));
        Ok(if scene.pending() { "pending" } else { "" }.into())
    })
}
#[no_mangle]
extern "C" fn plaza_hit(x: f32, y: f32) -> i32 {
    catch_unwind(|| APP.with(|app| app.borrow().as_ref()?.scenes[0].as_ref()?.hit(x, y)))
        .ok()
        .flatten()
        .map_or(-1, |i| i as i32)
}
#[no_mangle]
unsafe extern "C" fn plaza_glb(avatar: *const c_char) -> *mut c_char {
    run(|app| {
        let data = serde_json::from_str(utf8(avatar)).map_err(|e| e.to_string())?;
        let parts = model::build(&data, &|s| app.files.read(s));
        Ok(STANDARD.encode(model::glb(&parts)))
    })
}
#[no_mangle]
unsafe extern "C" fn plaza_validate(data: *const u8, len: usize) -> i32 {
    if data.is_null() || len > 5_000_000 {
        return 0;
    }
    catch_unwind(|| model::valid_glb(std::slice::from_raw_parts(data, len))).unwrap_or(false) as i32
}
#[no_mangle]
unsafe extern "C" fn plaza_close() {
    let _ = catch_unwind(|| {
        APP.with(|app| {
            if let Some(mut desktop) = app.take() {
                for scene in desktop.scenes.iter_mut().flatten() {
                    scene.release();
                }
            }
        })
    });
}
