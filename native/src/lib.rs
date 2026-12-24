pub struct Texture {
    pub width: u32,
    pub height: u32,
    pub rgba: Vec<u8>,
}
pub struct Part {
    pub name: String,
    /// Interleaved position xyz, normal xyz, UV st. CCW triangles.
    pub vertices: Vec<f32>,
    pub indices: Vec<u32>,
    /// sRGB factor and opacity
    pub color: [f32; 4],
    pub roughness: f32,
    pub metallic: f32,
    pub albedo: Option<Texture>,
    pub normal: Option<Texture>,
    pub orm: Option<Texture>,
}

#[cfg(target_os = "android")]
mod android;
pub mod app;
pub mod create;
#[cfg(target_os = "windows")]
mod desktop;
pub mod crowd;
pub mod model;
pub mod render;
pub mod scene;
pub mod session;
pub mod share;
