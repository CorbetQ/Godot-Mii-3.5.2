//! GL names are owned by one EGL context. Explicit teardown, because Android
//! may destroy a context without calling Rust on its old render thread again.
use glow::{self as gl, HasContext, PixelUnpackData};
use std::collections::HashMap;
use std::hash::{DefaultHasher, Hasher};

pub struct Pipeline {
    pub id: gl::Program,
    locations: HashMap<String, gl::UniformLocation>,
}

impl Pipeline {
    pub unsafe fn new(ctx: &gl::Context, vert: &str, frag: &str) -> Result<Self, String> {
        let id = ctx.create_program()?;
        let compile = |kind, source: &str| -> Result<(), String> {
            let shader = ctx.create_shader(kind)?;
            ctx.shader_source(shader, source);
            ctx.compile_shader(shader);
            let result = if ctx.get_shader_compile_status(shader) {
                ctx.attach_shader(id, shader);
                Ok(())
            } else {
                Err(ctx.get_shader_info_log(shader))
            };
            ctx.delete_shader(shader);
            result
        };
        if let Err(e) =
            compile(gl::VERTEX_SHADER, vert).and_then(|_| compile(gl::FRAGMENT_SHADER, frag))
        {
            ctx.delete_program(id);
            return Err(e);
        }
        ctx.link_program(id);
        if !ctx.get_program_link_status(id) {
            let log = ctx.get_program_info_log(id);
            ctx.delete_program(id);
            return Err(log);
        }
        let mut locations = HashMap::new();
        for index in 0..ctx.get_active_uniforms(id) {
            if let Some(u) = ctx.get_active_uniform(id, index) {
                if let Some(loc) = ctx.get_uniform_location(id, &u.name) {
                    locations.insert(u.name, loc);
                }
            }
        }
        Ok(Self { id, locations })
    }
    pub fn loc(&self, name: &str) -> Option<&gl::UniformLocation> {
        self.locations.get(name)
    }
}

pub unsafe fn unit(ctx: &gl::Context, n: u32, id: Option<gl::Texture>) {
    ctx.active_texture(gl::TEXTURE0 + n);
    ctx.bind_texture(gl::TEXTURE_2D, id);
}

unsafe fn sampler(ctx: &gl::Context, filter: u32, wrap: u32) {
    let target = gl::TEXTURE_2D;
    ctx.tex_parameter_i32(target, gl::TEXTURE_MIN_FILTER, filter as i32);
    ctx.tex_parameter_i32(
        target,
        gl::TEXTURE_MAG_FILTER,
        if filter == gl::NEAREST {
            gl::NEAREST
        } else {
            gl::LINEAR
        } as i32,
    );
    for a in [gl::TEXTURE_WRAP_S, gl::TEXTURE_WRAP_T] {
        ctx.tex_parameter_i32(target, a, wrap as i32);
    }
}

pub unsafe fn upload(
    ctx: &gl::Context,
    t: &crate::Texture,
    repeat: bool,
    max: i32,
) -> Option<gl::Texture> {
    upload_texture(ctx, t, repeat, max, true)
}

unsafe fn upload_texture(
    ctx: &gl::Context,
    t: &crate::Texture,
    repeat: bool,
    max: i32,
    mipmap: bool,
) -> Option<gl::Texture> {
    if t.width == 0
        || t.height == 0
        || t.width > max as u32
        || t.height > max as u32
        || u64::from(t.width) * u64::from(t.height) * 4 != t.rgba.len() as u64
    {
        return None;
    }
    let id = ctx.create_texture().ok()?;
    unit(ctx, 0, Some(id));
    sampler(
        ctx,
        if mipmap {
            gl::LINEAR_MIPMAP_LINEAR
        } else {
            gl::LINEAR
        },
        if repeat {
            gl::REPEAT
        } else {
            gl::CLAMP_TO_EDGE
        },
    );
    ctx.tex_image_2d(
        gl::TEXTURE_2D,
        0,
        gl::RGBA8 as i32,
        t.width as i32,
        t.height as i32,
        0,
        gl::RGBA,
        gl::UNSIGNED_BYTE,
        PixelUnpackData::Slice(Some(&t.rgba)),
    );
    if mipmap {
        ctx.generate_mipmap(gl::TEXTURE_2D);
    }
    Some(id)
}

// Filtering straight RGBA beside transparent black creates a grey fringe on
// pale brows and glasses. Premultiply on cache misses only. The source remains
// straight alpha for GLB, and the shader unpremultiplies after filtering.
fn premultiplied(t: &crate::Texture) -> crate::Texture {
    let mut rgba = t.rgba.clone();
    for pixel in rgba.chunks_exact_mut(4) {
        let a = pixel[3] as u16;
        if a != 255 {
            for c in &mut pixel[..3] {
                *c = ((*c as u16 * a + 127) / 255) as u8;
            }
        }
    }
    crate::Texture {
        width: t.width,
        height: t.height,
        rgba,
    }
}

// Keep image data on the GPU while it is referenced. A new shirt or face
// paint invalidates only its maps, not all the other surfaces in the model.
#[derive(Default)]
pub struct Images(HashMap<u64, (gl::Texture, bool)>);
impl Images {
    /// A one-shot source for a baked distant portrait. Generating mipmaps
    /// here would discard an entire pyramid immediately after one draw.
    pub unsafe fn ephemeral(
        &mut self,
        ctx: &gl::Context,
        src: &Option<crate::Texture>,
        repeat: bool,
        mask: bool,
    ) -> Option<gl::Texture> {
        let t = src.as_ref()?;
        let prepared = mask.then(|| premultiplied(t));
        let id = upload_texture(ctx, prepared.as_ref().unwrap_or(t), repeat, 128, false)?;
        self.0.insert(self.0.len() as u64, (id, true));
        Some(id)
    }
    pub unsafe fn get_masked(
        &mut self,
        ctx: &gl::Context,
        src: &Option<crate::Texture>,
        repeat: bool,
        max: i32,
        mask: bool,
    ) -> Option<gl::Texture> {
        let t = src.as_ref()?;
        let mut key = DefaultHasher::new();
        key.write_u8(repeat as u8);
        key.write_u8(mask as u8);
        key.write_u32(t.width);
        key.write_u32(t.height);
        key.write(&t.rgba);
        let tag = key.finish();
        if let Some((id, used)) = self.0.get_mut(&tag) {
            *used = true;
            return Some(*id);
        }
        let prepared = mask.then(|| premultiplied(t));
        let id = upload(ctx, prepared.as_ref().unwrap_or(t), repeat, max)?;
        self.0.insert(tag, (id, true));
        Some(id)
    }
    pub unsafe fn prune(&mut self, ctx: &gl::Context, all: bool) {
        self.0.retain(|_, (id, used)| {
            let keep = !all && *used;
            if !keep {
                ctx.delete_texture(*id);
            }
            *used = false;
            keep
        });
    }
}

#[test]
fn decal_upload_preserves_straight_alpha_for_export() {
    let src = crate::Texture {
        width: 3,
        height: 1,
        rgba: vec![255, 255, 255, 0, 255, 63, 1, 128, 12, 23, 45, 255],
    };
    assert_eq!(
        premultiplied(&src).rgba,
        [0, 0, 0, 0, 128, 32, 1, 128, 12, 23, 45, 255]
    );
    assert_eq!(&src.rgba[4..8], [255, 63, 1, 128]);
}

// SAFETY: slices must contain only fully initialized words with no padding.
unsafe fn bytes<T: Copy>(values: &[T]) -> &[u8] {
    unsafe { std::slice::from_raw_parts(values.as_ptr().cast(), std::mem::size_of_val(values)) }
}

// Alternate index range only. Using the source vertices keeps UVs, hard
// normals, skin weights and the geometry fingerprint intact across style
// switches. Do not simplify the face: its paint is a separate fitted shell.
fn n64_indices(p: &crate::Part) -> Vec<u32> {
    let v = &p.vertices;
    let count = v.len() / 8;
    let name = p.name.rsplit([':', '/']).next().unwrap_or(&p.name);
    if !matches!(
        name,
        "hair" | "hat" | "shirt" | "cloth" | "pants" | "shoes" | "hands"
    ) || !(75..=32768).contains(&count)
        || p.indices.len() > 1_000_000
    {
        return Vec::new();
    }
    // Parametric limbs have a duplicated UV seam at vertex 24 of each
    // ring. Retain the seam and the profile at joints, remove two of
    // every three longitudinal edges. Check topology before assuming it.
    if count.is_multiple_of(25)
        && p.indices.len() == (count / 25 - 1) * 144
        && p.indices.chunks_exact(6).enumerate().all(|(i, tri)| {
            let t = (i + i / 24) as u32;
            tri == [t, t + 1, t + 25, t + 25, t + 1, t + 26]
        })
    {
        let mut out = Vec::with_capacity(p.indices.len() / 3);
        for tri in p.indices.chunks_exact(18) {
            let t = tri[0];
            out.extend_from_slice(&[t, t + 3, t + 25, t + 25, t + 3, t + 28]);
        }
        return out;
    }
    // Imported meshes can have disconnected locks and UV islands. Only
    // collapse actual short edges between similarly oriented vertices,
    // never weld by proximity alone. Protect borders and texture seams.
    if p.indices.len() < 720 {
        return Vec::new();
    }
    let mut low = glam::Vec3::splat(f32::INFINITY);
    let mut high = -low;
    for vertex in v.chunks_exact(8) {
        let pos = glam::Vec3::from_slice(vertex);
        low = low.min(pos);
        high = high.max(pos);
    }
    // A tighter budget on hair prevents the scalp from showing through.
    let radius = (high - low).max_element() / if name == "hair" { 15. } else { 10. };
    if !radius.is_finite() || radius <= 1e-6 {
        return Vec::new();
    }
    let mut links = vec![0u32; count];
    // In a closed one-ring every neighbour appears twice.
    for tri in p.indices.chunks_exact(3) {
        for j in 0..3 {
            links[tri[j] as usize] ^= tri[(j + 1) % 3] ^ tri[(j + 2) % 3];
        }
    }
    let mut map: Vec<_> = (0..count as u32).collect();
    let mut fixed = vec![false; count];
    for tri in p.indices.chunks_exact(3) {
        for j in 0..3 {
            let a = tri[j] as usize;
            let b = tri[(j + 1) % 3] as usize;
            if fixed[b] || links[b] != 0 || map[b] != b as u32 || map[a] != a as u32 {
                continue;
            }
            let va = &v[8 * a..];
            let vb = &v[8 * b..];
            let delta = glam::Vec3::from_slice(va) - glam::Vec3::from_slice(vb);
            let na = glam::Vec3::from_slice(&va[3..]);
            let nb = glam::Vec3::from_slice(&vb[3..]);
            if delta.length_squared() <= radius * radius
                && na.dot(nb) > 0.80
                // Short edges can still cut through the fitted scalp. Bound
                // the displacement perpendicular to both tangent planes.
                && (name != "hair" || delta.dot(na).abs().max(delta.dot(nb).abs()) < 0.003)
                && (va[6] - vb[6]).abs() < 0.19
                && (va[7] - vb[7]).abs() < 0.19
            {
                map[b] = a as u32;
                fixed[a] = true;
            }
        }
    }
    let mut out = Vec::new();
    for tri in p.indices.chunks_exact(3) {
        let (a, b, c) = (
            map[tri[0] as usize],
            map[tri[1] as usize],
            map[tri[2] as usize],
        );
        if a != b && b != c && c != a {
            out.extend_from_slice(&[a, b, c]);
        }
    }
    if out.len() < 36 || out.len() * 5 > p.indices.len() * 4 {
        return Vec::new();
    }
    out
}

#[test]
fn n64_lod_keeps_seams_and_source_geometry() {
    let mut p = crate::Part {
        name: "guest:shirt".into(),
        vertices: vec![0.; 75 * 8],
        indices: Vec::new(),
        color: [1.; 4],
        roughness: 0.8,
        metallic: 0.,
        albedo: None,
        normal: None,
        orm: None,
    };
    for row in 0..2 {
        for col in 0..24 {
            let t = row * 25 + col;
            p.indices
                .extend_from_slice(&[t, t + 1, t + 25, t + 25, t + 1, t + 26]);
        }
    }
    let key = Geometry::fingerprint(&p).unwrap();
    let lod = n64_indices(&p);
    assert_eq!(lod.len() * 3, p.indices.len());
    assert_eq!(&lod[lod.len() - 6..], &[46, 49, 71, 71, 49, 74]);
    assert_eq!(Geometry::fingerprint(&p), Some(key));
    p.name = "shirt".into();
    assert_eq!(Geometry::fingerprint(&p), Some(key));
    p.name = "guest:mask".into();
    assert_ne!(Geometry::fingerprint(&p), Some(key));
    assert!(n64_indices(&p).is_empty());
    p.name = "shirt".into();
    p.indices.swap(0, 1);
    assert!(n64_indices(&p).is_empty());
}

#[test]
fn n64_imported_lod_never_welds_two_disconnected_layers() {
    let mut p = crate::Part {
        name: "hair".into(),
        vertices: Vec::new(),
        indices: Vec::new(),
        color: [1.; 4],
        roughness: 0.8,
        metallic: 0.,
        albedo: None,
        normal: None,
        orm: None,
    };
    const N: u32 = 21;
    for layer in 0..2 {
        for row in 0..N {
            for col in 0..N {
                let x = col as f32 * 0.05;
                let y = row as f32 * 0.05;
                p.vertices
                    .extend_from_slice(&[x, y, layer as f32 * 0.001, 0., 0., 1., x, y]);
                if row + 1 < N && col + 1 < N {
                    let i = layer * N * N + row * N + col;
                    p.indices
                        .extend_from_slice(&[i, i + 1, i + N, i + N, i + 1, i + N + 1]);
                }
            }
        }
    }
    let lod = n64_indices(&p);
    assert!(!lod.is_empty() && lod.len() < p.indices.len());
    assert_eq!(lod, n64_indices(&p));
    for triangle in lod.chunks_exact(3) {
        assert!(triangle
            .iter()
            .all(|i| i / (N * N) == triangle[0] / (N * N)));
    }
    // Retain thin ridges even though the grid edges are short enough to
    // collapse. Every adjacent pair now differs by at least .006 in Z.
    for vertex in p.vertices.chunks_exact_mut(8) {
        vertex[2] +=
            0.006 * ((vertex[0] * 20.).round() % 2.) + 0.012 * ((vertex[1] * 20.).round() % 2.);
    }
    assert!(n64_indices(&p).is_empty());
}

pub struct Geometry {
    pub key: u64,
    pub vao: gl::VertexArray,
    vertex: gl::Buffer,
    index: gl::Buffer,
    pub count: i32,
    pub n64_count: i32,
}
impl Geometry {
    pub fn fingerprint(p: &crate::Part) -> Option<u64> {
        if p.vertices.is_empty()
            || !p.vertices.len().is_multiple_of(8)
            || p.indices.is_empty()
            || p.indices.len() > i32::MAX as usize
            || !p.indices.len().is_multiple_of(3)
            || p.indices
                .iter()
                .any(|&v| v as usize >= p.vertices.len() / 8)
            || !p.vertices.iter().all(|x| x.is_finite())
        {
            return None;
        }
        let mut h = DefaultHasher::new();
        // The extra index range depends on the role of the part. Ignore
        // actor prefixes so equal meshes can still move between guests.
        h.write(
            p.name
                .rsplit([':', '/'])
                .next()
                .unwrap_or(&p.name)
                .as_bytes(),
        );
        h.write_usize(p.vertices.len());
        // SAFETY: these are packed f32 and u32 arrays.
        unsafe {
            h.write(bytes(&p.vertices));
            h.write(bytes(&p.indices));
        }
        Some(h.finish())
    }
    pub unsafe fn new(ctx: &gl::Context, p: &crate::Part, key: u64) -> Result<Self, String> {
        Self::upload(ctx, p, key, false)
    }
    pub unsafe fn upload(
        ctx: &gl::Context,
        p: &crate::Part,
        key: u64,
        near: bool,
    ) -> Result<Self, String> {
        let vao = ctx.create_vertex_array()?;
        let vertex = ctx
            .create_buffer()
            .inspect_err(|_| ctx.delete_vertex_array(vao))?;
        let index = ctx.create_buffer().inspect_err(|_| {
            ctx.delete_vertex_array(vao);
            ctx.delete_buffer(vertex);
        })?;
        ctx.bind_vertex_array(Some(vao));
        ctx.bind_buffer(gl::ARRAY_BUFFER, Some(vertex));
        ctx.buffer_data_u8_slice(gl::ARRAY_BUFFER, bytes(&p.vertices), gl::STATIC_DRAW);
        ctx.bind_buffer(gl::ELEMENT_ARRAY_BUFFER, Some(index));
        let reduced = if near { n64_indices(p) } else { Vec::new() };
        if reduced.is_empty() {
            ctx.buffer_data_u8_slice(gl::ELEMENT_ARRAY_BUFFER, bytes(&p.indices), gl::STATIC_DRAW);
        } else {
            let all = [p.indices.as_slice(), reduced.as_slice()].concat();
            ctx.buffer_data_u8_slice(gl::ELEMENT_ARRAY_BUFFER, bytes(&all), gl::STATIC_DRAW);
        }
        for (slot, count, offset) in [(0, 3, 0), (1, 3, 12), (2, 2, 24)] {
            ctx.enable_vertex_attrib_array(slot);
            ctx.vertex_attrib_pointer_f32(slot, count, gl::FLOAT, false, 32, offset);
        }
        ctx.bind_vertex_array(None);
        ctx.bind_buffer(gl::ARRAY_BUFFER, None);
        Ok(Self {
            vao,
            vertex,
            index,
            count: p.indices.len() as i32,
            n64_count: reduced.len() as i32,
            key,
        })
    }
    pub unsafe fn draw_actor(&self, ctx: &gl::Context, style: i32) {
        let (count, offset) = if style == 7 && self.n64_count > 0 {
            (self.n64_count, self.count * 4)
        } else {
            (self.count, 0)
        };
        ctx.bind_vertex_array(Some(self.vao));
        ctx.draw_elements(gl::TRIANGLES, count, gl::UNSIGNED_INT, offset);
    }
    pub unsafe fn release(self, ctx: &gl::Context) {
        ctx.delete_vertex_array(self.vao);
        ctx.delete_buffer(self.vertex);
        ctx.delete_buffer(self.index);
    }
}

pub struct Target {
    pub size: [i32; 2],
    pub fbo: gl::Framebuffer,
    pub color: Option<gl::Texture>,
    pub depth: gl::Texture,
}
impl Target {
    pub unsafe fn new(ctx: &gl::Context, size: [i32; 2], shadow: bool) -> Result<Self, String> {
        let [w, h] = size;
        let fbo = ctx.create_framebuffer()?;
        let depth = ctx
            .create_texture()
            .inspect_err(|_| ctx.delete_framebuffer(fbo))?;
        let color = if shadow {
            None
        } else {
            Some(ctx.create_texture().inspect_err(|_| {
                ctx.delete_texture(depth);
                ctx.delete_framebuffer(fbo);
            })?)
        };
        let target = Self {
            size,
            fbo,
            color,
            depth,
        };
        ctx.bind_framebuffer(gl::FRAMEBUFFER, Some(fbo));
        unit(ctx, 0, Some(depth));
        sampler(
            ctx,
            if shadow { gl::LINEAR } else { gl::NEAREST },
            gl::CLAMP_TO_EDGE,
        );
        ctx.tex_image_2d(
            gl::TEXTURE_2D,
            0,
            gl::DEPTH_COMPONENT24 as i32,
            w,
            h,
            0,
            gl::DEPTH_COMPONENT,
            gl::UNSIGNED_INT,
            PixelUnpackData::Slice(None),
        );
        if shadow {
            ctx.tex_parameter_i32(
                gl::TEXTURE_2D,
                gl::TEXTURE_COMPARE_MODE,
                gl::COMPARE_REF_TO_TEXTURE as i32,
            );
            ctx.tex_parameter_i32(gl::TEXTURE_2D, gl::TEXTURE_COMPARE_FUNC, gl::LEQUAL as i32);
        }
        ctx.framebuffer_texture_2d(
            gl::FRAMEBUFFER,
            gl::DEPTH_ATTACHMENT,
            gl::TEXTURE_2D,
            Some(depth),
            0,
        );
        if let Some(c) = color {
            unit(ctx, 0, Some(c));
            sampler(ctx, gl::LINEAR, gl::CLAMP_TO_EDGE);
            ctx.tex_image_2d(
                gl::TEXTURE_2D,
                0,
                gl::RGBA8 as i32,
                w,
                h,
                0,
                gl::RGBA,
                gl::UNSIGNED_BYTE,
                PixelUnpackData::Slice(None),
            );
            ctx.framebuffer_texture_2d(
                gl::FRAMEBUFFER,
                gl::COLOR_ATTACHMENT0,
                gl::TEXTURE_2D,
                Some(c),
                0,
            );
        } else {
            ctx.draw_buffers(&[gl::NONE]);
            ctx.read_buffer(gl::NONE);
        }
        let status = ctx.check_framebuffer_status(gl::FRAMEBUFFER);
        ctx.bind_framebuffer(gl::FRAMEBUFFER, None);
        unit(ctx, 0, None);
        if status != gl::FRAMEBUFFER_COMPLETE {
            target.release(ctx);
            return Err(format!("GLES framebuffer {status:#x}"));
        }
        Ok(target)
    }
    pub unsafe fn release(self, ctx: &gl::Context) {
        ctx.delete_framebuffer(self.fbo);
        ctx.delete_texture(self.depth);
        if let Some(c) = self.color {
            ctx.delete_texture(c);
        }
    }
}
