//! GL ownership stays with the thread and context that created this instance.
use crate::{create, model, render::Renderer, Texture};
use serde_json::Value;

pub struct Scene {
    renderer: Renderer,
    current: Value,
    cache: model::Cache,
    backdrop: Value,
}
impl Scene {
    /// # Safety
    /// Requires a current GLES 3.0 context, held until shutdown.
    pub unsafe fn new(gl: glow::Context) -> Result<Self, String> {
        Ok(Self {
            renderer: Renderer::new(gl)?,
            current: Value::Null,
            cache: Default::default(),
            backdrop: Value::Null,
        })
    }
    /// # Safety
    /// The caller owns the current framebuffer and matching GLES context.
    pub unsafe fn frame(
        &mut self,
        cfg: &Value,
        w: i32,
        h: i32,
        elapsed: f32,
        read: &dyn Fn(&str) -> Option<Vec<u8>>,
    ) {
        if w < 1 || h < 1 {
            return;
        }
        let mut avatar = cfg["avatar"].clone();
        if cfg["track"].is_object() {
            create::pose(&mut avatar, &cfg["track"], elapsed);
        }
        let parts = if self.current != avatar || self.current.is_null() {
            let cached = |path: &str| self.cache.file(path, read);
            let mut parts = model::build_cached(&avatar, &cached, Some(&self.cache));
            if avatar["guests"].is_array() {
                create::group(&mut parts, &avatar, &cached, &self.cache);
            }
            self.current = avatar;
            Some(parts)
        } else {
            None
        };
        let key = serde_json::json!([cfg["background"], cfg["crop"]]);
        if key != self.backdrop {
            let tex = key[0]
                .as_str()
                .filter(|s| s.starts_with("art/") && !s.contains(".."))
                .and_then(read)
                .and_then(|b| image::load_from_memory(&b).ok())
                .map(|mut img| {
                    if let Some(rect) = key[1].as_array().filter(|a| a.len() == 4) {
                        let [x, y, w, h] =
                            std::array::from_fn(|i| rect[i].as_u64().unwrap_or(0) as u32);
                        if x < img.width() && y < img.height() && w > 0 && h > 0 {
                            img =
                                img.crop_imm(x, y, w.min(img.width() - x), h.min(img.height() - y));
                        }
                    }
                    Texture {
                        width: img.width(),
                        height: img.height(),
                        rgba: img.into_rgba8().into_raw(),
                    }
                });
            self.renderer.background(tex.as_ref());
            self.backdrop = key;
        }
        let camera = create::camera(cfg, elapsed);
        if cfg["quality"].as_f64().unwrap_or(2.0) >= 2.0 {
            self.renderer.materials(read);
        }
        self.renderer
            .draw(parts.as_deref(), camera.as_ref().unwrap_or(cfg), w, h);
    }
    /// # Safety
    /// Call once while the original GL context is current.
    pub unsafe fn release(&mut self) {
        self.renderer.release();
    }
}
