//! Typed boundary with Android. Sessions and GLES contexts are thread-local.
//! No managed reference, slice or AssetManager pointer survives a JNI call.
use crate::{scene::Scene, session::Session};
use jni::{
    objects::{JObject, JString},
    sys::{jfloat, jint, jlong, jstring},
    JNIEnv,
};
use serde_json::{json, Value};
use std::{
    cell::RefCell,
    ffi::{c_char, c_void, CString},
    path::Path,
    ptr,
};

#[link(name = "android")]
extern "C" {
    fn AAssetManager_fromJava(env: *mut jni::sys::JNIEnv, assets: jni::sys::jobject)
        -> *mut c_void;
    fn AAssetManager_open(manager: *mut c_void, name: *const c_char, mode: i32) -> *mut c_void;
    fn AAsset_getLength64(asset: *mut c_void) -> i64;
    fn AAsset_read(asset: *mut c_void, buf: *mut c_void, count: usize) -> i32;
    fn AAsset_close(asset: *mut c_void);
}
#[link(name = "EGL")]
extern "C" {
    fn eglGetProcAddress(name: *const c_char) -> *const c_void;
}
#[link(name = "dl")]
extern "C" {
    fn dlopen(path: *const c_char, mode: i32) -> *mut c_void;
    fn dlsym(lib: *mut c_void, name: *const c_char) -> *const c_void;
    fn dlclose(lib: *mut c_void) -> i32;
}

static FILES: std::sync::OnceLock<std::path::PathBuf> = std::sync::OnceLock::new();
unsafe fn read(manager: *mut c_void, path: &str) -> Option<Vec<u8>> {
    if let Some(key) = path.strip_prefix("pieces/") {
        let hash = key.strip_suffix(".glb")?;
        if hash.len() != 64 || !hash.bytes().all(|b| b.is_ascii_hexdigit()) {
            return None;
        }
        let private = FILES.get()?.join("pieces").join(key);
        if private.metadata().ok()?.len() > 5_000_000 {
            return None;
        }
        return std::fs::read(private).ok();
    }
    let path = CString::new(path).ok()?;
    let asset = AAssetManager_open(manager, path.as_ptr(), 2);
    if asset.is_null() {
        return None;
    }
    let len = AAsset_getLength64(asset);
    let mut buffer = vec![0u8; len.clamp(0, 32 << 20) as usize];
    let mut pos = 0;
    while pos < buffer.len() {
        let n = AAsset_read(asset, buffer[pos..].as_mut_ptr().cast(), buffer.len() - pos);
        if n <= 0 {
            break;
        }
        pos += n as usize;
    }
    AAsset_close(asset);
    (pos as i64 == len).then_some(buffer)
}
thread_local! {
    static STATE:RefCell<Option<Session>>=const{RefCell::new(None)};
    static GL:RefCell<Option<Scene>>=const{RefCell::new(None)};
}
fn string(env: &mut JNIEnv, v: &JString) -> String {
    env.get_string(v).map(Into::into).unwrap_or_default()
}
fn out(env: &JNIEnv, text: &str) -> jstring {
    env.new_string(text)
        .map(JString::into_raw)
        .unwrap_or(ptr::null_mut())
}
#[no_mangle]
extern "system" fn Java_fr_corbetq_plaza_Bridge_step(
    mut env: JNIEnv,
    _: JObject,
    path: JString,
    event: JString,
    arg: JString,
    free: jlong,
    memory: jlong,
    frames: jlong,
) -> jstring {
    let (a, b) = (string(&mut env, &event), string(&mut env, &arg));
    let page=std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| STATE.with(|slot|{
        let mut state=slot.borrow_mut();
        if state.is_none(){
            let name=string(&mut env,&path);
            let _=FILES.set(name.clone().into());
            match Session::open(Path::new(&name)){
                Ok(session)=>*state=Some(session),
                Err(message)=>return json!({"title":"Bibliothèque protégée","items":[{"type":"text","label":message},{"type":"button","label":"Quitter","action":"native.exit"}]})
            }
        }
        state.as_mut().unwrap().step(&a,&b,free.max(0) as u64,memory.max(0) as u64,frames as u64)
    }))).unwrap_or_else(|_|json!({"title":"Mii Plaza","toast":"Écran indisponible","items":[{"type":"button","label":"Accueil","action":"go","arg":"home"}]}));
    out(&env, &page.to_string())
}
#[no_mangle]
extern "system" fn Java_fr_corbetq_plaza_Bridge_start(env: JNIEnv, _: JObject) -> jstring {
    let result = std::panic::catch_unwind(|| unsafe {
        // Resolve core symbols as well as extension entry points. Android's
        // GLES dispatch remains resident while this context exists.
        let lib = dlopen(c"libGLESv3.so".as_ptr(), 2);
        if lib.is_null() {
            return Err("OpenGL ES 3 indisponible".to_string());
        }
        let gl = glow::Context::from_loader_function(|name| {
            let name = CString::new(name).unwrap();
            let symbol = dlsym(lib, name.as_ptr());
            if symbol.is_null() {
                eglGetProcAddress(name.as_ptr())
            } else {
                symbol
            }
        });
        dlclose(lib);
        let scene = Scene::new(gl)?;
        GL.with(|s| *s.borrow_mut() = Some(scene));
        Ok::<(), String>(())
    })
    .unwrap_or(Err("Échec du contexte graphique".into()));
    out(&env, &result.err().unwrap_or_default())
}
#[no_mangle]
extern "system" fn Java_fr_corbetq_plaza_Bridge_frame(
    mut env: JNIEnv,
    _: JObject,
    assets: JObject,
    scene: JString,
    w: jint,
    h: jint,
    time: jfloat,
) -> jint {
    let manager = unsafe { AAssetManager_fromJava(env.get_native_interface(), assets.as_raw()) };
    if manager.is_null() {
        return 0;
    }
    let Ok(cfg) = serde_json::from_str::<Value>(&string(&mut env, &scene)) else {
        return 0;
    };
    std::panic::catch_unwind(|| {
        GL.with(|slot| {
            let mut scene = slot.borrow_mut();
            let Some(g) = scene.as_mut() else {
                return 0;
            };
            unsafe {
                g.frame(&cfg, w, h, time, &|s| read(manager, s));
            }
            1
        })
    })
    .unwrap_or(0)
}
#[no_mangle]
extern "system" fn Java_fr_corbetq_plaza_Bridge_stop(_: JNIEnv, _: JObject) {
    GL.with(|s| {
        if let Some(mut gl) = s.take() {
            unsafe {
                gl.release();
            }
        }
    });
}
#[no_mangle]
extern "system" fn Java_fr_corbetq_plaza_Bridge_glb(
    mut env: JNIEnv,
    _: JObject,
    assets: JObject,
    spec: JString,
) -> jni::sys::jbyteArray {
    let manager = unsafe { AAssetManager_fromJava(env.get_native_interface(), assets.as_raw()) };
    if manager.is_null() {
        return ptr::null_mut();
    }
    let Ok(data) = serde_json::from_str::<Value>(&string(&mut env, &spec)) else {
        return ptr::null_mut();
    };
    let result = std::panic::catch_unwind(|| {
        let parts = crate::model::build(&data, &|s| unsafe { read(manager, s) });
        crate::model::glb(&parts)
    });
    let Ok(bytes) = result else {
        return ptr::null_mut();
    };
    env.byte_array_from_slice(&bytes)
        .map(|a| a.into_raw())
        .unwrap_or(ptr::null_mut())
}

#[no_mangle]
extern "system" fn Java_fr_corbetq_plaza_Bridge_validatePiece(
    env: JNIEnv,
    _: JObject,
    bytes: jni::objects::JByteArray,
) -> jni::sys::jboolean {
    let Ok(data) = env.convert_byte_array(bytes) else {
        return 0;
    };
    std::panic::catch_unwind(|| crate::model::valid_glb(&data)).unwrap_or(false) as u8
}
