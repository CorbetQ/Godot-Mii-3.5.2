//! Reproducible CPU-side experiment with identical meshes and RGBA pixels.
use plaza::{app, model};
use std::cell::Cell;
use std::path::Path;
use std::time::Instant;

fn main() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../android/build/stage");
    let mut avatar = app::initial("")["avatar"].clone();
    assert!(root.join("portraits").is_dir());
    let mut signatures = vec![];
    for cache in [None, Some(model::Cache::default())] {
        let files = Cell::new(0);
        let bytes = Cell::new(0);
        let source = |p: &str| {
            let b = std::fs::read(root.join(p)).ok()?;
            files.set(files.get() + 1);
            bytes.set(bytes.get() + b.len());
            Some(b)
        };
        let read = |p: &str| match &cache {
            Some(c) => c.file(p, &source),
            None => source(p),
        };
        let mut times = vec![];
        let mut digits = vec![];
        for i in 0..48 {
            avatar["pose"] = serde_json::json!(i % 4);
            let start = Instant::now();
            let parts = model::build_cached(&avatar, &read, cache.as_ref());
            times.push(start.elapsed().as_micros());
            assert!(parts.len() > 5);
            digits.push(sha2_digest(&model::glb(&parts)));
        }
        times.sort();
        println!(
            "cache={} median={} us p95={} us files={} bytes={}",
            cache.is_some(),
            times[24],
            times[45],
            files.get(),
            bytes.get()
        );
        signatures.push(digits);
    }
    assert_eq!(signatures[0], signatures[1]);
}
fn sha2_digest(blob: &[u8]) -> [u8; 32] {
    use sha2::{Digest, Sha256};
    Sha256::digest(blob).into()
}
