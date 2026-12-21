//! Per-context CPU cache. Keep decoded masks and immutable geometry during
//! gesture updates and pose playback. Never retain camera input or local GLBs.
use image::RgbaImage;
use std::cell::RefCell;
use std::collections::VecDeque;
use std::ops::Deref;

struct Recent<T> {
    entries: VecDeque<(String, T)>,
    bytes: usize,
}
impl<T: Clone + Deref<Target = [u8]>> Recent<T> {
    fn get(&mut self, key: &str, limit: usize, load: impl FnOnce() -> Option<T>) -> Option<T> {
        if let Some(i) = self.entries.iter().position(|(id, _)| id == key) {
            let hit = self.entries.remove(i)?;
            let result = hit.1.clone();
            self.entries.push_front(hit);
            return Some(result);
        }
        let value = load()?;
        if value.len() <= limit {
            while self.bytes + value.len() > limit || self.entries.len() >= 128 {
                let Some((_, old)) = self.entries.pop_back() else {
                    break;
                };
                self.bytes -= old.len();
            }
            self.bytes += value.len();
            self.entries.push_front((key.to_owned(), value.clone()));
        }
        Some(value)
    }
}
impl<T> Default for Recent<T> {
    fn default() -> Self {
        Self {
            entries: VecDeque::new(),
            bytes: 0,
        }
    }
}

#[derive(Default)]
pub struct Cache {
    data: RefCell<Recent<Vec<u8>>>,
    images: RefCell<Recent<RgbaImage>>,
    // At most one composited animation mask, independent of the number of
    // characters. Keep the existing 6 MiB image budget (5 MiB + 512² RGBA).
    face: RefCell<Option<(u64, crate::Texture)>>,
}
impl Cache {
    pub(super) fn face(&self, key: u64, paint: impl FnOnce() -> crate::Texture) -> crate::Texture {
        if let Some((id, mask)) = self.face.borrow().as_ref() {
            if key == *id {
                return crate::Texture {
                    width: mask.width,
                    height: mask.height,
                    rgba: mask.rgba.clone(),
                };
            }
        }
        let fresh = paint();
        let mut slot = self.face.borrow_mut();
        let (id, mask) = slot.get_or_insert_with(|| {
            (
                key,
                crate::Texture {
                    width: fresh.width,
                    height: fresh.height,
                    rgba: Vec::new(),
                },
            )
        });
        *id = key;
        mask.width = fresh.width;
        mask.height = fresh.height;
        mask.rgba.clone_from(&fresh.rgba);
        fresh
    }

    pub fn file(&self, key: &str, read: &dyn Fn(&str) -> Option<Vec<u8>>) -> Option<Vec<u8>> {
        if key.starts_with("pieces/") || key.ends_with(".png") {
            return read(key);
        }
        self.data
            .borrow_mut()
            .get(key, 4 * 1024 * 1024, || read(key))
    }
    pub(super) fn png(
        &self,
        key: &str,
        load: impl FnOnce() -> Option<RgbaImage>,
    ) -> Option<RgbaImage> {
        self.images.borrow_mut().get(key, 5 * 1024 * 1024, load)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn bounded_and_recency() {
        let mut c = Recent::<Vec<u8>>::default();
        for k in ["a", "b", "a", "c"] {
            c.get(k, 6, || Some(vec![0; 3]));
        }
        assert_eq!(c.bytes, 6);
        assert!(c.get("a", 6, || None).is_some());
        assert!(c.get("b", 6, || None).is_none());
        c.get("oversize", 6, || Some(vec![0; 7]));
        assert_eq!(c.bytes, 6);
    }
}
