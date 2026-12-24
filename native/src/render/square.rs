//! Large plaza. Close characters keep their own 3D meshes, immutable face
//! paint and editable outfit. Distant residents use a GPU portrait rendered by
//! the very same shader. No readback, fake faces or per-frame CPU skinning.
use super::*;
use crate::{
    crowd::{Actor, World},
    model,
};
use std::collections::{HashMap, HashSet};
use std::time::Instant;

#[path = "town.rs"]
mod town;
const CACHE_LIMIT: usize = 12;
const TEXTURE_LIMIT: usize = 22 * 1024 * 1024;

// World to light clip transform paired with its depth texture. None selects
// the inexpensive projected silhouettes (or no shadows when disabled).
type Cast = Option<(gl::Texture, Mat4)>;

#[derive(Clone, Copy)]
struct Sun {
    key: i32,
    light: Vec3,
    exposure: f32,
    quality: i32,
    style: i32,
    shadows: bool,
}
impl Sun {
    fn new(cfg: &Value) -> Self {
        let (key, light) = lighting(cfg);
        let quality = num(cfg, "quality", 1., 0., 2.) as i32;
        let look = style(cfg["style"].as_str().unwrap_or(""));
        // Eco deliberately reuses the inexpensive Satin pipeline.
        let style = if quality == 0 && look == 12 { 0 } else { look };
        Self {
            key,
            shadows: cfg["shadow"] != false && matches!(style, 0 | 1 | 3 | 6 | 12),
            light,
            exposure: num(cfg, "exposure", 1., 0.4, 2.2),
            quality,
            style,
        }
    }
    fn tint(self) -> [f32; 3] {
        let t = match self.key {
            2 => [1.09, 0.93, 0.82],
            3 => [0.78, 0.82, 1.04],
            _ => [1.; 3],
        };
        t.map(|c| c * self.exposure.sqrt())
    }
}

struct Batch {
    vao: gl::VertexArray,
    buffer: gl::Buffer,
}
impl Batch {
    unsafe fn new(ctx: &gl::Context) -> Result<Self, String> {
        let vao = ctx.create_vertex_array()?;
        let buffer = ctx
            .create_buffer()
            .inspect_err(|_| ctx.delete_vertex_array(vao))?;
        ctx.bind_vertex_array(Some(vao));
        ctx.bind_buffer(gl::ARRAY_BUFFER, Some(buffer));
        for n in 0..4 {
            ctx.enable_vertex_attrib_array(n);
            ctx.vertex_attrib_pointer_f32(n, 4, gl::FLOAT, false, 64, 16 * n as i32);
            ctx.vertex_attrib_divisor(n, 1);
        }
        ctx.bind_vertex_array(None);
        ctx.bind_buffer(gl::ARRAY_BUFFER, None);
        Ok(Self { vao, buffer })
    }
    unsafe fn upload(&self, ctx: &gl::Context, instances: &[[f32; 16]]) {
        ctx.bind_vertex_array(Some(self.vao));
        ctx.bind_buffer(gl::ARRAY_BUFFER, Some(self.buffer));
        // SAFETY: arrays of f32 are fully initialized and have no padding.
        let bytes =
            std::slice::from_raw_parts(instances.as_ptr().cast(), std::mem::size_of_val(instances));
        ctx.buffer_data_u8_slice(gl::ARRAY_BUFFER, bytes, gl::STREAM_DRAW);
        ctx.bind_buffer(gl::ARRAY_BUFFER, None);
    }
    unsafe fn release(self, ctx: &gl::Context) {
        ctx.delete_buffer(self.buffer);
        ctx.delete_vertex_array(self.vao);
    }
}

// One atlas slot per distinct visual, irrespective of how many residents
// wear it. Slots are never assigned according to a transient depth sort.
struct Sheet {
    target: Target,
    atlas: gl::Texture,
    regions: Vec<[f32; 4]>,
    rows: usize,
    ready: Vec<bool>,
    cells: Vec<usize>,
    cols: usize,
    tile: [i32; 2],
}
impl Sheet {
    fn layout(people: &[Value]) -> (Vec<usize>, usize) {
        let mut unique = HashMap::new();
        let cells = people
            .iter()
            .take(500)
            .map(|p| {
                let next = unique.len();
                *unique.entry(p).or_insert(next)
            })
            .collect();
        (cells, unique.len())
    }
    fn dimensions(n: usize) -> (usize, usize, [i32; 2]) {
        let tile = match n {
            0..=32 => [160, 224],
            33..=128 => [112, 160],
            _ => [64, 112],
        };
        let cols = ((n.max(1) as f32 * tile[1] as f32 / tile[0] as f32)
            .sqrt()
            .ceil() as usize)
            .min(n.max(1));
        (cols, n.max(1).div_ceil(cols), tile)
    }
    unsafe fn new(ctx: &gl::Context, people: &[Value]) -> Result<Self, String> {
        let (cells, n) = Self::layout(people);
        let (cols, rows, tile) = Self::dimensions(n);
        // Keep only RGBA8 for the entire atlas. One tile-sized depth target
        // is reused by every resident (under 14 MiB even for 500 looks).
        let atlas = ctx.create_texture()?;
        unit(ctx, 0, Some(atlas));
        ctx.tex_storage_2d(
            gl::TEXTURE_2D,
            1,
            gl::RGBA8,
            cols as i32 * tile[0],
            rows as i32 * tile[1],
        );
        for key in [gl::TEXTURE_MIN_FILTER, gl::TEXTURE_MAG_FILTER] {
            ctx.tex_parameter_i32(gl::TEXTURE_2D, key, gl::LINEAR as i32);
        }
        let target = Target::new(ctx, tile, false).inspect_err(|_| ctx.delete_texture(atlas))?;
        Ok(Self {
            target,
            atlas,
            ready: vec![false; n],
            regions: vec![[0.; 4]; n],
            cols,
            rows,
            tile,
            cells,
        })
    }
    fn uv(&self, slot: usize) -> [f32; 2] {
        [(slot % self.cols) as f32, (slot / self.cols) as f32]
    }
    unsafe fn begin(&mut self, ctx: &gl::Context, slot: usize, bounds: Bounds) -> Mat4 {
        let [w, h] = self.tile;
        ctx.bind_framebuffer(gl::FRAMEBUFFER, Some(self.target.fbo));
        ctx.viewport(0, 0, w, h);
        ctx.clear_color(0., 0., 0., 0.);
        ctx.clear(gl::COLOR_BUFFER_BIT | gl::DEPTH_BUFFER_BIT);
        let [x, y, width, height] = Self::frame(bounds, self.tile);
        self.regions[slot] = [x, y, width, height];
        Mat4::orthographic_rh_gl(x, x + width, y, y + height, -8., 8.)
    }
    // Fit the projected geometry including asymmetric accessories and hats,
    // leaving a transparent two-texel guard band on all four sides.
    fn frame(bounds: Bounds, [w, h]: [i32; 2]) -> [f32; 4] {
        if !bounds.valid() {
            return [-1.5, -0.15, 3., 3.];
        }
        let extent = bounds.extent();
        let dx = 2. * extent.x / (w - 4) as f32;
        let dy = 2. * extent.y / (h - 4) as f32;
        [
            bounds.lo.x - dx,
            bounds.lo.y - dy,
            extent.x + 2. * dx,
            extent.y + 2. * dy,
        ]
    }
    unsafe fn commit(&mut self, ctx: &gl::Context, slot: usize) {
        let [u, v] = self.uv(slot);
        let [w, h] = self.tile;
        unit(ctx, 0, Some(self.atlas));
        ctx.copy_tex_sub_image_2d(gl::TEXTURE_2D, 0, u as i32 * w, v as i32 * h, 0, 0, w, h);
        self.ready[slot] = true;
    }
    unsafe fn release(self, ctx: &gl::Context) {
        self.target.release(ctx);
        ctx.delete_texture(self.atlas);
    }
}

// Bound GPU memory allocated by complex accessories. The studio and export
// paths still keep their full-resolution textures.
fn smaller(texture: &mut Option<crate::Texture>, limit: u32) {
    if let Some(t) = texture {
        let stride = t.width.max(t.height).div_ceil(limit);
        if stride > 1 {
            let w = t.width.div_ceil(stride);
            let h = t.height.div_ceil(stride);
            for y in 0..h {
                let sy = (y * stride + stride / 2).min(t.height - 1);
                for x in 0..w {
                    let sx = (x * stride + stride / 2).min(t.width - 1);
                    let source = ((sy * t.width + sx) * 4) as usize;
                    let dest = ((y * w + x) * 4) as usize;
                    t.rgba.copy_within(source..source + 4, dest);
                }
            }
            t.width = w;
            t.height = h;
            t.rgba.truncate((w * h * 4) as usize);
        }
    }
}

const PORTRAIT_PITCH: f32 = 0.095;
struct Doll {
    projected: Bounds,
    pieces: Vec<(Surface, i32, Option<gl::Buffer>)>,
    images: Images,
    joints: [f32; 3],
    size: usize,
    last: u64,
}
impl Doll {
    unsafe fn new(
        ctx: &gl::Context,
        avatar: &Value,
        read: &dyn Fn(&str) -> Option<Vec<u8>>,
        cache: &model::Cache,
        near: bool,
    ) -> Self {
        let cached = |path: &str| cache.file(path, read);
        let mut base = avatar.clone();
        base["pose"] = Value::from(0);
        if let Some(obj) = base.as_object_mut() {
            obj.remove("channels");
        }
        let detail_level = if near {
            model::Detail::Walking
        } else {
            model::Detail::Portrait
        };
        let (parts, weights) = model::build_detail(&base, &cached, Some(cache), detail_level);
        let height = (num(&base, "height", 64., 0., 127.) - 64.) / 64.;
        let weight = (num(&base, "weight", 64., 0., 127.) - 64.) / 64.;
        let legs = 1. + 0.096 * height;
        let width = 1. + weight * if weight > 0. { 0.224 } else { 0.135 } + height.max(0.) * 0.059;
        let joints = [
            0.590 * legs,
            0.661 * legs + 0.440 * (1. + 0.06 * height),
            0.141 * width,
        ];
        let mut images = Images::default();
        let mut pieces = Vec::with_capacity(parts.len());
        let mut size = 0;
        let angle = Mat4::from_rotation_x(PORTRAIT_PITCH);
        let mut projected = Bounds::empty();
        for (i, mut part) in parts.into_iter().enumerate() {
            let Some(key) = Geometry::fingerprint(&part) else {
                continue;
            };
            let Ok(mesh) = Geometry::upload(ctx, &part, key, near) else {
                continue;
            };
            let name = part.name.rsplit([':', '/']).next().unwrap_or(&part.name);
            let (kind, order) = material(name);
            let mut bounds = Bounds::empty();
            for v in part.vertices.chunks_exact(8) {
                bounds.extend(Vec3::from_slice(v));
                projected.extend(angle.transform_point3(Vec3::from_slice(v)));
            }
            let c = bounds.centre();
            let rig = weights
                .get(i)
                .filter(|w| !w.is_empty() && w.len() * 8 == part.vertices.len())
                .and_then(|w| {
                    let buffer = ctx.create_buffer().ok()?;
                    ctx.bind_vertex_array(Some(mesh.vao));
                    ctx.bind_buffer(gl::ARRAY_BUFFER, Some(buffer));
                    // SAFETY: two signed bytes per vertex, no padding.
                    let bytes = std::slice::from_raw_parts(w.as_ptr().cast(), w.len() * 2);
                    ctx.buffer_data_u8_slice(gl::ARRAY_BUFFER, bytes, gl::STATIC_DRAW);
                    ctx.enable_vertex_attrib_array(3);
                    ctx.vertex_attrib_pointer_f32(3, 2, gl::BYTE, true, 2, 0);
                    ctx.bind_vertex_array(None);
                    ctx.bind_buffer(gl::ARRAY_BUFFER, None);
                    size += bytes.len();
                    Some(buffer)
                });
            let limb = if rig.is_some() {
                3
            } else if c.y < 0.49 && c.x.abs() > 0.025 && matches!(name, "shoes" | "pants" | "skin")
            {
                if c.x < 0. {
                    -1
                } else {
                    1
                }
            } else if name == "hands"
                || (c.x.abs() > 0.14 * width && c.y < 1.17 && matches!(name, "skin" | "shirt"))
            {
                if c.x < 0. {
                    -2
                } else {
                    2
                }
            } else {
                0
            };
            size += part.vertices.len() * 4 + (part.indices.len() + mesh.n64_count as usize) * 4;
            if !near {
                part.normal = None;
                part.orm = None;
            }
            let maps = [&mut part.albedo, &mut part.normal, &mut part.orm].map(|map| {
                smaller(map, if near { 512 } else { 128 });
                size += map.as_ref().map_or(0, |t| t.rgba.len() * 4 / 3);
                if near {
                    images.get_masked(ctx, map, kind == 4, 512, kind == 7)
                } else {
                    images.ephemeral(ctx, map, kind == 4, kind == 7)
                }
            });
            pieces.push((
                Surface {
                    mesh,
                    maps,
                    kind,
                    order,
                    tint: part.color,
                    rough: part.roughness,
                    metal: part.metallic,
                    tile: detail(name, &base),
                },
                limb,
                rig,
            ));
        }
        pieces.sort_by_key(|s| s.0.order);
        Self {
            pieces,
            projected,
            images,
            joints,
            size,
            last: 0,
        }
    }
    #[allow(clippy::too_many_arguments)]
    unsafe fn draw(
        &self,
        ctx: &gl::Context,
        p: &Pipeline,
        sun: Sun,
        clip: Mat4,
        model: Mat4,
        action: [f32; 4],
        shadow: Cast,
        tiles: &Option<[Option<gl::Texture>; TILES.len()]>,
    ) {
        ctx.use_program(Some(p.id));
        ctx.uniform_matrix_4_f32_slice(p.loc("clip"), false, &clip.to_cols_array());
        ctx.uniform_matrix_4_f32_slice(p.loc("model"), false, &model.to_cols_array());
        ctx.uniform_3_f32_slice(p.loc("joints"), &self.joints);
        ctx.uniform_4_f32_slice(p.loc("action"), &action);
        ctx.uniform_3_f32_slice(p.loc("key_dir"), &sun.light.to_array());
        ctx.uniform_1_i32(p.loc("quality"), sun.quality);
        ctx.uniform_1_i32(p.loc("style"), sun.style);
        ctx.uniform_1_i32(p.loc("light_id"), sun.key);
        ctx.uniform_1_f32(p.loc("exposure"), sun.exposure);
        for (i, name) in ["albedo", "normal_map", "orm", "shadow_map", "detail_map"]
            .iter()
            .enumerate()
        {
            ctx.uniform_1_i32(p.loc(name), i as i32);
        }
        unit(ctx, 3, shadow.map(|s| s.0));
        ctx.uniform_1_i32(p.loc("shadows"), shadow.is_some() as i32);
        if let Some((_, light_view)) = shadow {
            ctx.uniform_matrix_4_f32_slice(p.loc("light_view"), false, &light_view.to_cols_array());
        }
        let mut blend = false;
        for (s, limb, _) in &self.pieces {
            if !blend && s.order > 0 {
                ctx.enable(gl::BLEND);
                ctx.blend_func_separate(
                    gl::SRC_ALPHA,
                    gl::ONE_MINUS_SRC_ALPHA,
                    gl::ONE,
                    gl::ONE_MINUS_SRC_ALPHA,
                );
                ctx.depth_mask(false);
                blend = true;
            }
            let tile = s.tile.filter(|&i| {
                sun.quality == 2
                    && matches!(sun.style, 0 | 12)
                    && tiles.is_some_and(|t| t[i].is_some())
            });
            unit(ctx, 4, tile.and_then(|i| tiles.as_ref()?[i]));
            ctx.uniform_1_i32(p.loc("surface_id"), tile.map_or(-1, |i| i as i32));
            ctx.uniform_1_i32(p.loc("limb"), *limb);
            for (i, t) in s.maps.iter().enumerate() {
                unit(ctx, i as u32, *t);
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
            s.mesh.draw_actor(ctx, sun.style);
        }
        ctx.bind_vertex_array(None);
        ctx.disable(gl::BLEND);
        ctx.depth_mask(true);
    }
    unsafe fn release(mut self, ctx: &gl::Context) {
        for (s, _, rig) in self.pieces {
            s.mesh.release(ctx);
            if let Some(buffer) = rig {
                ctx.delete_buffer(buffer);
            }
        }
        self.images.prune(ctx, true);
    }
}

pub(super) struct Square {
    sheet: Sheet,
    sheet_look: (i32, bool),
    cache: model::Cache,
    town: town::Town,
    batch: Batch,
    doll: Pipeline,
    satin_only: bool,
    rtx: bool,
    caster: Option<Pipeline>,
    sprite: Pipeline,
    weather: Pipeline,
    models: HashMap<usize, Doll>,
    key: u64,
    tick: u64,
    pending: bool,
    instances: Vec<[f32; 16]>,
}
impl Square {
    unsafe fn new(ctx: &gl::Context, world: &World, style: i32) -> Result<Self, String> {
        let satin_only = style == 0;
        let rtx = style == 12;
        let source = include_str!("avatar.frag");
        let satin = satin_only.then(|| satin_source(source));
        let doll = Pipeline::new(
            ctx,
            include_str!("citizen.vert"),
            satin.as_deref().unwrap_or(source),
        )?;
        let sprite = Pipeline::new(
            ctx,
            include_str!("citizens.vert"),
            include_str!("citizens.frag"),
        )
        .inspect_err(|_| ctx.delete_program(doll.id))?;
        let weather = Pipeline::new(
            ctx,
            include_str!("weather.vert"),
            include_str!("weather.frag"),
        )
        .inspect_err(|_| {
            ctx.delete_program(doll.id);
            ctx.delete_program(sprite.id);
        })?;
        let clean = || {
            for id in [doll.id, sprite.id, weather.id] {
                ctx.delete_program(id)
            }
        };
        let batch = Batch::new(ctx).inspect_err(|_| clean())?;
        let sheet = match Sheet::new(ctx, &world.people) {
            Ok(s) => s,
            Err(e) => {
                batch.release(ctx);
                clean();
                return Err(e);
            }
        };
        let town = match town::Town::new(ctx, world.radius, rtx) {
            Ok(t) => t,
            Err(e) => {
                sheet.release(ctx);
                batch.release(ctx);
                clean();
                return Err(e);
            }
        };
        let caster = if rtx {
            Pipeline::new(
                ctx,
                include_str!("citizen.vert"),
                include_str!("shadow.frag"),
            )
            .map_err(|e| eprintln!("Plaza: {e}; using projected silhouettes"))
            .ok()
        } else {
            None
        };
        Ok(Self {
            caster,
            sheet,
            sheet_look: (-1, false),
            cache: Default::default(),
            town,
            doll,
            satin_only,
            rtx,
            sprite,
            weather,
            batch,
            key: world.cache,
            tick: 0,
            pending: true,
            models: HashMap::new(),
            instances: Vec::with_capacity(500),
        })
    }
    unsafe fn release(self, ctx: &gl::Context) {
        self.town.release(ctx);
        self.batch.release(ctx);
        self.sheet.release(ctx);
        if let Some(caster) = self.caster {
            ctx.delete_program(caster.id);
        }
        for id in [self.doll.id, self.sprite.id, self.weather.id] {
            ctx.delete_program(id)
        }
        for (_, m) in self.models {
            m.release(ctx)
        }
    }
}

#[derive(Clone, Copy)]
struct Visible<'a> {
    actor: &'a Actor,
    cell: usize,
    priority: f32,
    near: bool,
}
fn visible<'a>(
    world: &'a World,
    vp: Mat4,
    aspect: f32,
    cells: &[usize],
    quality: i32,
    cached: &HashMap<usize, Doll>,
    h: i32,
) -> Vec<Visible<'a>> {
    let mut list = Vec::with_capacity(world.actors.len());
    for actor in &world.actors {
        let Some(&cell) = cells.get(actor.index) else {
            continue;
        };
        let p = vp.transform_point3(actor.position + Vec3::Y * 1.2);
        let margin = 3.0 / world.height.max(0.1);
        if p.x.abs() > 1. + margin / aspect || p.y.abs() > 1. + margin {
            continue;
        }
        let focus = world.selected == Some(actor.index);
        let d = p.x * p.x + p.y * p.y - 0.18 * p.y;
        let priority = if focus {
            -100.
        } else {
            d - if cached.contains_key(&cell) { 0.22 } else { 0. }
        };
        list.push(Visible {
            actor,
            cell,
            priority,
            near: false,
        });
    }
    list.sort_unstable_by(|a, b| a.priority.total_cmp(&b.priority));
    let large = 2.4 * h as f32 / world.height.max(0.1) >= 48.;
    let budget = [3, 6, 9][quality as usize];
    let room = if large || list.len() <= budget {
        budget
    } else {
        0
    };
    for (i, m) in list.iter_mut().enumerate() {
        m.near = i < room || world.selected == Some(m.actor.index);
    }
    list
}

fn animation(a: &Actor) -> (f32, f32, [f32; 4]) {
    let gait = a.motion;
    let stride = a.stride * gait;
    let mut lift = stride.abs() * 0.052;
    let mut lean = stride * 0.025;
    let mut arms = [0.40 * stride, 0.32 * stride, 0., 0.];
    match a.gesture {
        1 => arms[3] = a.wave * (1.60 + 0.30 * a.pulse),
        2 => {
            lean += a.pulse * 0.17;
            arms[2] = 0.94 - 0.71 * a.pulse;
            arms[3] = 0.94 + 0.71 * a.pulse;
        }
        3 => {
            lift += a.pulse.abs() * 0.10;
            arms[2] = 0.57;
            arms[3] = 0.57
        }
        4 => arms[3] = 0.51 + 0.32 * a.pulse,
        5 => {
            lift += a.pulse.max(0.) * 0.42;
            arms[2] = 1.20;
            arms[3] = 1.20
        }
        _ => {}
    }
    (lift, lean, arms)
}

fn placement(basis: Mat4, pos: Vec3, yaw: f32, lift: f32, lean: f32) -> Mat4 {
    basis
        * Mat4::from_translation(pos + Vec3::Y * lift)
        * Mat4::from_rotation_y(yaw)
        * Mat4::from_rotation_z(lean)
}

impl Square {
    /// Fit a second depth map tightly around the active 3D residents. The
    /// population-wide pass stays instanced. Only the near budget (at most
    /// nine) needs the skinning shader and full-mesh self shadowing.
    unsafe fn cast(
        &self,
        ctx: &gl::Context,
        list: &[Visible],
        sun: Sun,
        target: &mut Option<Target>,
    ) -> Cast {
        let near = || {
            list.iter()
                .filter(|m| m.near && self.sheet.ready[m.cell] && self.models.contains_key(&m.cell))
        };
        let active =
            self.caster.is_some() && sun.shadows && sun.quality == 2 && near().next().is_some();
        let size = if active { [1024; 2] } else { [0; 2] };
        Renderer::prepare(ctx, target, size, true);
        let depth = target.as_ref()?;
        let p = self.caster.as_ref()?;
        let mut bounds = Bounds::empty();
        for m in near() {
            bounds.extend(m.actor.position);
        }
        let center = bounds.centre() + Vec3::Y * 1.25;
        let r = (bounds.hi - bounds.lo).length() * 0.5 + 2.45;
        let lamp = Mat4::orthographic_rh_gl(-r, r, -r, r, -r, r)
            * Mat4::look_at_rh(center + sun.light, center, Vec3::Y);
        ctx.bind_framebuffer(gl::FRAMEBUFFER, Some(depth.fbo));
        ctx.viewport(0, 0, size[0], size[1]);
        ctx.clear(gl::DEPTH_BUFFER_BIT);
        ctx.use_program(Some(p.id));
        ctx.uniform_matrix_4_f32_slice(p.loc("clip"), false, &lamp.to_cols_array());
        for m in near() {
            let doll = &self.models[&m.cell];
            let (lift, lean, arms) = animation(m.actor);
            let model = placement(Mat4::IDENTITY, m.actor.position, m.actor.yaw, lift, lean);
            ctx.uniform_matrix_4_f32_slice(p.loc("model"), false, &model.to_cols_array());
            ctx.uniform_3_f32_slice(p.loc("joints"), &doll.joints);
            ctx.uniform_4_f32_slice(p.loc("action"), &arms);
            for (s, limb, _) in doll.pieces.iter().take_while(|(s, _, _)| s.order == 0) {
                ctx.uniform_1_i32(p.loc("limb"), *limb);
                ctx.bind_vertex_array(Some(s.mesh.vao));
                ctx.draw_elements(gl::TRIANGLES, s.mesh.count, gl::UNSIGNED_INT, 0);
            }
        }
        ctx.bind_vertex_array(None);
        Some((depth.depth, lamp))
    }

    /// Bake only visible slots, nearest first. All subsequent frames use the
    /// existing GPU atlas while camera/object transforms continue to change.
    unsafe fn warm(
        &mut self,
        ctx: &gl::Context,
        list: &[Visible],
        world: &World,
        read: &dyn Fn(&str) -> Option<Vec<u8>>,
        lighting: Sun,
    ) {
        let quality = lighting.quality;
        let look = (lighting.style, quality == 0);
        if self.sheet_look != look {
            self.sheet_look = look;
            self.sheet.ready.fill(false);
        }
        self.pending = false;
        self.tick += 1;
        let start = Instant::now();
        let mut builds = 0;
        let mut keep = HashSet::new();
        for m in list {
            let cell = m.cell;
            if m.near {
                keep.insert(cell);
                if let Some(d) = self.models.get_mut(&cell) {
                    d.last = self.tick;
                    if self.sheet.ready[cell] {
                        continue;
                    }
                }
            } else if self.sheet.ready[cell] {
                continue;
            }
            if builds >= 10
                || (builds > 0 && start.elapsed().as_millis() >= [20, 24, 21][quality as usize])
            {
                self.pending = true;
                continue;
            }
            let avatar = &world.people[m.actor.index];
            let mut doll = Doll::new(ctx, avatar, read, &self.cache, m.near);
            if !self.sheet.ready[cell] {
                let clip = self.sheet.begin(ctx, cell, doll.projected);
                let angle = Mat4::from_rotation_x(PORTRAIT_PITCH);
                let sun = Sun {
                    key: 1,
                    shadows: false,
                    light: Vec3::new(-0.49, 0.73, 0.59).normalize(),
                    quality: quality.min(1),
                    style: lighting.style,
                    exposure: 1.,
                };
                doll.draw(ctx, &self.doll, sun, clip, angle, [0.; 4], None, &None);
                self.sheet.commit(ctx, cell);
            }
            if m.near {
                doll.last = self.tick;
                if let Some(old) = self.models.insert(cell, doll) {
                    old.release(ctx);
                }
            } else {
                doll.release(ctx);
            }
            builds += 1;
        }
        ctx.disable(gl::SCISSOR_TEST);
        while self.models.len() > CACHE_LIMIT
            || self.models.values().map(|d| d.size).sum::<usize>() > TEXTURE_LIMIT
        {
            let Some(id) = self
                .models
                .iter()
                .filter(|(i, _)| !keep.contains(*i))
                .min_by_key(|(_, m)| m.last)
                .map(|(&i, _)| i)
            else {
                break;
            };
            if let Some(old) = self.models.remove(&id) {
                old.release(ctx);
            }
        }
    }

    #[allow(clippy::too_many_arguments)]
    unsafe fn draw_people(
        &mut self,
        ctx: &gl::Context,
        list: &[Visible],
        vp: Mat4,
        world: &World,
        sun: Sun,
        tiles: &Option<[Option<gl::Texture>; TILES.len()]>,
        h: i32,
        weather: i32,
        cast: Cast,
    ) {
        let p = &self.sprite;
        ctx.use_program(Some(p.id));
        unit(ctx, 0, Some(self.sheet.atlas));
        ctx.uniform_1_i32(p.loc("atlas"), 0);
        ctx.uniform_3_f32_slice(p.loc("ambience"), &sun.tint());
        ctx.uniform_matrix_4_f32_slice(p.loc("vp"), false, &vp.to_cols_array());
        ctx.uniform_4_f32(
            p.loc("grid"),
            1. / self.sheet.cols as f32,
            1. / self.sheet.rows as f32,
            world.radius,
            world.pitch,
        );
        self.instances.clear();
        let mut near = Vec::with_capacity(CACHE_LIMIT);
        let mut gestures = Vec::new();
        for m in list {
            if !self.sheet.ready[m.cell] {
                continue;
            }
            let a = m.actor;
            let [u, v] = self.sheet.uv(m.cell);
            let (lift, lean, arms) = animation(a);
            let highlight = world.selected == Some(a.index);
            let [x, y, sx, sy] = self.sheet.regions[m.cell];
            let data = [
                a.position.x,
                a.position.y,
                a.position.z,
                a.yaw,
                u,
                v,
                lift,
                lean,
                a.stride,
                a.gesture as f32,
                a.pulse,
                highlight as i32 as f32,
                x,
                y,
                sx,
                sy,
            ];
            if m.near && self.models.contains_key(&m.cell) {
                near.push((m.cell, data, arms));
            } else {
                self.instances.push(data);
            }
            if a.gesture != 0 && h as f32 / world.height > 15. && a.buddy.is_some() {
                gestures.push(data);
            }
        }
        let far = self.instances.len();
        self.instances.extend(near.iter().map(|s| s.1));
        self.batch.upload(ctx, &self.instances);
        ctx.enable(gl::BLEND);
        ctx.blend_func_separate(
            gl::SRC_ALPHA,
            gl::ONE_MINUS_SRC_ALPHA,
            gl::ONE,
            gl::ONE_MINUS_SRC_ALPHA,
        );
        ctx.depth_mask(false);
        // The same atlas and instance buffer project the silhouettes onto
        // y=0. Cost is constant in draw calls, even with 500 residents.
        ctx.uniform_1_i32(p.loc("rtx"), self.rtx as i32);
        if self.rtx {
            let wet = weather == 2;
            let density = if sun.key == 3 {
                0.18
            } else if wet {
                0.15
            } else {
                0.35
            };
            ctx.uniform_4_f32(
                p.loc("projection"),
                -sun.light.x / sun.light.y,
                -sun.light.z / sun.light.y,
                density,
                if wet { 0.37 } else { 0.095 },
            );
            if sun.quality == 2 && weather != 3 && h as f32 / world.height > 15. {
                ctx.uniform_1_i32(p.loc("pass_id"), 4);
                ctx.draw_arrays_instanced(gl::TRIANGLE_STRIP, 0, 4, self.instances.len() as i32);
            }
            let silhouettes = if cast.is_some() {
                far
            } else {
                self.instances.len()
            };
            if sun.shadows && silhouettes != 0 {
                ctx.uniform_1_i32(p.loc("pass_id"), 3);
                ctx.draw_arrays_instanced(gl::TRIANGLE_STRIP, 0, 4, silhouettes as i32);
            }
        }
        ctx.uniform_1_i32(p.loc("pass_id"), 0);
        ctx.draw_arrays_instanced(gl::TRIANGLE_STRIP, 0, 4, self.instances.len() as i32);
        ctx.disable(gl::BLEND);
        ctx.depth_mask(true);
        if far > 0 {
            ctx.uniform_1_i32(p.loc("pass_id"), 1);
            ctx.draw_arrays_instanced(gl::TRIANGLE_STRIP, 0, 4, far as i32);
        }
        let rotation = Mat4::from_rotation_x(world.pitch);
        let clip = vp * rotation.transpose();
        let shadow = cast.map(|(texture, lamp)| (texture, lamp * rotation.transpose()));
        let mut sun = sun;
        if self.rtx {
            // Doll normals are in camera space. Rotate the key with them.
            sun.light = rotation.transform_vector3(sun.light);
        }
        for (cell, data, arms) in near {
            let mat = placement(rotation, Vec3::from_slice(&data), data[3], data[6], data[7]);
            self.models[&cell].draw(ctx, &self.doll, sun, clip, mat, arms, shadow, tiles);
        }
        if !gestures.is_empty() {
            ctx.use_program(Some(p.id));
            self.batch.upload(ctx, &gestures);
            ctx.enable(gl::BLEND);
            ctx.depth_mask(false);
            ctx.uniform_1_i32(p.loc("pass_id"), 2);
            ctx.draw_arrays_instanced(gl::TRIANGLE_STRIP, 0, 4, gestures.len() as i32);
            ctx.disable(gl::BLEND);
            ctx.depth_mask(true);
        }
        ctx.bind_vertex_array(None);
    }
}

impl Renderer {
    /// Residents actually submitted, retained 3D models and atlas slots ready.
    pub fn crowd_stats(&self) -> Option<(usize, usize, usize)> {
        self.plaza.as_ref().map(|a| {
            (
                a.instances.len(),
                a.models.len(),
                a.sheet.ready.iter().filter(|&&b| b).count(),
            )
        })
    }
    pub fn crowd_pending(&self) -> bool {
        self.plaza.as_ref().is_some_and(|a| a.pending)
    }
    pub(super) unsafe fn leave_crowd(&mut self) {
        if let Some(a) = self.plaza.take() {
            a.release(&self.ctx)
        }
    }

    /// # Safety
    /// All GL resources are owned and accessed by the calling EGL thread.
    pub unsafe fn draw_crowd(
        &mut self,
        cfg: &Value,
        world: &World,
        w: i32,
        h: i32,
        elapsed: f32,
        read: &dyn Fn(&str) -> Option<Vec<u8>>,
    ) {
        if w < 1 || h < 1 {
            return;
        }
        let sun = Sun::new(cfg);
        self.prepare_style(sun.style);
        if self.plaza.as_ref().is_none_or(|a| {
            a.key != world.cache || (a.satin_only && sun.style != 0) || a.rtx != (sun.style == 12)
        }) {
            self.leave_crowd();
            match Square::new(&self.ctx, world, sun.style) {
                Ok(a) => self.plaza = Some(a),
                Err(e) => {
                    eprintln!("Plaza: {e}");
                    return;
                }
            }
        }
        if sun.quality == 2 && matches!(sun.style, 0 | 12) {
            self.materials(read)
        }
        let plaza = self.plaza.as_mut().unwrap();
        let ctx = &self.ctx;
        let vp = world.vp(w, h);
        let list = visible(
            world,
            vp,
            w as f32 / h as f32,
            &plaza.sheet.cells,
            sun.quality,
            &plaza.models,
            h,
        );
        ctx.depth_mask(true);
        ctx.clear_depth_f32(1.);
        ctx.depth_func(gl::LEQUAL);
        ctx.enable(gl::DEPTH_TEST);
        ctx.disable(gl::BLEND);
        ctx.disable(gl::CULL_FACE);
        plaza.warm(ctx, &list, world, read, sun);

        let size = scene_size(cfg, [w, h], self.max, sun.quality, sun.style, true);
        Self::prepare(ctx, &mut self.scene, size, false);
        let resolve = matches!(sun.style, 7..=11) && (size[0] < w || size[1] < h);
        Self::prepare(
            ctx,
            &mut self.resolved,
            if resolve { size } else { [0, 0] },
            false,
        );
        let cast = plaza.cast(ctx, &list, sun, &mut self.shadow);
        let target = self.scene.as_ref().map(|s| s.fbo);
        let [sw, sh] = self.scene.as_ref().map_or([w, h], |s| s.size);
        let weather = num(&cfg["crowd"], "weather", 1., 0., 5.) as i32;
        let clock = if cfg["crowd"]["live"] == false {
            0.
        } else {
            elapsed
        };
        plaza.town.draw(
            ctx,
            sun,
            vp,
            target,
            sw,
            sh,
            clock,
            weather,
            world.radius,
            world.pitch,
            cast,
        );
        plaza.draw_people(ctx, &list, vp, world, sun, &self.tiles, h, weather, cast);
        ctx.disable(gl::DEPTH_TEST);
        if weather >= 2 {
            let p = &plaza.weather;
            ctx.use_program(Some(p.id));
            ctx.uniform_1_f32(p.loc("time"), clock);
            ctx.uniform_1_i32(p.loc("weather"), weather);
            ctx.uniform_2_f32(p.loc("viewport"), sw as f32, sh as f32);
            ctx.enable(gl::BLEND);
            ctx.blend_func_separate(
                gl::SRC_ALPHA,
                gl::ONE_MINUS_SRC_ALPHA,
                gl::ONE,
                gl::ONE_MINUS_SRC_ALPHA,
            );
            ctx.draw_arrays_instanced(
                gl::TRIANGLE_STRIP,
                0,
                4,
                [72, 140, 210][sun.quality as usize],
            );
            ctx.disable(gl::BLEND);
        }
        self.finish(cfg, w, h, sun.quality, sun.style, world.blur, -2.);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    #[test]
    fn rtx_plaza_respects_eco_and_shadow_override() {
        let config =
            |quality, shadow| Sun::new(&json!({"quality":quality,"style":"rtx","shadow":shadow}));
        assert_eq!(config(0, true).style, 0);
        for quality in [1, 2] {
            let sun = config(quality, true);
            assert_eq!(sun.style, 12);
            assert!(sun.shadows);
            assert!(!config(quality, false).shadows);
        }
    }
    #[test]
    fn small_atlas_shares_appearances_but_not_wardrobes() {
        let a = json!({"face":2,"outfit":{"top":"eeeeee"}});
        let b = json!({"face":2,"outfit":{"top":"333333"}});
        let (cells, unique) = Sheet::layout(&[a.clone(), b, a]);
        assert_eq!(unique, 2);
        assert_eq!(cells, [0, 1, 0]);
    }
    #[test]
    fn atlas_keeps_500_unique_actors_under_gl_minimum_size() {
        let actors: Vec<_> = (0..500)
            .map(|i| json!({"hair":i%128,"eye":i/128}))
            .collect();
        let (_, n) = Sheet::layout(&actors);
        assert_eq!(n, 500);
        for count in 1..=n {
            let (cols, rows, [w, h]) = Sheet::dimensions(count);
            assert!(cols * rows >= count && cols * w as usize <= 2048 && rows * h as usize <= 2048);
            let mut bounds = Bounds::empty();
            bounds.extend(Vec3::new(-1.09, -0.032, 0.));
            bounds.extend(Vec3::new(1.34, 3.55, 0.));
            let [x, y, sx, sy] = Sheet::frame(bounds, [w, h]);
            assert!(
                x < bounds.lo.x && y < bounds.lo.y && x + sx > bounds.hi.x && y + sy > bounds.hi.y
            );
        }
        let (cols, rows, [w, h]) = Sheet::dimensions(n);
        assert!((cols * rows + 2) * w as usize * h as usize * 4 < 15 * 1024 * 1024);
    }
}
