//! GL ownership stays with the thread and context that created this instance.
use crate::{create, model, render::Renderer, Texture};
use serde_json::Value;

pub struct Scene {
    renderer: Renderer,
    crowd: Option<crate::crowd::Crowd>,
    current: Value,
    refined: bool,
    cache: model::Cache,
    backdrop: Value,
}
impl Scene {
    pub fn crowd_stats(&self) -> Option<(usize, usize, usize)> {
        self.renderer.crowd_stats()
    }
    /// # Safety
    /// Requires a current GLES 3.0 context, held until shutdown.
    pub unsafe fn new(gl: glow::Context) -> Result<Self, String> {
        Ok(Self {
            renderer: Renderer::new(gl)?,
            crowd: None,
            current: Value::Null,
            refined: false,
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
        if cfg["crowd"].is_object() {
            let world = self
                .crowd
                .get_or_insert_with(Default::default)
                .frame(cfg, w, h, elapsed);
            self.renderer.draw_crowd(cfg, world, w, h, elapsed, read);
            return;
        }
        self.crowd = None;
        let mut avatar = cfg["avatar"].clone();
        if cfg["track"].is_object() {
            create::pose(&mut avatar, &cfg["track"], elapsed);
        }
        // Keep the expensive mesh in the single-avatar cache. The crowd, small
        // tiles, live pose tracks and battery saver retain the base topology.
        let refine = cfg["style"] == "rtx"
            && cfg["quality"].as_f64().unwrap_or(2.) >= 2.
            && !cfg["track"].is_object()
            && w.min(h) >= 180;
        let parts = if self.current != avatar || self.current.is_null() || self.refined != refine {
            let cached = |path: &str| self.cache.file(path, read);
            let mut parts = model::build_cached(&avatar, &cached, Some(&self.cache));
            if avatar["guests"].is_array() {
                create::group(&mut parts, &avatar, &cached, &self.cache);
            }
            if refine {
                model::refine_rtx(&mut parts);
            }
            self.refined = refine;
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
        if cfg["quality"].as_f64().unwrap_or(2.0) >= 2.0
            && matches!(cfg["style"].as_str().unwrap_or("satin"), "satin" | "rtx")
        {
            self.renderer.materials(read);
        }
        self.renderer
            .draw(parts.as_deref(), camera.as_ref().unwrap_or(cfg), w, h);
    }
    pub fn hit(&self, x: f32, y: f32) -> Option<usize> {
        self.crowd.as_ref()?.hit(x, y)
    }
    pub fn pending(&self) -> bool {
        self.crowd.is_some() && self.renderer.crowd_pending()
    }
    /// # Safety
    /// Call once while the original GL context is current.
    pub unsafe fn release(&mut self) {
        self.renderer.release();
    }
}
