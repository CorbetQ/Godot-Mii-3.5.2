//! On-demand GLES 3 renderer shared by the EGL capture tool and Android.
//! No animation clock or polling. A camera/light update reuses the loaded VAOs.
#[path = "render/gpu.rs"]
mod gpu;
#[path = "render/square.rs"]
mod square;
use crate::Part;
use glam::{Mat4, Vec3};
use glow::{self as gl, HasContext};
use gpu::{unit, Geometry, Images, Pipeline, Target};
use serde_json::Value;

const TILES: [&str; 5] = ["skin", "cotton", "denim", "wool", "leather"];

#[derive(Clone, Copy)]
struct Bounds {
    lo: Vec3,
    hi: Vec3,
}
impl Bounds {
    fn empty() -> Self {
        Self {
            lo: Vec3::splat(f32::INFINITY),
            hi: Vec3::splat(f32::NEG_INFINITY),
        }
    }
    fn extend(&mut self, v: Vec3) {
        self.lo = self.lo.min(v);
        self.hi = self.hi.max(v);
    }
    fn centre(self) -> Vec3 {
        (self.lo + self.hi) * 0.5
    }
    fn extent(self) -> Vec3 {
        (self.hi - self.lo).max(Vec3::splat(0.001))
    }
    fn valid(self) -> bool {
        self.hi.y > self.lo.y
    }
}

struct Surface {
    mesh: Geometry,
    maps: [Option<gl::Texture>; 3],
    kind: i32,
    order: u8,
    tint: [f32; 4],
    rough: f32,
    metal: f32,
    tile: Option<usize>,
}
// Material IDs for the stitched surfaces. The first entry in TILES is
// reserved for skin; the wardrobe stores cotton, denim, wool, leather as 0..3.
fn detail(name: &str, person: &Value) -> Option<usize> {
    match name {
        "skin" | "ear" | "nose" | "hands" => Some(0),
        "shirt" | "cloth" => Some(1 + num(&person["outfit"], "weave", 0., 0., 3.) as usize),
        "pants" => Some(2),
        "shoes" => Some(4),
        "hat" => Some(1),
        _ => None,
    }
}
fn material(name: &str) -> (i32, u8) {
    match name.rsplit([':', '/']).next().unwrap_or(name) {
        "skin" | "nose" | "ear" | "head" | "hands" => (1, 0),
        "hair" => (2, 0),
        "beard" => (3, 0),
        "shirt" | "pants" | "hat" | "cloth" => (4, 0),
        "shoes" => (5, 0),
        "frame" => (6, 0),
        "mask" => (7, 1),
        "noseline" => (7, 2),
        "glasses" => (7, 3),
        "lens" => (8, 4),
        _ => (0, 0),
    }
}

pub(crate) fn style(s: &str) -> i32 {
    match s {
        "rtx" => 12,
        "cel" => 1,
        "flat" => 2,
        "wiiu" | "wii_u" => 3,
        "wii" => 4,
        "3ds" => 5,
        "switch" => 6,
        "n64" => 7,
        "nes" => 8,
        "snes" => 9,
        "gb" | "gameboy" => 10,
        "vb" | "virtualboy" => 11,
        _ => 0,
    }
}
// Active area of a representative mode, in square logical pixels. For a
// phone, inscribe the camera in that area instead of stretching its output.
// PAL selects the taller picture only, never the Android refresh rate.
pub(crate) fn raster(cfg: &Value, look: i32) -> Option<[i32; 2]> {
    let pal = cfg["region"] == 1;
    let tv = cfg["display_mode"] == 1;
    // In a game a sprite occupies part of the frame. A full-screen Mii
    // should not get the entire console framebuffer to itself. These are
    // art-direction budgets. Level 2 keeps the original display limits.
    let grid = |mini: [i32; 2], sprite: [i32; 2], display: [i32; 2]| {
        let single = match cfg["retro_scale"].as_i64() {
            Some(0) => mini,
            Some(2) => return display,
            _ => sprite,
        };
        // Multiple residents need room for several sprites. A constant
        // multiplier keeps walking and zooming from changing the pixel pitch.
        if cfg["crowd"].is_object() {
            let factor = if look == 7 { 5 } else { 6 };
            std::array::from_fn(|i| (single[i] * factor / 4).min(display[i]))
        } else {
            single
        }
    };
    Some(match look {
        3 | 6 if tv => [1920, 1080],
        3 => [854, 480],
        4 => [640, if pal { 528 } else { 480 }],
        5 => [400, 240],
        6 => [1280, 720],
        7 => grid(
            [128, if pal { 112 } else { 96 }],
            [192, if pal { 172 } else { 144 }],
            [320, if pal { 288 } else { 240 }],
        ),
        8 => grid(
            [56, if pal { 52 } else { 48 }],
            [80, if pal { 76 } else { 72 }],
            [256, if pal { 240 } else { 224 }],
        ),
        9 => grid(
            [80, if pal { 76 } else { 72 }],
            [112, if pal { 104 } else { 96 }],
            [256, if pal { 239 } else { 224 }],
        ),
        10 => grid([48, 40], [64, 56], [160, 144]),
        11 => grid([88, 56], [128, 80], [384, 224]),
        _ => return None,
    })
}

// Whole square texels even on odd-sized phones. The last two partial
// blocks share the surplus on the outer edges, never through the eyes.
fn pixel_grid(cfg: &Value, [w, h]: [i32; 2], look: i32) -> Option<([i32; 2], i32)> {
    if look < 7 {
        return None;
    }
    let [x, y] = raster(cfg, look)?;
    let ceil = |v: i32, divisor: i32| 1 + (v.max(1) - 1) / divisor;
    let pitch = ceil(w, x).max(ceil(h, y));
    Some(([ceil(w, pitch), ceil(h, pitch)], pitch))
}
fn scene_size(
    cfg: &Value,
    viewport: [i32; 2],
    max: i32,
    quality: i32,
    look: i32,
    crowd: bool,
) -> [i32; 2] {
    if let Some((size, _)) = pixel_grid(cfg, viewport, look) {
        return size;
    }
    let [w, h] = viewport.map(|n| n.max(1) as f32);
    let post = quality > 0 && cfg["post"] != false;
    let scale = if let Some([x, y]) = raster(cfg, look) {
        (x as f32 / w).min(y as f32 / h).min(1.)
    } else if !post {
        return [0, 0]; // direct framebuffer, no post pass
    } else if quality == 2 && !crowd {
        1.5
    } else {
        1.
    };
    let budget = if look == 12 && quality == 2 {
        if crowd {
            2_500_000.
        } else {
            6_000_000.
        }
    } else if crowd {
        1_200_000.
    } else {
        3_400_000.
    };
    let cap = (budget / (w * h)).sqrt().min(max as f32 / w.max(h));
    [w, h].map(|n| ((n * scale.min(cap)).round() as i32).max(1))
}
fn num(cfg: &Value, name: &str, default: f32, min: f32, max: f32) -> f32 {
    cfg[name]
        .as_f64()
        .map(|n| n as f32)
        .filter(|n| n.is_finite())
        .unwrap_or(default)
        .clamp(min, max)
}

struct Camera {
    model: Mat4,
    clip: Mat4,
    lamp: Mat4,
    light: Vec3,
    ground: f32,
    scale: f32,
    key: i32,
}
impl Camera {
    fn new(cfg: &Value, body: Bounds, head: Bounds, aspect: f32) -> Self {
        let body = if body.valid() {
            body
        } else {
            Bounds {
                lo: Vec3::new(-0.7, 0., -0.7),
                hi: Vec3::new(0.7, 2.4, 0.7),
            }
        };
        let portrait = cfg["view"] == "head";
        let track = &cfg["track"];
        let animated = !portrait && track.is_object() && !cfg["avatar"]["guests"].is_array();
        let area = if portrait && head.valid() {
            head
        } else if animated {
            // Hold the frame through an authored jump. Refitting the camera to
            // the actor every frame otherwise cancels vertical motion entirely.
            let lift = track["frames"]
                .as_array()
                .into_iter()
                .flatten()
                .filter_map(|k| k["v"][31].as_f64())
                .fold(0., f64::max)
                .clamp(0., 60.) as f32
                * 0.01;
            Bounds {
                lo: Vec3::new(-0.91, 0., -0.8),
                hi: Vec3::new(0.91, 2.65 + lift, 0.8),
            }
        } else {
            body
        };
        let s = area.extent();
        let zoom = num(cfg, "zoom", 1., 0.22, 5.);
        let height = s.y.max(s.x / aspect) * (if portrait { 1.20 } else { 1.145 }) / zoom;
        let mut focus = area.centre();
        if portrait {
            focus.y -= s.y * 0.042;
        } else if !animated && head.valid() && !cfg["avatar"]["diorama"].is_string() {
            // A tighter portrait crops the legs before it crops the hair.
            focus.y = focus
                .y
                .max((area.hi.y - height * 0.445).min(head.centre().y));
        }
        // Preserve the pivot and framing when rotating the model.
        let yaw = num(cfg, "yaw", 0., -36000., 36000.).to_radians();
        let pitch = num(cfg, "pitch", 0., -85., 85.).to_radians();
        let model = Mat4::from_rotation_x(pitch)
            * Mat4::from_rotation_y(yaw)
            * Mat4::from_translation(-focus);
        let radius = body.extent().length().max(0.2);
        let clip = Mat4::from_scale(Vec3::new(2. / (height * aspect), 2. / height, -1. / radius));
        let (key, light) = lighting(cfg);
        let pivot = model.transform_point3(body.centre());
        let lamp = Mat4::from_scale(Vec3::new(1.86, 1.86, -1.86) / radius)
            * Mat4::look_to_rh(pivot, -light, Vec3::Y);
        let foot = Vec3::new(area.centre().x, area.lo.y, area.centre().z);
        let ground = if portrait {
            -2.0
        } else {
            (clip * model).transform_point3(foot).y * 0.5 + 0.5
        };
        Self {
            model,
            clip,
            lamp,
            light,
            ground,
            scale: body.extent().y / height,
            key,
        }
    }
}

fn lighting(cfg: &Value) -> (i32, Vec3) {
    let (key, d) = match cfg["light"].as_str() {
        Some("sunset") => (2, Vec3::new(-0.76, 0.42, 0.50)),
        Some("night") => (3, Vec3::new(0.64, 0.61, 0.56)),
        Some("day") => (1, Vec3::new(-0.48, 0.84, 0.58)),
        _ => (0, Vec3::new(-0.48, 0.61, 0.76)),
    };
    (key, d.normalize())
}

// Do not make a cold start or a thumbnail context compile every console's
// pixel logic. Keep the two extra programs lazy and scoped to the EGL context.
fn satin_source(source: &str) -> String {
    source.replacen(
        "#version 300 es",
        "#version 300 es\n#define SATIN_ONLY 1",
        1,
    )
}

pub struct Renderer {
    ctx: gl::Context,
    pipelines: Vec<Pipeline>,
    alternate: Option<[Pipeline; 2]>,
    surfaces: Vec<Surface>,
    plaza: Option<square::Square>,
    images: Images,
    body: Bounds,
    head: Bounds,
    feet: [Bounds; 5],
    max: i32,
    scene: Option<Target>,
    resolved: Option<Target>,
    shadow: Option<Target>,
    backdrop: Option<(gl::Texture, f32)>,
    tiles: Option<[Option<gl::Texture>; TILES.len()]>,
}
impl Renderer {
    /// # Safety
    /// The caller owns a current GLES 3.0 context on this thread.
    pub unsafe fn new(ctx: gl::Context) -> Result<Self, String> {
        let mut pipelines: Vec<Pipeline> = Vec::new();
        let screen = include_str!("render/screen.vert");
        let satin = satin_source(include_str!("render/avatar.frag"));
        let finish = satin_source(include_str!("render/finish.frag"));
        for (name, vert, frag) in [
            ("studio", screen, include_str!("render/studio.frag")),
            (
                "portrait",
                include_str!("render/avatar.vert"),
                satin.as_str(),
            ),
            ("finish", screen, finish.as_str()),
            (
                "shadow",
                include_str!("render/shadow.vert"),
                include_str!("render/shadow.frag"),
            ),
        ] {
            match Pipeline::new(&ctx, vert, frag) {
                Ok(p) => pipelines.push(p),
                Err(e) => {
                    for p in pipelines {
                        ctx.delete_program(p.id);
                    }
                    return Err(format!("{name}: {e}"));
                }
            }
        }
        let max = ctx.get_parameter_i32(gl::MAX_TEXTURE_SIZE);
        Ok(Self {
            ctx,
            pipelines,
            alternate: None,
            surfaces: Vec::new(),
            plaza: None,
            images: Images::default(),
            body: Bounds::empty(),
            head: Bounds::empty(),
            feet: [Bounds::empty(); 5],
            max,
            scene: None,
            resolved: None,
            shadow: None,
            backdrop: None,
            tiles: None,
        })
    }

    unsafe fn prepare_style(&mut self, look: i32) {
        if look == 0 || self.alternate.is_some() {
            return;
        }
        let ctx = &self.ctx;
        let programs = Pipeline::new(
            ctx,
            include_str!("render/avatar.vert"),
            include_str!("render/avatar.frag"),
        )
        .and_then(|avatar| {
            Pipeline::new(
                ctx,
                include_str!("render/screen.vert"),
                include_str!("render/finish.frag"),
            )
            .inspect_err(|_| ctx.delete_program(avatar.id))
            .map(|finish| [avatar, finish])
        });
        match programs {
            Ok(pair) => self.alternate = Some(pair),
            Err(error) => {
                eprintln!("Plaza: shaders du style {look} indisponibles, retour au Satin : {error}")
            }
        }
    }

    fn program(&self, index: usize, look: i32) -> &Pipeline {
        if let Some(pair) = self.alternate.as_ref().filter(|_| look != 0) {
            &pair[index - 1]
        } else {
            &self.pipelines[index]
        }
    }

    /// # Safety
    /// Same current context as `new`. Source pixels can be dropped on return.
    pub unsafe fn background(&mut self, src: Option<&crate::Texture>) {
        if let Some((id, _)) = self.backdrop.take() {
            self.ctx.delete_texture(id);
        }
        if let Some(t) = src {
            self.backdrop = gpu::upload(&self.ctx, t, false, self.max)
                .map(|id| (id, t.width as f32 / t.height as f32));
        }
    }

    /// Upload the pre-baked RG (slope), B (pigment), A (roughness) tiles once.
    /// # Safety
    /// Same current GLES context as `new`.
    pub unsafe fn materials(&mut self, read: &dyn Fn(&str) -> Option<Vec<u8>>) {
        if self.tiles.is_none() {
            self.tiles = Some(TILES.map(|name| {
                let bytes = read(&format!("art/materials/{name}.png"))?;
                let tile = image::load_from_memory_with_format(&bytes, image::ImageFormat::Png)
                    .ok()?
                    .into_rgba8();
                let src = crate::Texture {
                    width: tile.width(),
                    height: tile.height(),
                    rgba: tile.into_raw(),
                };
                gpu::upload(&self.ctx, &src, true, self.max)
            }));
        }
    }

    unsafe fn replace(&mut self, parts: &[Part], avatar: &Value) {
        let ctx = &self.ctx;
        let mut retired = std::mem::take(&mut self.surfaces);
        self.body = Bounds::empty();
        self.head = Bounds::empty();
        self.feet.fill(Bounds::empty());
        let mut actor = 0;
        let mut person = avatar;
        let mut guests = avatar["guests"].as_array().into_iter().flatten();
        for p in parts {
            let Some(key) = Geometry::fingerprint(p) else {
                continue;
            };
            let mesh = if let Some(i) = retired.iter().position(|m| m.mesh.key == key) {
                retired.swap_remove(i).mesh
            } else {
                let Ok(m) = Geometry::upload(ctx, p, key, true) else {
                    continue;
                };
                m
            };
            let (kind, order) = material(&p.name);
            let name = p.name.rsplit([':', '/']).next().unwrap_or(&p.name);
            let tile = detail(name, person);
            // Each actor is appended with body first, then head and face paint.
            if name == "mask" {
                person = guests.next().unwrap_or(avatar);
                actor += 1;
            }
            if order == 0 {
                let mut part = Bounds::empty();
                for v in p.vertices.chunks_exact(8) {
                    part.extend(Vec3::from_slice(v));
                }
                self.body.extend(part.lo);
                self.body.extend(part.hi);
                if name == "shoes" {
                    if let Some(b) = self.feet.get_mut(actor) {
                        b.extend(part.lo);
                        b.extend(part.hi);
                    }
                }
                // Skin is also used for the neck, bare limbs and hands. Those
                // must never change portrait magnification during a gesture.
                let face = name == "skin" && part.extent().min_element() > 0.53;
                let hat = name == "hat" && part.centre().y > 1.5;
                if face
                    || hat
                    || matches!(kind, 2 | 3 | 6)
                    || matches!(name, "head" | "ear" | "nose")
                {
                    self.head.extend(part.lo);
                    self.head.extend(part.hi);
                }
            }
            let maps = [&p.albedo, &p.normal, &p.orm].map(|t| {
                self.images
                    .get_masked(ctx, t, kind == 4, self.max, kind == 7)
            });
            self.surfaces.push(Surface {
                mesh,
                maps,
                kind,
                order,
                tint: p.color,
                rough: p.roughness.clamp(0.12, 1.),
                metal: p.metallic.clamp(0., 1.),
                tile,
            });
        }
        self.surfaces.sort_by_key(|s| s.order);
        for s in retired {
            s.mesh.release(ctx);
        }
        self.images.prune(ctx, false);
    }

    unsafe fn prepare(
        ctx: &gl::Context,
        current: &mut Option<Target>,
        size: [i32; 2],
        shadow: bool,
    ) {
        if current.as_ref().is_some_and(|t| t.size == size) {
            return;
        }
        if let Some(t) = current.take() {
            t.release(ctx);
        }
        if size[0] > 0 && size[1] > 0 {
            match Target::new(ctx, size, shadow) {
                Ok(t) => *current = Some(t),
                Err(e) => eprintln!("Plaza: {e}; direct rendering"),
            }
        }
    }

    /// # Safety
    /// Must be called on the same live GL context as `new`. A `None` update
    /// changes only camera, light and finish, without reuploading any asset.
    pub unsafe fn draw(&mut self, parts: Option<&[Part]>, cfg: &Value, w: i32, h: i32) {
        if w < 1 || h < 1 || self.pipelines.is_empty() {
            return;
        }
        self.leave_crowd();
        if let Some(p) = parts {
            self.replace(p, &cfg["avatar"]);
        }
        let look = style(cfg["style"].as_str().unwrap_or(""));
        self.prepare_style(look);
        let ctx = &self.ctx;
        let aspect = w as f32 / h as f32;
        let camera = Camera::new(cfg, self.body, self.head, aspect);
        let quality = num(cfg, "quality", 2., 0., 2.) as i32;
        let option = |name: &str| cfg[name].as_bool().unwrap_or(true);
        let size = scene_size(cfg, [w, h], self.max, quality, look, false);
        Self::prepare(ctx, &mut self.scene, size, false);
        let resolve = (7..=11).contains(&look) && (size[0] < w || size[1] < h);
        Self::prepare(
            ctx,
            &mut self.resolved,
            if resolve { size } else { [0, 0] },
            false,
        );
        let shadows = quality == 2 && option("shadow") && matches!(look, 0 | 1 | 3 | 6 | 12);
        let resolution = if look == 12 && self.max >= 2048 && w.max(h) > 500 {
            2048
        } else {
            1024
        };
        Self::prepare(
            ctx,
            &mut self.shadow,
            if shadows { [resolution; 2] } else { [0, 0] },
            true,
        );
        ctx.disable(gl::CULL_FACE);
        ctx.disable(gl::SCISSOR_TEST);
        ctx.disable(gl::BLEND);
        ctx.depth_mask(true);
        ctx.depth_func(gl::LEQUAL);
        ctx.enable(gl::DEPTH_TEST);
        ctx.clear_depth_f32(1.);
        if let Some(target) = &self.shadow {
            ctx.bind_framebuffer(gl::FRAMEBUFFER, Some(target.fbo));
            ctx.viewport(0, 0, resolution, resolution);
            ctx.clear(gl::DEPTH_BUFFER_BIT);
            let p = &self.pipelines[3];
            ctx.use_program(Some(p.id));
            ctx.uniform_matrix_4_f32_slice(
                p.loc("lamp_mvp"),
                false,
                &(camera.lamp * camera.model).to_cols_array(),
            );
            for s in self.surfaces.iter().take_while(|s| s.order == 0) {
                ctx.bind_vertex_array(Some(s.mesh.vao));
                ctx.draw_elements(gl::TRIANGLES, s.mesh.count, gl::UNSIGNED_INT, 0);
            }
            ctx.bind_vertex_array(None);
        }
        ctx.bind_framebuffer(gl::FRAMEBUFFER, self.scene.as_ref().map(|t| t.fbo));
        let [sw, sh] = self.scene.as_ref().map_or([w, h], |t| t.size);
        ctx.viewport(0, 0, sw, sh);
        ctx.clear(gl::DEPTH_BUFFER_BIT);
        ctx.disable(gl::DEPTH_TEST);
        let p = &self.pipelines[0];
        ctx.use_program(Some(p.id));
        ctx.uniform_1_i32(p.loc("light_id"), camera.key);
        ctx.uniform_1_i32(p.loc("style"), look);
        ctx.uniform_1_i32(
            p.loc("detail"),
            if cfg["quiet"] == true { 0 } else { quality },
        );
        ctx.uniform_3_f32(p.loc("layout_info"), aspect, camera.ground, camera.scale);
        let vp = camera.clip * camera.model;
        let contacts = self.feet.map(|b| {
            if !b.valid() {
                return [0.; 3];
            }
            let mut foot = b.centre();
            foot.y = b.lo.y.min(0.03);
            let screen = vp.transform_point3(foot);
            [
                screen.x * 0.5 + 0.5,
                screen.y * 0.5 + 0.5,
                (1. - b.lo.y.max(0.) * 1.35).max(0.08),
            ]
        });
        ctx.uniform_3_f32_slice(p.loc("contacts[0]"), contacts.as_flattened());
        let image = self.backdrop.filter(|_| option("backdrop"));
        unit(ctx, 0, image.map(|i| i.0));
        ctx.uniform_1_f32(p.loc("image_aspect"), image.map_or(0., |i| i.1));
        if cfg["transparent"] == true {
            ctx.clear_color(0., 0., 0., 0.);
            ctx.clear(gl::COLOR_BUFFER_BIT);
        } else {
            ctx.draw_arrays(gl::TRIANGLES, 0, 3);
        }
        ctx.enable(gl::DEPTH_TEST);
        let p = self.program(1, look);
        ctx.use_program(Some(p.id));
        ctx.uniform_matrix_4_f32_slice(p.loc("model"), false, &camera.model.to_cols_array());
        ctx.uniform_matrix_4_f32_slice(p.loc("clip"), false, &camera.clip.to_cols_array());
        ctx.uniform_matrix_4_f32_slice(p.loc("lamp"), false, &camera.lamp.to_cols_array());
        ctx.uniform_3_f32_slice(p.loc("key_dir"), &camera.light.to_array());
        ctx.uniform_1_i32(p.loc("quality"), quality);
        ctx.uniform_1_i32(p.loc("style"), look);
        ctx.uniform_1_i32(p.loc("light_id"), camera.key);
        ctx.uniform_1_f32(p.loc("exposure"), num(cfg, "exposure", 1., 0.4, 2.2));
        for (i, name) in ["albedo", "normal_map", "orm", "shadow_map", "detail_map"]
            .iter()
            .enumerate()
        {
            ctx.uniform_1_i32(p.loc(name), i as i32);
        }
        unit(ctx, 3, self.shadow.as_ref().map(|s| s.depth));
        ctx.uniform_1_i32(p.loc("shadows"), self.shadow.is_some() as i32);
        let mut blend = false;
        let mut selected = None;
        ctx.uniform_1_i32(p.loc("surface_id"), -1);
        for s in &self.surfaces {
            let tile = s.tile.filter(|&i| {
                quality == 2
                    && matches!(look, 0 | 12)
                    && self.tiles.is_some_and(|tiles| tiles[i].is_some())
            });
            if tile != selected {
                selected = tile;
                unit(ctx, 4, tile.and_then(|i| self.tiles?[i]));
                ctx.uniform_1_i32(p.loc("surface_id"), tile.map_or(-1, |i| i as i32));
            }
            if !blend && s.order > 0 {
                ctx.enable(gl::BLEND);
                // Reading the direct target as ARGB_8888 on Android also reads
                // its alpha. Keep the opaque canvas opaque even at decal edges.
                ctx.blend_func_separate(
                    gl::SRC_ALPHA,
                    gl::ONE_MINUS_SRC_ALPHA,
                    gl::ONE,
                    gl::ONE_MINUS_SRC_ALPHA,
                );
                ctx.depth_mask(false);
                blend = true;
            }
            for (i, map) in s.maps.iter().enumerate() {
                unit(ctx, i as u32, *map);
            }
            ctx.uniform_3_i32(
                p.loc("maps"),
                s.maps[0].is_some() as i32,
                s.maps[1].is_some() as i32,
                s.maps[2].is_some() as i32,
            );
            ctx.uniform_1_i32(p.loc("kind"), s.kind);
            ctx.uniform_4_f32_slice(p.loc("tint"), &s.tint);
            ctx.uniform_2_f32(p.loc("material"), s.rough, s.metal);
            s.mesh.draw_actor(ctx, look);
        }
        ctx.bind_vertex_array(None);
        ctx.depth_mask(true);
        ctx.disable(gl::DEPTH_TEST);
        ctx.disable(gl::BLEND);
        let plane =
            if image.is_none() && cfg["transparent"] != true && quality == 2 && option("post") {
                camera.ground
            } else {
                -2.
            };
        self.finish(cfg, w, h, quality, look, 0., plane);
    }

    unsafe fn finish(
        &self,
        cfg: &Value,
        w: i32,
        h: i32,
        quality: i32,
        look: i32,
        blur: f32,
        ground: f32,
    ) {
        let ctx = &self.ctx;
        let option = |name: &str| cfg[name].as_bool().unwrap_or(true);
        let post = option("post") && quality > 0;
        let pixel = (7..=11).contains(&look);
        if let Some(scene) = &self.scene {
            let [sw, sh] = scene.size;
            // Compute palette search, contours and dithering once per
            // source texel. The presentation pass only copies whole cells.
            let dst = self
                .resolved
                .as_ref()
                .filter(|_| pixel && self.alternate.is_some());
            let [rw, rh] = dst.map_or([w, h], |t| t.size);
            ctx.bind_framebuffer(gl::FRAMEBUFFER, dst.map(|t| t.fbo));
            ctx.viewport(0, 0, rw, rh);
            let p = self.program(2, look);
            ctx.use_program(Some(p.id));
            ctx.uniform_1_f32(p.loc("blur"), blur);
            ctx.uniform_1_f32(p.loc("floor_y"), ground);
            unit(ctx, 0, scene.color);
            unit(ctx, 1, Some(scene.depth));
            ctx.uniform_1_i32(p.loc("depth_map"), 1);
            ctx.uniform_2_f32(p.loc("texel"), 1. / sw as f32, 1. / sh as f32);
            ctx.uniform_1_i32(p.loc("style"), look);
            let set_grid = |pitch: i32| {
                ctx.uniform_3_i32(
                    p.loc("grid_step"),
                    pitch,
                    (sw * pitch - w).max(0) / 2,
                    (sh * pitch - h).max(0) / 2,
                );
            };
            let pitch = pixel_grid(cfg, [w, h], look).map_or(1, |(_, n)| n);
            if pixel {
                // A second hardware dither could vary within a cell.
                ctx.disable(gl::DITHER);
                ctx.uniform_1_i32(p.loc("pixel_copy"), 0);
                set_grid(if dst.is_some() { 1 } else { pitch });
            }
            let ink = if post && look == 1 {
                num(cfg, "ink_width", 100., 0., 200.) * 0.01
            } else {
                0.
            };
            ctx.uniform_1_f32(p.loc("ink_width"), ink);
            let vivid = if post && (look <= 1 || look == 12) {
                num(cfg, "vibrance", 65., 0., 100.) * 0.01
            } else {
                0.
            };
            ctx.uniform_1_f32(p.loc("vibrance"), vivid);
            ctx.uniform_1_i32(p.loc("crowd"), cfg["crowd"].is_object() as i32);
            for (name, flag) in [
                ("ao", quality == 2 && matches!(look, 0 | 12)),
                ("bloom", quality == 2 && matches!(look, 0 | 12)),
                ("vignette", look <= 1 || look == 12),
                ("fxaa", look <= 2 || look == 3 || look == 6 || look == 12),
            ] {
                ctx.uniform_1_i32(p.loc(name), (post && !pixel && flag && option(name)) as i32);
            }
            ctx.draw_arrays(gl::TRIANGLES, 0, 3);
            if let Some(t) = dst {
                ctx.bind_framebuffer(gl::FRAMEBUFFER, None);
                ctx.viewport(0, 0, w, h);
                unit(ctx, 0, t.color);
                ctx.uniform_1_i32(p.loc("pixel_copy"), 1);
                set_grid(pitch);
                ctx.draw_arrays(gl::TRIANGLES, 0, 3);
            }
            if pixel {
                ctx.enable(gl::DITHER);
            }
        }
        ctx.use_program(None);
        for i in (0..5).rev() {
            unit(ctx, i, None);
        }
    }

    /// # Safety
    /// Runs on the GL thread before destroying the EGL context. Idempotent.
    pub unsafe fn release(&mut self) {
        self.leave_crowd();
        let ctx = &self.ctx;
        for p in self
            .pipelines
            .drain(..)
            .chain(self.alternate.take().into_iter().flatten())
        {
            ctx.delete_program(p.id);
        }
        for s in self.surfaces.drain(..) {
            s.mesh.release(ctx);
        }
        self.images.prune(ctx, true);
        for tile in self.tiles.take().into_iter().flatten().flatten() {
            ctx.delete_texture(tile);
        }
        for t in [self.scene.take(), self.resolved.take(), self.shadow.take()]
            .into_iter()
            .flatten()
        {
            t.release(ctx);
        }
        self.background(None);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn raster_is_shared_by_the_plaza_and_portraits() {
        for (look, ntsc, pal) in [
            (3, 480, 480),
            (4, 480, 528),
            (5, 240, 240),
            (6, 720, 720),
            (7, 240, 288),
            (8, 224, 240),
            (9, 224, 239),
            (10, 144, 144),
            (11, 224, 224),
        ] {
            for (region, lines) in [(0, ntsc), (1, pal)] {
                let opts = json!({"region":region,"retro_scale":2});
                assert_eq!(raster(&opts, look).unwrap()[1], lines);
            }
        }
        let opts = json!({"display_mode":1,"post":false});
        assert_eq!(scene_size(&opts, [1200; 2], 4096, 1, 6, false), [1080; 2]);
        assert_eq!(scene_size(&opts, [1200; 2], 4096, 1, 0, false), [0; 2]);
        for (look, grid, pitch) in [
            (7, [162, 90], 4),
            (8, [72, 40], 9),
            (9, [108, 60], 6),
            (10, [59, 33], 11),
            (11, [108, 60], 6),
        ] {
            assert_eq!(pixel_grid(&opts, [648, 360], look), Some((grid, pitch)));
            for crowd in [false, true] {
                for quality in 0..=2 {
                    assert_eq!(
                        scene_size(&opts, [648, 360], 4096, quality, look, crowd),
                        grid
                    );
                }
            }
        }
    }

    #[test]
    fn plaza_allows_several_sprites_without_exceeding_the_display() {
        for look in 7..=11 {
            for level in 0..=2 {
                let cfg = json!({"retro_scale":level, "crowd":{"live":true}});
                let limits = raster(&json!({"retro_scale":2}), look).unwrap();
                let single = raster(&json!({"retro_scale":level}), look).unwrap();
                let many = raster(&cfg, look).unwrap();
                for i in 0..2 {
                    assert!(many[i] <= limits[i] && many[i] >= single[i]);
                    assert_eq!(many[i] > single[i], level != 2);
                }
                let view = [601, 509];
                let (size, _) = pixel_grid(&cfg, view, look).unwrap();
                assert_eq!(scene_size(&cfg, view, 4096, 0, look, true), size);
            }
        }
    }

    #[test]
    fn sprite_pitch_is_integral_on_odd_screens_and_respects_the_cap() {
        for view in [
            [1, 1],
            [160, 160],
            [641, 359],
            [359, 641],
            [719, 1481],
            [1080, 1080],
            [2160, 2160],
        ] {
            for look in 7..=11 {
                let mut last_pitch = i32::MAX;
                for level in 0..=2 {
                    let opts = json!({"retro_scale":level});
                    let (size, pitch) = pixel_grid(&opts, view, look).unwrap();
                    let cap = raster(&opts, look).unwrap();
                    assert!(pitch >= 1 && pitch <= last_pitch);
                    last_pitch = pitch;
                    for k in 0..2 {
                        assert!(size[k] > 0 && size[k] <= cap[k]);
                        let spill = size[k] * pitch - view[k];
                        assert!((0..pitch).contains(&spill));
                    }
                }
            }
        }
    }

    fn person(y: f32) -> Bounds {
        Bounds {
            lo: Vec3::new(-0.65, y, -0.6),
            hi: Vec3::new(0.65, y + 2.42, 0.6),
        }
    }

    #[test]
    fn authored_jump_stays_visible_and_does_not_move_the_floor() {
        let mut channels = [0; 32];
        channels[31] = 60;
        let cfg = json!({"view":"body","track":{"frames":[{"v":channels}]}});
        let rest = Camera::new(&cfg, person(0.), Bounds::empty(), 1.);
        let jump = Camera::new(&cfg, person(0.6), Bounds::empty(), 1.);
        let vp = jump.clip * jump.model;
        assert_eq!(rest.ground, jump.ground);
        assert_eq!(rest.model, jump.model);
        assert!(vp.transform_point3(person(0.6).hi).y < 1.);
        assert!(vp.transform_point3(person(0.).lo).y > -1.);
    }

    #[test]
    fn headroom_survives_tight_portraits() {
        let body = person(0.);
        let head = Bounds {
            lo: Vec3::new(-0.6, 1.22, -0.5),
            hi: body.hi,
        };
        for cfg in [json!({"view":"head"}), json!({"view":"body","zoom":1.4})] {
            for aspect in [0.6, 1., 1.8] {
                let c = Camera::new(&cfg, body, head, aspect);
                let vp = c.clip * c.model;
                assert!(vp.transform_point3(head.hi).y < 1.);
                assert!(vp.transform_point3(head.lo).y > -1.);
            }
        }
    }

    #[test]
    fn mesh_cache_rejects_bad_buffers_and_ignores_dye() {
        let mut p = Part {
            name: "shirt".into(),
            vertices: vec![0.; 24],
            indices: vec![0, 1, 2],
            color: [1.; 4],
            roughness: 0.65,
            metallic: 0.,
            albedo: None,
            normal: None,
            orm: None,
        };
        let key = Geometry::fingerprint(&p).unwrap();
        p.color[2] = 0.;
        assert_eq!(Geometry::fingerprint(&p), Some(key));
        p.vertices[0] = 1.;
        assert_ne!(Geometry::fingerprint(&p).unwrap(), key);
        p.indices[0] = 3;
        assert_eq!(Geometry::fingerprint(&p), None);
        p.indices[0] = 0;
        p.vertices[0] = f32::NAN;
        assert_eq!(Geometry::fingerprint(&p), None);
    }
}
