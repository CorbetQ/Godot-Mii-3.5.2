//! The plaza simulation belongs to the GL thread. The UI publishes immutable
//! visual data once, not 500 JSON documents per draw. Positions are local to
//! the visit. Only confirmed encounters are collected by the UI worker.
use glam::{vec2, vec3, Mat4, Vec2, Vec3};
use serde_json::Value;
use std::collections::{hash_map::DefaultHasher, HashMap};
use std::hash::{Hash, Hasher};
use std::sync::{Arc, Mutex};

pub const CAPACITY: usize = 500;
const CELL: f32 = 3.05;
const STATURE: f32 = 2.4;
const MAX_PENDING: usize = 32;

#[derive(Clone, Copy, Default)]
struct Identity {
    id: usize,
    energy: f32,
    social: f32,
    friend: Option<usize>,
}
#[derive(Clone)]
struct Roster {
    key: u64,
    people: Arc<Vec<Value>>,
    traits: Arc<Vec<Identity>>,
}

static ROSTER: Mutex<Option<Roster>> = Mutex::new(None);
static MEETINGS: Mutex<Vec<(usize, usize)>> = Mutex::new(Vec::new());

fn strength(v: &Value, default: f32) -> f32 {
    v.as_f64()
        .map_or(default, |n| (n as f32 * 0.01).clamp(0., 1.))
}
fn visual_key(key: &str) -> bool {
    !matches!(
        key,
        "stats" | "closet" | "birthday" | "raw" | "name" | "nick" | "group" | "fav" | "trash"
    )
}

impl Roster {
    fn new(rows: &[(usize, &Value)], key: u64) -> Self {
        let mut people = Vec::with_capacity(rows.len());
        let mut traits = Vec::with_capacity(rows.len());
        let mut favorites = vec![5.; rows.len()];
        let indices: HashMap<usize, usize> = rows
            .iter()
            .enumerate()
            .map(|(i, (id, _))| (*id, i))
            .collect();
        for &(id, p) in rows {
            let stat = &p["stats"];
            let energy = [0.45, 0.84, 0.66, 0.72, 0.25, 0.61]
                [usize_of(&p["personality"]).unwrap_or(0).min(5)];
            traits.push(Identity {
                id,
                energy: strength(&stat["trait0"], energy),
                social: strength(&stat["trait1"], 0.5),
                friend: None,
            });
            let lean = p
                .as_object()
                .map(|obj| {
                    Value::Object(
                        obj.iter()
                            .filter(|(k, _)| visual_key(k))
                            .map(|(k, v)| (k.clone(), v.clone()))
                            .collect(),
                    )
                })
                .unwrap_or_default();
            people.push(lean);
        }
        // Bonds in existing saves can be stored on either member of a pair.
        for (i, (_, p)) in rows.iter().enumerate() {
            if let Some(stats) = p["stats"].as_object() {
                for (k, v) in stats {
                    let Some(&j) = k
                        .strip_prefix("friend_")
                        .and_then(|n| n.parse::<usize>().ok())
                        .and_then(|j| indices.get(&j))
                    else {
                        continue;
                    };
                    if i == j {
                        continue;
                    }
                    let strength = v.as_f64().unwrap_or_default();
                    for (a, b) in [(i, j), (j, i)] {
                        if strength > favorites[a] {
                            favorites[a] = strength;
                            traits[a].friend = Some(b)
                        }
                    }
                }
            }
        }
        Self {
            key,
            people: Arc::new(people),
            traits: Arc::new(traits),
        }
    }
}

/// A change to a Mii's appearance or to roster membership rebuilds the atlas.
/// A different camera, selection or recorded meeting must not evict it.
pub(crate) fn publish(rows: &[(usize, &Value)]) -> u64 {
    let rows = &rows[..rows.len().min(CAPACITY)];
    let mut hash = DefaultHasher::new();
    for &(id, p) in rows {
        id.hash(&mut hash);
        if let Some(obj) = p.as_object() {
            for (k, v) in obj {
                if visual_key(k) {
                    k.hash(&mut hash);
                    v.hash(&mut hash);
                }
            }
        }
        p["stats"]["trait0"].hash(&mut hash);
        p["stats"]["trait1"].hash(&mut hash);
    }
    let key = stamp(hash);
    let mut slot = ROSTER.lock().unwrap_or_else(|e| e.into_inner());
    if slot.as_ref().is_none_or(|r| r.key != key) {
        *slot = Some(Roster::new(rows, key));
    }
    key
}
fn stamp(h: DefaultHasher) -> u64 {
    // All exact across JSON, JNI and Android's number conversions.
    (h.finish() & ((1u64 << 53) - 1)).max(1)
}
pub(crate) fn collect() -> Vec<(usize, usize)> {
    std::mem::take(&mut *MEETINGS.lock().unwrap_or_else(|e| e.into_inner()))
}
pub fn clear() {
    *ROSTER.lock().unwrap_or_else(|e| e.into_inner()) = None;
    MEETINGS.lock().unwrap_or_else(|e| e.into_inner()).clear();
}

#[derive(Clone, Copy, Debug, Default)]
pub struct Actor {
    /// Stable index of the atlas tile, independent of painter's order.
    pub index: usize,
    /// Original library index. Trashed entries and demos are never selectable.
    pub id: usize,
    pub position: Vec3,
    pub yaw: f32,
    pub stride: f32,
    pub motion: f32,
    pub wave: f32,
    /// None, wave, dance, laugh, chat or jump.
    pub gesture: u8,
    pub pulse: f32,
    pub buddy: Option<usize>,
}

#[derive(Default)]
pub struct World {
    pub actors: Vec<Actor>,
    pub people: Arc<Vec<Value>>,
    pub center: Vec3,
    pub height: f32,
    pub pitch: f32,
    pub radius: f32,
    /// Atlas index of the tracked Mii for the high-detail pass.
    pub selected: Option<usize>,
    pub cache: u64,
    /// Normalized velocity of the short lens transition.
    pub blur: f32,
}
impl World {
    pub fn vp(&self, w: i32, h: i32) -> Mat4 {
        let y = 0.5 * self.height.max(0.1);
        let x = y * w.max(1) as f32 / h.max(1) as f32;
        let depth = 2. * self.radius + 30.;
        Mat4::orthographic_rh_gl(-x, x, -y, y, -depth, depth)
            * Mat4::from_rotation_x(self.pitch)
            * Mat4::from_translation(-self.center)
    }
}

#[derive(Clone, Copy, Default)]
struct Walker {
    pos: Vec2,
    prev: Vec2,
    velocity: Vec2,
    home: Vec2,
    goal: Vec2,
    yaw: f32,
    beat: f32,
    wait: f32,
    cooldown: f32,
    buddy: Option<usize>,
    gesture: u8,
    timeout: f32,
}

#[derive(Clone, Copy, Default)]
struct Camera {
    center: Vec3,
    height: f32,
    pitch: f32,
}
#[derive(Clone, Copy, Default, PartialEq)]
struct Controls {
    focus: Option<usize>,
    follow: bool,
    tour: bool,
    fountain: bool,
    zoom: f32,
    pan: Vec2,
    duo: Option<usize>,
    kind: u8,
    seq: usize,
}

#[derive(Default)]
pub struct Crowd {
    world: World,
    ids: Arc<Vec<Identity>>,
    walkers: Vec<Walker>,
    // Linked cell lists are rebuilt in O(n) with no per-frame heap traffic.
    cells: Vec<usize>,
    next: Vec<usize>,
    side: usize,
    rng: u32,
    age: f32,
    debt: f32,
    elapsed: Option<f32>,
    width: i32,
    height: i32,
    controls: Controls,
    from: Camera,
    transition: f32,
    count: usize,
    incoming: bool,
    shared: bool,
    last_meeting: f32,
}
fn usize_of(v: &Value) -> Option<usize> {
    v.as_f64()
        .filter(|v| v.trunc() == *v && *v >= 0. && *v <= i32::MAX as f64)
        .map(|v| v as usize)
}
fn number(v: &Value, default: f32) -> f32 {
    v.as_f64()
        .map(|v| v as f32)
        .filter(|v| v.is_finite())
        .unwrap_or(default)
}
fn roll(seed: &mut u32) -> f32 {
    *seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
    (*seed >> 8) as f32 / 16777216.
}
fn ease(t: f32) -> f32 {
    let t = t.clamp(0., 1.);
    t * t * (3. - 2. * t)
}
fn radius(n: usize) -> f32 {
    ((n as f32).sqrt() * 1.31 + 1.2).max(3.6)
}
fn origin(i: usize, n: usize) -> Vec2 {
    if n <= 5 {
        match (n, i) {
            (1, _) => Vec2::ZERO,
            (2, 0) => vec2(-1.04, 0.),
            (2, _) => vec2(1.04, 0.),
            (_, 0) => vec2(0., 1.24),
            (_, 1) => vec2(-2., -0.18),
            (_, 2) => vec2(2., -0.18),
            (4, _) => vec2(0., -2.40),
            (_, 3) => vec2(-1., -2.4),
            _ => vec2(1., -2.4),
        }
    } else {
        // Vogel spiral is stable as new arrivals are added. Leave a small
        // buffer around the first Mii rather than spawning on top of it.
        let a = i as f32 * 2.399963;
        let r = if i == 0 {
            0.
        } else {
            (i as f32 + 1.15).sqrt() * 1.31
        };
        vec2(a.cos(), a.sin()) * r
    }
}

impl Crowd {
    fn setup(&mut self, r: Roster, incoming: bool, shared: bool) {
        let n = r.people.len();
        self.shared = shared;
        self.ids = r.traits;
        self.rng = (r.key as u32) ^ 0x62d84e71;
        self.world = World {
            cache: r.key,
            people: r.people,
            actors: Vec::with_capacity(n),
            radius: radius(n),
            ..Default::default()
        };
        self.walkers.clear();
        for i in 0..n {
            let at = origin(i, n);
            self.walkers.push(Walker {
                pos: at,
                prev: at,
                home: at,
                goal: at,
                wait: 0.25 + 1.25 * roll(&mut self.rng),
                cooldown: 0.95 + 2.8 * roll(&mut self.rng),
                beat: std::f32::consts::TAU * roll(&mut self.rng),
                ..Default::default()
            });
        }
        self.incoming = incoming && n > 6;
        self.age = 0.;
        self.debt = 0.;
        self.last_meeting = -1.;
        self.elapsed = None;
        self.controls = Controls::default();
        self.from = Camera::default();
        self.transition = 1.;
        self.count = if self.incoming { 5 } else { n };
        self.side = 2 * (self.world.radius / CELL).ceil() as usize + 5;
        self.cells.resize(self.side * self.side, usize::MAX);
        self.next.resize(n, usize::MAX);
    }
    fn load(&mut self, cfg: &Value) {
        let c = &cfg["crowd"];
        let incoming = c["arrive"] == true && c["live"] != false;
        if let Some(rows) = c["people"].as_array() {
            let rows = &rows[..rows.len().min(CAPACITY)];
            let key = c["cache"].as_u64().unwrap_or_else(|| {
                let mut h = DefaultHasher::new();
                rows.hash(&mut h);
                stamp(h)
            });
            if self.world.cache == key && self.ids.len() == rows.len() && !self.shared {
                return;
            }
            let entries: Vec<_> = rows
                .iter()
                .enumerate()
                .map(|(i, row)| {
                    (
                        usize_of(&row["id"]).unwrap_or(i),
                        row.get("avatar").unwrap_or(row),
                    )
                })
                .collect();
            self.setup(Roster::new(&entries, key), incoming, false);
        } else if let Some(key) = c["cache"].as_u64() {
            if self.world.cache == key && self.shared {
                return;
            }
            let published = ROSTER.lock().unwrap_or_else(|e| e.into_inner()).clone();
            if let Some(r) = published.filter(|r| r.key == key) {
                self.setup(r, incoming, true)
            }
        }
    }
    fn index(&self, id: &Value) -> Option<usize> {
        let id = usize_of(id)?;
        self.ids.iter().position(|x| x.id == id)
    }
    fn choose_goal(&mut self, i: usize, limit: f32) {
        let id = self.ids[i];
        let pos = self.walkers[i].pos;
        let mut dest = None;
        if let Some(friend) = id.friend.filter(|&j| j < self.count) {
            if roll(&mut self.rng) < 0.40 {
                let p = self.walkers[friend].pos
                    + Vec2::from_angle(std::f32::consts::TAU * roll(&mut self.rng)) * 1.95;
                if p.length_squared() < limit * limit {
                    dest = Some(p)
                }
            }
        }
        // In sparse groups interactions remain possible even when residents
        // have roamed to opposite edges of the square.
        if self.count > 1 && self.count <= 6 && self.walkers[i].cooldown <= 0. && dest.is_none() {
            let other = self.walkers[(i + 1) % self.count].pos;
            dest = Some(other + (pos - other).normalize_or_zero() * 1.85);
        }
        for _ in 0..6 {
            if dest.is_some() {
                break;
            }
            let p = pos
                + Vec2::from_angle(std::f32::consts::TAU * roll(&mut self.rng))
                    * (1.15 + roll(&mut self.rng) * (2.2 + 3.1 * id.energy));
            if p.length_squared() < limit * limit {
                dest = Some(p)
            }
        }
        let walker = &mut self.walkers[i];
        walker.goal = dest.unwrap_or(walker.home).clamp_length_max(limit);
        walker.timeout = 3.0 + walker.goal.distance(pos) * 1.5;
    }
    fn pair(&mut self, i: usize, j: usize) {
        let kind = 1 + (roll(&mut self.rng) * 5.) as u8;
        let duration = 2.2 + roll(&mut self.rng) * 1.55;
        for (person, other) in [(i, j), (j, i)] {
            let a = &mut self.walkers[person];
            a.buddy = Some(other);
            a.gesture = kind;
            a.wait = duration;
            a.velocity = Vec2::ZERO;
            a.goal = a.pos;
            a.cooldown = duration + 4. + roll(&mut self.rng) * 7.;
            a.beat = 0.;
        }
        // Coalesce spontaneous encounters. No per-frame writes, no automatic
        // points, and no unlimited queue during a long unattended session.
        if self.shared && self.age - self.last_meeting >= 0.95 {
            self.last_meeting = self.age;
            let (a, b) = (self.ids[i].id, self.ids[j].id);
            let pair = (a.min(b), a.max(b));
            // The final draw of an old view may arrive after leaving the
            // plaza. It must not write a relationship into a different save.
            let current = ROSTER.lock().unwrap_or_else(|e| e.into_inner());
            if !current
                .as_ref()
                .is_some_and(|r| Arc::ptr_eq(&r.people, &self.world.people))
            {
                return;
            }
            let mut queue = MEETINGS.lock().unwrap_or_else(|e| e.into_inner());
            if queue.len() < MAX_PENDING && !queue.contains(&pair) {
                queue.push(pair)
            }
        }
    }
    fn bucket(&self, p: Vec2) -> usize {
        let col = (p.x / CELL).floor() as isize + (self.side / 2) as isize;
        let row = (p.y / CELL).floor() as isize + (self.side / 2) as isize;
        row as usize * self.side + col as usize
    }
    fn step(&mut self, dt: f32, pinned: Option<usize>) {
        self.cells.fill(usize::MAX);
        for i in 0..self.count {
            let k = self.bucket(self.walkers[i].pos);
            self.next[i] = self.cells[k];
            self.cells[k] = i;
            let a = &mut self.walkers[i];
            a.prev = a.pos;
            a.cooldown -= dt;
            a.wait -= dt;
            if pinned == Some(i) {
                a.wait = a.wait.max(dt);
                a.velocity = Vec2::ZERO;
            }
            a.timeout -= dt;
            if a.wait <= 0. {
                a.buddy = None;
                a.gesture = 0;
            }
        }
        let limit = (radius(self.count) - 0.25).min(self.world.radius - 0.25);
        for i in 0..self.count {
            if self.walkers[i].wait > 0. {
                continue;
            }
            let id = self.ids[i];
            let pos = self.walkers[i].prev;
            if self.walkers[i].goal.distance_squared(pos) < 0.035 || self.walkers[i].timeout <= 0. {
                self.choose_goal(i, limit);
                if self.age > 2.5 && roll(&mut self.rng) < 0.2 {
                    let a = &mut self.walkers[i];
                    a.wait = 0.6 + roll(&mut self.rng) * 1.65;
                    a.velocity = Vec2::ZERO;
                    a.gesture = 1 + (roll(&mut self.rng) * 3.) as u8;
                    continue;
                }
            }
            let heading = (self.walkers[i].goal - pos).normalize_or_zero();
            let cell = self.bucket(pos);
            let mut avoid = Vec2::ZERO;
            let mut nearest = None;
            let mut best = CELL * CELL;
            for base in [cell - self.side, cell, cell + self.side] {
                for k in base - 1..=base + 1 {
                    let mut j = self.cells[k];
                    while j != usize::MAX {
                        let next = self.next[j];
                        if j != i {
                            let other = &self.walkers[j];
                            let diff = pos - other.prev;
                            let d2 = diff.length_squared();
                            if d2 < 1.85 * 1.85 {
                                let distance = d2.sqrt().max(0.001);
                                avoid += diff * ((1.85 - distance) * 3.1 / distance);
                                // Passing on the same local side avoids deadlocks
                                // between two opposing walkers in narrow gaps.
                                if heading.dot(diff) < -0.65 {
                                    avoid += heading.perp() * 0.43
                                }
                            }
                            if d2 > 1.45 * 1.45
                                && d2 < best
                                && other.wait <= 0.
                                && other.cooldown <= 0.
                            {
                                nearest = Some(j);
                                best = d2;
                            }
                        }
                        j = next;
                    }
                }
            }
            if self.walkers[i].cooldown <= 0. {
                if let Some(j) = nearest {
                    let rate = 0.32 + 1.44 * (id.social + self.ids[j].social) * 0.5;
                    if roll(&mut self.rng) < dt * rate {
                        self.pair(i, j);
                        continue;
                    }
                }
            }
            let desired = (heading + avoid).clamp_length_max(1.) * (0.62 + id.energy * 1.05);
            let walker = &mut self.walkers[i];
            walker.velocity = walker.velocity.lerp(desired, (dt * 5.2).min(1.));
            walker.pos = (pos + walker.velocity * dt).clamp_length_max(limit);
            if walker.pos.distance_squared(pos) < 0.00006 {
                walker.timeout = 0.
            }
        }
        for i in 0..self.count {
            let a = &self.walkers[i];
            let yaw = if let Some(j) = a.buddy {
                let x = self.walkers[j].pos.x - a.pos.x;
                if x.abs() < 0.1 {
                    if j > i {
                        0.72
                    } else {
                        -0.72
                    }
                } else {
                    x.signum() * 0.89
                }
            } else {
                (a.velocity.x * 1.12).clamp(-1.22, 1.22)
            };
            self.walkers[i].yaw += (yaw - a.yaw) * (dt * 4.8).min(1.);
        }
    }

    fn destination(&self, control: Controls, aspect: f32) -> Camera {
        let p = radius(self.count);
        let rise = ease((self.count as f32 - 4.) / 35.);
        let pitch = 0.30 + 0.42 * rise;
        let height = (2.0 * p * pitch.sin() + 3.4)
            .max(5.65)
            .max((2.0 * p + 1.65) / aspect);
        let mut cam = Camera {
            center: vec3(0., 1.16, 0.),
            height,
            pitch,
        };
        if control.duo.is_some() {
            cam.height = 4.15f32.max(4.2 / aspect);
            cam.pitch = 0.17;
        } else if let Some(i) = control.focus {
            let pos = self.walkers[i].pos;
            cam.center = vec3(pos.x, 1.2, pos.y);
            cam.height = if control.follow { 6.5f32 } else { 3.65f32 }.max(2.4 / aspect);
            cam.pitch = if control.follow {
                0.33 + 0.17 * rise
            } else {
                0.12 + 0.08 * rise
            };
        } else if control.tour {
            let t = self.age * 0.21;
            cam.center = vec3((t * 1.45).sin() * p * 0.56, 1.23, -t.cos() * p * 0.72);
            cam.height = 7.6 + 1.24 * (t * 1.92).sin();
            cam.pitch = 0.45 + rise * 0.12 + 0.11 * t.cos();
        } else if control.fountain {
            cam.center = vec3(0., 1.36, -self.world.radius - 1.6);
            cam.height = 7.4;
            cam.pitch = 0.31;
        } else {
            cam.center += vec3(control.pan.x, 0., control.pan.y) * p;
            cam.height = (height / control.zoom).max(3.9);
            cam.pitch = pitch + (0.27 + 0.30 * rise - pitch) * ease((control.zoom - 1.) / 3.);
        }
        cam
    }

    fn camera(&mut self, control: Controls, dt: f32, animate: bool, blur: bool) {
        let aspect = self.width.max(1) as f32 / self.height.max(1) as f32;
        let target = self.destination(control, aspect);
        let w = &mut self.world;
        if control != self.controls {
            self.controls = control;
            self.from = Camera {
                center: w.center,
                height: w.height,
                pitch: w.pitch,
            };
            self.transition = 0.;
        }
        self.transition = if animate && self.from.height > 0. {
            (self.transition + dt / 0.4).min(1.)
        } else {
            1.
        };
        let u = ease(self.transition);
        w.center = self.from.center.lerp(target.center, u);
        w.height = if self.from.height > 0. {
            // Interpolate logarithmic scale to keep 500-resident zooms smooth.
            (self.from.height.ln() * (1. - u) + target.height.ln() * u).exp()
        } else {
            target.height
        };
        w.pitch = self.from.pitch + (target.pitch - self.from.pitch) * u;
        w.selected = control.focus;
        w.blur = if blur && self.transition > 0. && self.transition < 1. {
            (std::f32::consts::PI * self.transition).sin()
        } else {
            0.
        };
    }

    fn build_actors(&mut self, control: Controls, mix: f32, live: bool, festival: bool) {
        let w = &mut self.world;
        w.actors.clear();
        let dance = (self.age > 52. && self.age % 52. < 3.25
            || festival && (2.0..5.25).contains(&self.age))
            && live;
        for i in 0..self.count {
            let a = self.walkers[i];
            let p = a.prev.lerp(a.pos, mix);
            let focused = control.focus == Some(i);
            let mut gesture = if dance && i < 5 { 2 } else { a.gesture };
            let mut motion = a.velocity.length().min(1.);
            let mut yaw = a.yaw;
            let mut buddy = a.buddy;
            let mut position = vec3(p.x, 0., p.y);
            if let (Some(first), Some(second)) = (control.focus, control.duo) {
                if i != first && i != second {
                    continue;
                }
                let left = i == first;
                position = vec3(if left { -1.01 } else { 1.01 }, 0., 0.);
                yaw = if left { 0.48 } else { -0.48 };
                gesture = control.kind;
                buddy = Some(if left { second } else { first });
                motion = 0.;
            } else if let Some(index) = control.focus {
                let delta = p - self.walkers[index].pos;
                if focused && !control.follow {
                    let ease = ease(self.transition);
                    yaw *= 1. - ease;
                    motion *= 1. - ease;
                    gesture = 0;
                    buddy = None;
                } else if !focused
                    && self.transition > 0.46
                    && (if control.follow {
                        delta.x.abs() < 1.74 && delta.y > 0. && delta.y * w.pitch.sin() < 3.25
                    } else {
                        delta.y > -0.5 || (delta.x.abs() < 1.75 && delta.y * w.pitch.sin() > -2.95)
                    })
                {
                    // Keep the focus clear and don't draw a second billboard
                    // in front of the full 3D subject.
                    continue;
                }
            }
            let phase = self.age * 6.75 + a.beat;
            let pulse = phase.sin();
            let wave = match gesture {
                1 => 0.64 + 0.36 * (phase * 1.68).sin(),
                2 => 0.45 + 0.45 * pulse,
                3 => 0.28 + 0.12 * pulse.abs(),
                4 => (phase * 0.54).sin().max(0.) * 0.45,
                5 => pulse.max(0.),
                _ => 0.,
            };
            w.actors.push(Actor {
                index: i,
                id: self.ids[i].id,
                position,
                yaw,
                stride: pulse * motion,
                motion,
                wave,
                gesture,
                pulse,
                buddy,
            });
        }
    }

    /// Called by the GL owner. Scene changes and pauses never cause an
    /// unbounded catch-up burst, even if an old elapsed clock is resumed.
    pub fn frame(&mut self, cfg: &Value, w: i32, h: i32, elapsed: f32) -> &World {
        self.load(cfg);
        self.width = w.max(1);
        self.height = h.max(1);
        let c = &cfg["crowd"];
        let live = c["live"] != false;
        let time = if elapsed.is_finite() {
            elapsed.max(0.)
        } else {
            0.
        };
        let dt = self
            .elapsed
            .map(|last| {
                if last > time {
                    0.
                } else {
                    (time - last).min(0.25)
                }
            })
            .unwrap_or_default();
        self.elapsed = Some(time);
        let focus = self.index(&c["focus"]);
        let controls = Controls {
            focus,
            follow: c["follow"] == true,
            tour: c["tour"] == true && live,
            fountain: c["fountain"] == true,
            zoom: number(&c["zoom"], 1.).clamp(0.8, 20.),
            pan: vec2(number(&c["pan"][0], 0.), number(&c["pan"][1], 0.)).clamp_length_max(1.),
            duo: self
                .index(&c["duo"])
                .filter(|id| focus.is_some() && focus != Some(*id)),
            kind: usize_of(&c["gesture"]).unwrap_or(1).min(5) as u8,
            seq: usize_of(&c["seq"]).unwrap_or(0),
        };
        let n = self.walkers.len();
        if live {
            self.age += dt
        }
        if !live || focus.is_some() || controls.tour || controls.fountain {
            self.incoming = false
        }
        if self.incoming {
            let duration = (n as f32 * 0.021 + 0.9).min(7.);
            self.count = (5 + (ease(self.age / duration) * (n - 5) as f32).round() as usize).min(n);
            self.incoming = self.count < n;
        } else {
            self.count = n
        }
        let step = if cfg["saving"] == true {
            1. / 5.
        } else if cfg["quality"] == 0 {
            1. / 7.
        } else {
            1. / 10.
        };
        if live && controls.duo.is_none() {
            self.debt += dt;
            while self.debt >= step {
                self.debt -= step;
                self.step(step, focus.filter(|_| !controls.follow));
            }
        }
        let mix = (self.debt / step).clamp(0., 1.);
        self.camera(
            controls,
            dt,
            c["motion"] != false,
            c["blur"] != false && cfg["saving"] != true,
        );
        self.build_actors(controls, mix, live, c["festival"] == true);
        &self.world
    }

    /// The same matrix as the renderer, with a larger hit area for distant
    /// residents. Prefer the actual body, then the nearest small silhouette.
    pub fn hit(&self, x: f32, y: f32) -> Option<usize> {
        if !(0.0..=1.0).contains(&x) || !(0.0..=1.0).contains(&y) {
            return None;
        }
        let vp = self.world.vp(self.width, self.height);
        let dims = vec2(self.width as f32, self.height as f32);
        let point = vec2(x, y) * dims;
        let mut nearest = None;
        let mut best = 1.0;
        for a in self.world.actors.iter().rev() {
            let clip = vp.transform_point3(a.position + Vec3::Y * STATURE * 0.55);
            if clip.x.abs() > 1.1 || clip.y.abs() > 1.1 {
                continue;
            }
            let center = vec2(clip.x + 1., 1. - clip.y) * 0.5 * dims;
            let unit = dims.y / self.world.height * STATURE;
            let minimum = (dims.min_element() * 0.027).clamp(9., 26.);
            let extent = vec2((unit * 0.34).max(minimum), (unit * 0.54).max(minimum));
            let scaled = (point - center) / extent;
            let score = scaled.length_squared();
            if score < best {
                best = score;
                nearest = Some(a.id);
            }
        }
        nearest
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn scene(n: usize) -> Value {
        let people=(0..n).map(|id|json!({"id":10+id,"avatar":{"hair":id%130,"stats":{"trait0":id%100,"trait1":60}}})).collect::<Vec<_>>();
        json!({"crowd":{"people":people,"cache":185,"live":true},"quality":2})
    }

    #[test]
    fn five_hundred_residents_walk_and_socialize_within_camera() {
        let mut cfg = scene(504);
        cfg["crowd"]["arrive"] = json!(true);
        let mut plaza = Crowd::default();
        let initial = plaza.frame(&cfg, 800, 540, 0.);
        assert_eq!(initial.actors.len(), 5);
        let mut height = initial.height;
        for i in 1..=140 {
            let world = plaza.frame(&cfg, 800, 540, i as f32 / 20.);
            assert!(world.height >= height - 0.01);
            height = world.height;
        }
        let world = &plaza.world;
        assert_eq!(world.actors.len(), CAPACITY);
        assert!(world.actors.iter().filter(|a| a.motion > 0.1).count() > 100);
        assert!(world.actors.iter().filter(|a| a.buddy.is_some()).count() > 30);
        for a in &world.actors {
            assert_eq!(a.id, 10 + a.index);
            assert_eq!(world.people[a.index]["hair"], a.index % 130);
            assert!(a.position.length() <= world.radius);
            let clip = world
                .vp(800, 540)
                .transform_point3(a.position + Vec3::Y * STATURE * 0.55);
            assert!(clip.x.abs() < 1. && clip.y.abs() < 1.);
            assert_eq!(
                plaza.hit((clip.x + 1.) * 0.5, (1. - clip.y) * 0.5),
                Some(a.id)
            );
            if let Some(j) = a.buddy {
                assert_ne!(j, a.index);
                let b = &plaza.walkers[j];
                assert_eq!(b.buddy, Some(a.index));
                assert_eq!(b.gesture, a.gesture);
            }
        }
        assert_eq!(plaza.hit(f32::NAN, 0.), None);
        assert_eq!(plaza.hit(-0.2, 0.), None);
    }

    #[test]
    fn direct_duo_focus_follow_and_back_keep_order_and_cache() {
        let mut cfg = scene(16);
        let mut plaza = Crowd::default();
        let world = plaza.frame(&cfg, 720, 540, 0.);
        let h = world.height;
        let atlas = Arc::clone(&world.people);
        cfg["crowd"]["focus"] = json!(21);
        let zoom = plaza.frame(&cfg, 720, 540, 0.2);
        assert!(zoom.height > 3.7 && zoom.height < h);
        assert!(zoom.blur > 0.9);
        let close = plaza.frame(&cfg, 720, 540, 0.41);
        assert_eq!(close.selected, Some(11));
        assert_eq!(close.blur, 0.);
        assert_eq!(plaza.hit(0.5, 0.5), Some(21));
        cfg["crowd"]["follow"] = json!(true);
        for step in 0..50 {
            plaza.frame(&cfg, 720, 540, 0.5 + step as f32 * 0.1);
        }
        assert!(
            plaza.world.center.distance(
                vec3(plaza.walkers[11].pos.x, 0., plaza.walkers[11].pos.y) + Vec3::Y * 1.2
            ) < 0.01
        );
        cfg["crowd"]["duo"] = json!(15);
        cfg["crowd"]["gesture"] = json!(2);
        let duo = plaza.frame(&cfg, 720, 540, 6.);
        assert_eq!(duo.actors.len(), 2);
        assert!(duo
            .actors
            .iter()
            .all(|a| a.gesture == 2 && (a.id == 15 || a.id == 21)));
        cfg = scene(16);
        plaza.frame(&cfg, 720, 540, 6.25);
        let back = plaza.frame(&cfg, 720, 540, 6.5);
        assert!(Arc::ptr_eq(&back.people, &atlas));
        assert_ne!(back.selected, Some(11));
        assert_eq!(back.actors.len(), 16);
        assert!((h - back.height).abs() < 0.01);
    }

    #[test]
    fn pause_and_battery_saver_bound_work_even_after_sleep() {
        let mut cfg = scene(2);
        let mut plaza = Crowd::default();
        cfg["saving"] = json!(true);
        for i in 0..=50 {
            plaza.frame(&cfg, 600, 500, i as f32 * 0.1);
        }
        let age = plaza.age;
        let point = plaza.world.actors[0].position;
        cfg["crowd"]["live"] = json!(false);
        plaza.frame(&cfg, 600, 500, 700.);
        assert_eq!(plaza.age, age);
        assert_eq!(point, plaza.world.actors[0].position);
        cfg["crowd"]["live"] = json!(true);
        cfg["crowd"]["zoom"] = json!(1.7);
        plaza.frame(&cfg, 600, 500, 3600.);
        assert!(plaza.age - age <= 0.251);
        assert_eq!(plaza.world.blur, 0.);
        let mut spontaneous = false;
        for i in 1..200 {
            let frame = plaza.frame(&cfg, 600, 500, 3600. + i as f32 * 0.1);
            spontaneous |= frame.actors.iter().any(|a| a.buddy.is_some());
        }
        assert!(spontaneous);
    }

    #[test]
    fn cache_tracks_appearance_but_ignores_saved_memories() {
        let mut user = json!({"name":"C","hair":2,"stats":{},"closet":[{"id":2}]});
        let key = publish(&[(22, &user)]);
        user["stats"]["met_4"] = json!(20250101);
        user["name"] = json!("D");
        assert_eq!(publish(&[(22, &user)]), key);
        let roster = Roster::new(&[(22, &user)], key);
        assert!(roster.people[0]["closet"].is_null());
        assert_eq!(roster.people[0]["hair"], 2);
        user["hair"] = json!(3);
        assert_ne!(publish(&[(22, &user)]), key);
        let mut same = scene(30);
        let mut plaza = Crowd::default();
        same["crowd"]["live"] = json!(false);
        let world = plaza.frame(&same, 720, 540, 11.);
        assert!(world.actors.iter().all(|a| a.motion == 0.));
    }

    #[test]
    #[ignore = "benchmark CPU hors rendu GL, exécuter avec --release --ignored --nocapture"]
    fn measure_simulation() {
        let mut cfg = scene(500);
        for saving in [false, true] {
            let mut plaza = Crowd::default();
            cfg["saving"] = json!(saving);
            plaza.frame(&cfg, 800, 540, 0.);
            let start = std::time::Instant::now();
            let fps = if saving { 8 } else { 18 };
            let frames = fps * 120;
            for k in 1..=frames {
                let world = plaza.frame(&cfg, 800, 540, k as f32 / fps as f32);
                std::hint::black_box(world);
            }
            let us = start.elapsed().as_micros() as f64;
            eprintln!(
                "saving={saving} frames={frames} simulation {:.1} µs/image, {:.2} ms CPU/s simulée",
                us / frames as f64,
                us / 120000.
            );
        }
    }
}
