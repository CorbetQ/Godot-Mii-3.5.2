//! Convert a centre-cropped 12×12 RGBA tile to the four editable Plaza inks.
//! The Android picker downsamples in its worker. No photo, path or URI is saved.
use super::*;
use base64::{engine::general_purpose::STANDARD, Engine};

type Color = [i32; 3];

fn distance(a: Color, b: Color) -> i32 {
    2 * (a[0] - b[0]).pow(2) + 4 * (a[1] - b[1]).pow(2) + (a[2] - b[2]).pow(2)
}
fn nearest(palette: &[Color], c: Color) -> usize {
    (0..palette.len())
        .min_by_key(|&i| distance(palette[i], c))
        .unwrap()
}

pub(super) fn convert(encoded: &str, outfit: &mut Value) -> bool {
    if encoded.len() != 12 * 12 * 4 * 4 / 3 {
        return false;
    }
    let Ok(data) = STANDARD.decode(encoded) else {
        return false;
    };
    if data.len() != 12 * 12 * 4 {
        return false;
    }
    let pixels = data
        .chunks_exact(4)
        .map(|p| (p[3] >= 102).then_some([p[0] as i32, p[1] as i32, p[2] as i32]))
        .collect::<Vec<_>>();
    let Some(&first) = pixels.iter().flatten().next() else {
        return false;
    };
    // Seed with the most distinct colours, then fit to the actual pixel counts.
    let mut palette = vec![first];
    for _ in 1..4 {
        let c = *pixels
            .iter()
            .flatten()
            .max_by_key(|&&x| distance(x, palette[nearest(&palette, x)]))
            .unwrap();
        if palette.contains(&c) {
            break;
        }
        palette.push(c);
    }
    for _ in 0..5 {
        let mut sums = [[0; 3]; 4];
        let mut counts = [0; 4];
        for &c in pixels.iter().flatten() {
            let i = nearest(&palette, c);
            counts[i] += 1;
            for (sum, v) in sums[i].iter_mut().zip(c) {
                *sum += v;
            }
        }
        for (i, c) in palette.iter_mut().enumerate() {
            if counts[i] > 0 {
                *c = sums[i].map(|v| (v + counts[i] / 2) / counts[i]);
            }
        }
    }
    for (i, [r, g, b]) in palette.iter().enumerate() {
        outfit[format!("ink{}", i + 1)] = json!(format!("{r:02x}{g:02x}{b:02x}"));
    }
    let tile: String = pixels
        .into_iter()
        .map(|p| p.map_or('0', |c| (b'1' + nearest(&palette, c) as u8) as char))
        .collect();
    outfit["art"] = json!(tile);
    true
}
