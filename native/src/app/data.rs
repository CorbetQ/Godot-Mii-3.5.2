//! Stable CharInfo fields and Plaza 2.x catalogue IDs. Order is part of the save format.
use serde_json::{json, Value};
pub const ARCADE_NAMES: [&str; 6] = [
    "Qui est-ce ?",
    "Mémoire express",
    "Course des bulles",
    "Guess the Meme",
    "Écho musical",
    "Pile au centre",
];
pub const KEYS: [&str; 43] = [
    "face",
    "skin",
    "lines",
    "makeup",
    "hair",
    "hair_color",
    "flip",
    "eye",
    "iris",
    "eye_size",
    "eye_tall",
    "eye_rot",
    "eye_gap",
    "eye_y",
    "brow",
    "brow_color",
    "brow_size",
    "brow_tall",
    "brow_rot",
    "brow_gap",
    "brow_y",
    "nose",
    "nose_size",
    "nose_y",
    "mouth",
    "lip",
    "mouth_size",
    "mouth_tall",
    "mouth_y",
    "beard_color",
    "beard",
    "stache",
    "stache_size",
    "stache_y",
    "glasses",
    "frame",
    "glass_size",
    "glass_y",
    "mole",
    "mole_size",
    "mole_x",
    "mole_y",
    "snout",
];
pub const MAX_VALUES: [u8; 43] = [
    11, 9, 11, 11, 131, 99, 1, 79, 99, 8, 6, 7, 12, 18, 27, 99, 8, 6, 11, 12, 18, 17, 8, 18, 51,
    99, 8, 6, 18, 99, 5, 5, 8, 18, 19, 99, 7, 20, 1, 8, 16, 30, 255,
];
pub const DEFAULTS: [u8; 43] = [
    0, 0, 0, 0, 1, 1, 0, 0, 0, 4, 3, 4, 2, 12, 0, 1, 4, 3, 6, 2, 10, 0, 4, 9, 0, 0, 4, 3, 13, 1, 0,
    0, 4, 10, 0, 0, 4, 10, 0, 4, 2, 20, 0,
];
pub const SKIN: [&str; 10] = [
    "ffd3ad", "ffb66b", "de7942", "ffaa8c", "ad5129", "632c18", "ffbea5", "ffc58f", "8c3c23",
    "3c2d23",
];
pub const COMMON: [&str; 100] = [
    "2d2828", "402010", "5c180a", "7c3a14", "787880", "4e3e10", "885818", "d0a04a", "000000",
    "6c7070", "663c2c", "605e30", "4654a8", "387058", "603810", "a81008", "203068", "a86000",
    "787068", "d85208", "f00c08", "f54848", "f09a74", "8c5040", "842626", "ff7366", "ffa6a6",
    "ffc0ba", "732e3b", "991f3d", "8a173e", "b53e42", "c71e56", "b05381", "c7546e", "fa7597",
    "fcacc9", "ffc9d8", "311c40", "37283d", "4c184d", "6f42b3", "855cb8", "c083cc", "a893c9",
    "c5ace6", "eebefa", "d2c5ed", "191f40", "123f66", "2a82d4", "57b4f2", "7ac5de", "89a6fa",
    "84bdfa", "a1e3ff", "0b2e36", "013d3b", "0d4f59", "236663", "307e8c", "4faeb0", "7ac49e",
    "7fd4c0", "87e5b6", "0a4a35", "437a00", "027562", "369970", "4bad1a", "92bf0a", "63c788",
    "9ee042", "96de7e", "bbf2aa", "99932b", "a69563", "ccc039", "ccb987", "d9cc82", "d5d96f",
    "d5e683", "d8fa9d", "7d4500", "e6bb7a", "fee24a", "fade82", "f7ea9c", "faf89b", "a64d1e",
    "ff960d", "d19b69", "ffb266", "ffc28c", "e5cfb1", "414141", "9b9b9b", "bebebe", "dcd7cd",
    "ffffff",
];
pub const FAVORITE: [&str; 12] = [
    "d21e14", "ff6e19", "ffd820", "78d220", "007830", "0a48b4", "3caade", "f55a7d", "7328ad",
    "483818", "e0e0e0", "181814",
];
pub const EYE_ZERO: [u8; 80] = [
    3, 4, 4, 4, 3, 4, 4, 4, 3, 4, 4, 4, 4, 3, 3, 4, 4, 4, 3, 3, 4, 3, 4, 3, 3, 4, 3, 4, 4, 3, 4, 4,
    4, 3, 3, 3, 4, 4, 3, 3, 3, 4, 4, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 3, 4, 4, 3, 4, 4, 4, 4,
    4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4,
];
pub const BROW_ZERO: [u8; 28] = [
    6, 6, 5, 7, 6, 7, 6, 7, 4, 7, 6, 8, 5, 5, 6, 6, 7, 7, 6, 6, 5, 6, 7, 5, 6, 6, 6, 6,
];
pub const POSES: [&str; 4] = ["Debout", "Coucou", "Victoire", "Danse"];
pub const MOODS: [&str; 5] = ["Sourire", "Joie", "Surprise", "Sérieux", "Clin d’œil"];
pub const PERSONALITIES: [&str; 6] = [
    "Rêveur",
    "Énergique",
    "Curieux",
    "Sociable",
    "Calme",
    "Farceur",
];
pub const TOPS: [&str; 12] = [
    "Pull",
    "Marinière",
    "Polo",
    "Cœur",
    "Veste",
    "T-shirt",
    "Hoodie",
    "Salopette",
    "Blazer",
    "Rugby",
    "Doudoune",
    "Kimono",
];
pub const BOTTOMS: [&str; 12] = [
    "Pantalon",
    "Short",
    "Jupe",
    "Jogging",
    "Bermuda",
    "Jupe plissée",
    "Cargo",
    "Évasé",
    "Jupe longue",
    "Athlétisme",
    "Legging",
    "Revers",
];
pub const SHOES: [&str; 12] = [
    "Ville",
    "Baskets",
    "Bottes",
    "Tennis",
    "Bottines",
    "Sport",
    "Mocassins",
    "Skate",
    "Randonnée",
    "Ballerines",
    "Pluie",
    "Running",
];
pub const HATS: [&str; 17] = [
    "Sans",
    "Canotier",
    "Béret",
    "Ourson",
    "Félin",
    "Aviateur",
    "Bob",
    "Ruban",
    "Couronne",
    "Fleurs",
    "Lapin",
    "Magicien",
    "Boucles",
    "Casque",
    "Barrette",
    "Casquette",
    "Bonnet",
];
pub const NECK: [&str; 8] = [
    "Sans", "Écharpe", "Bijou", "Nœud", "Photo", "Casque", "Cravate", "Marin",
];
pub const BAGS: [&str; 8] = [
    "Sans",
    "À dos",
    "Sacoche",
    "Papillon",
    "Plumes",
    "Rando",
    "Abeille",
    "Réacteur",
];
pub const ISLAND_TOPS: [&str; 24] = [
    "Manches longues",
    "T-shirt",
    "Débardeur",
    "Pull ajusté",
    "T-shirt ajusté",
    "Marcel",
    "Chemise",
    "Bouffante",
    "Chemisier",
    "Chemise cintrée",
    "Ballon",
    "Sans manches",
    "Manteau",
    "Veste",
    "Trapèze",
    "Bretelles",
    "Tunique",
    "Chasuble",
    "Robe droite",
    "Robe légère",
    "Robe longue",
    "Combinaison",
    "Salopette",
    "Bleu de travail",
];
pub const ISLAND_BOTTOMS: [&str; 5] = ["Pantalon", "Large", "Jupe droite", "Mini", "Jupe longue"];
pub const ISLAND_SHOES: [&str; 11] = [
    "Classiques",
    "Baskets",
    "Montantes",
    "Skate",
    "Mocassins",
    "Mules",
    "Pointues",
    "Escarpins",
    "Sandales",
    "Bottines",
    "Bottes",
];
pub const ISLAND_SUITS: [&str; 8] = [
    "Justaucorps",
    "Cube",
    "Mascotte",
    "Tasse",
    "Cylindre",
    "Monstre",
    "Ballon",
    "Sport",
];
pub const EXTRA: &[(&str, u8, u8)] = &[
    ("hide_lipstick", 0, 1),
    ("saved_cut", 0, 245),
    ("island_hair", 0, 116),
    ("legacy_hair", 0, 129),
    ("island_front", 0, 83),
    ("island_back", 0, 58),
    ("hair_pin", 0, 12),
    ("hair_part", 0, 25),
    ("fringe", 0, 5),
    ("back_hair", 0, 5),
    ("hair_tone", 0, 5),
    ("tips", 35, 99),
    ("ears", 0, 5),
    ("island_beard", 0, 13),
    ("glasses3d", 0, 19),
    ("glass_tint", 0, 3),
    ("island_face", 0, 16),
    ("island_nose", 0, 31),
    ("island_eye", 0, 80),
    ("island_brow", 0, 42),
    ("island_mouth", 0, 63),
    ("island_stache", 0, 15),
    ("wrinkle_up", 0, 8),
    ("wrinkle_low", 0, 14),
    ("stubble3d", 0, 14),
    ("blush3d", 0, 10),
    ("lash", 0, 6),
    ("lid", 0, 4),
    ("sparkle", 0, 9),
    ("hide_eyeshadow", 0, 1),
    ("eyeshadow", 100, 100),
];
pub const GARMENTS: &[(&str, u16)] = &[
    ("hat_size", 40),
    ("hat_lift", 50),
    ("hat_depth", 40),
    ("island_top", 24),
    ("island_bottom", 5),
    ("island_shoes", 11),
    ("island_suit", 8),
    ("island_print", 17),
    ("layer", 2),
    ("neck", 7),
    ("bag", 7),
    ("hat", 11),
    ("weave", 3),
    ("lift", 2),
    ("anchor", 2),
    ("size3d", 150),
    ("rise3d", 100),
    ("depth3d", 100),
    ("turn3d", 360),
    ("collar", 2),
    ("sleeve", 2),
    ("cut", 11),
    ("shoe", 11),
];
pub fn outfit() -> Value {
    json!({"hat_size":20,"hat_lift":25,"hat_depth":20,"hat_edge_dye":"","island_top":0,"island_bottom":0,"island_shoes":0,"island_suit":0,"island_print":0,"hat_dye":"","neck_dye":"","bag_dye":"","edge_dye":"","model":"","anchor":0,"size3d":75,"rise3d":50,"depth3d":50,"turn3d":180,"layer":0,"neck":0,"bag":0,"hat":0,"weave":0,"lift":0,"outer":"36539e","lace":"","sole":"","collar":0,"sleeve":0,"cut":0,"shoe":0,"top":"","trim":"ffffff","pants":"414959","feet":"2a3446","ink1":"ffffff","ink2":"ffcd39","ink3":"f04b59","ink4":"243458","art":""})
}
pub fn options() -> Value {
    json!({"console":0,"crowd_limit":500,"theme":0,"limit":1,"haptic":1,"collapse":false,"rotate":false,"adaptive":true,"effects":true,"disk":true,"occlusion":true,"smooth":true,"weather":0,"clock":0,"contrast":false,"reading":false,"dark":false,"motion":true,"music":true,"sounds":true,"quality":1,"accent":"e41c36","share_music":true,"editor_music":true,"music_level":80,"sounds_level":80,"live":false,"blur":true,"photo_size":1080,"timer":false})
}
pub const LOOKS: &[(&str, [u8; 3], [&str; 4], Option<([u8; 3], [&str; 2])>)] = &[
    (
        "Océan",
        [1, 1, 1],
        ["147bd4", "fffaf0", "273f67", "f1f5ff"],
        None,
    ),
    (
        "Campus",
        [4, 0, 3],
        ["ed535b", "ffe8c9", "273248", "d8444d"],
        None,
    ),
    (
        "Sakura",
        [2, 5, 4],
        ["fff5f6", "df609a", "df609a", "5b364b"],
        None,
    ),
    (
        "Pistache",
        [5, 3, 5],
        ["9ad741", "fff9ea", "234d57", "7dbb35"],
        None,
    ),
    (
        "Caramel",
        [0, 4, 2],
        ["ffb745", "9c5326", "6f4531", "a05736"],
        None,
    ),
    (
        "Bonbon",
        [3, 2, 1],
        ["936ae2", "ffda65", "5344ab", "ffd651"],
        None,
    ),
    (
        "Lagune",
        [6, 6, 7],
        ["16b7ad", "f3ffe5", "324956", "177887"],
        None,
    ),
    (
        "Atelier",
        [7, 11, 6],
        ["ffc960", "416ba0", "416ba0", "87472e"],
        None,
    ),
    (
        "Gala",
        [8, 7, 9],
        ["352954", "f2c567", "352954", "242338"],
        None,
    ),
    (
        "Derby",
        [9, 9, 11],
        ["3350a5", "fffff0", "d64355", "1b2941"],
        None,
    ),
    (
        "Neige",
        [10, 10, 8],
        ["db4763", "fff4df", "302d50", "904c31"],
        None,
    ),
    (
        "Kyoto",
        [11, 8, 9],
        ["f8b4cf", "b33464", "b33464", "542446"],
        None,
    ),
    (
        "Érable",
        [6, 11, 8],
        ["e0622d", "f6dfc4", "34495e", "75432d"],
        None,
    ),
    (
        "Bruine",
        [10, 1, 10],
        ["ffcb20", "ffffed", "3576af", "ef5750"],
        None,
    ),
    (
        "Matcha",
        [11, 7, 6],
        ["7eb685", "224a50", "f6eed5", "224a50"],
        None,
    ),
    (
        "Pop",
        [9, 5, 7],
        ["5441aa", "ffbf28", "f06186", "5441aa"],
        None,
    ),
    (
        "Minuit",
        [8, 0, 0],
        ["173357", "ecf4fd", "172339", "172339"],
        None,
    ),
    (
        "Verger",
        [7, 4, 10],
        ["fff0de", "84b442", "84b442", "ffc32c"],
        None,
    ),
    (
        "Aurore",
        [0, 5, 9],
        ["e2c6ff", "fff5d5", "7151a6", "fff6d8"],
        Some(([8, 0, 3], ["edaf45", "9077eb"])),
    ),
    (
        "Reportage",
        [1, 6, 8],
        ["f9edda", "213352", "384a47", "825236"],
        Some(([6, 4, 5], ["ffa925", "407873"])),
    ),
    (
        "Orbite",
        [10, 3, 11],
        ["e0ebf9", "ff9c32", "253e65", "45618e"],
        Some(([5, 0, 7], ["784833", "2979be"])),
    ),
    (
        "Clochette",
        [5, 2, 4],
        ["ffe9ca", "f8fff8", "3c8273", "f28ca4"],
        Some(([9, 7, 4], ["ff809e", "fcf5e1"])),
    ),
    (
        "Félin",
        [6, 1, 1],
        ["ec7892", "ffe4e6", "3c3051", "88497e"],
        Some(([4, 5, 0], ["462960", "86549c"])),
    ),
    (
        "Prestige",
        [8, 0, 0],
        ["273453", "c62947", "1e2644", "151d37"],
        Some(([11, 3, 0], ["212442", "402551"])),
    ),
];
pub const PATTERNS:&[(&str,&str)]=&[
("Cœur","000000000000000000000000000000000000000110011000001331133100001313333100001333333100000133331000000013310000000001100000000000000000000000000000"),
("Étoile","000000000000000000000000000001100000000001100000000012210000001122221100000122221000000012210000000121121000001100001100000000000000000000000000"),
("Fleur","000000000000000000000000000003300000000033330000000302203000003332233300003333333300000304403000000004400000000044400000000000000000000000000000"),
("Éclair","000000000000000000000000000000222000000002220000000022200000000222222000000002220000000022200000000022000000000220000000000000000000000000000000"),
("Chat","000000000000000000000000004000000400004400004400004444444400004144441400004443344400000414414000000041140000000000000000000000000000000000000000"),
("Vagues","000000000000000000000000000000000000000011001100000111111100001100110000000044004400000444444400004400440000000000000000000000000000000000000000"),
];
pub const HAIR_PINS: [u16; 25] = [
    510, 30, 30, 8190, 8190, 8190, 30, 480, 30, 30, 30, 30, 30, 510, 8190, 8190, 510, 7710, 480,
    480, 510, 510, 8190, 30, 30,
];
pub const LEGACY_CUTS: [u8; 129] = [
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25,
    26, 27, 28, 29, 31, 32, 33, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51,
    52, 53, 54, 55, 56, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76,
    77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99,
    100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118,
    119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131,
];
use base64::{engine::general_purpose::STANDARD, Engine as _};
pub const TINTS: &[&str] = &[
    "skin",
    "hair_color",
    "brow_color",
    "iris",
    "eyeshadow",
    "lip",
    "beard_color",
    "frame",
    "color",
    "tips",
];
pub const SCALARS: &[(&str, u8)] = &[
    ("height", 127),
    ("weight", 127),
    ("color", 11),
    ("mood", 4),
    ("pose", 3),
    ("personality", 5),
    ("shirt", 11),
    ("accessory", 5),
];

pub fn integer(v: &Value) -> Option<i64> {
    v.as_i64().or_else(|| {
        v.as_f64()
            .filter(|n| n.fract() == 0.0 && n.abs() < 9_007_199_254_740_992.)
            .map(|n| n as i64)
    })
}
pub fn num(v: &Value) -> i64 {
    integer(v).unwrap_or_default()
}
pub fn text(v: &Value) -> &str {
    v.as_str().unwrap_or("")
}
pub fn hex(s: &str) -> bool {
    s.len() == 6 && s.bytes().all(|c| c.is_ascii_hexdigit())
}
pub fn limit(k: &str) -> Option<i64> {
    if let Some(sub) = k.strip_prefix("outfit.") {
        return GARMENTS.iter().find(|p| p.0 == sub).map(|p| p.1 as i64);
    }
    KEYS.iter()
        .position(|name| *name == k)
        .map(|i| MAX_VALUES[i] as i64)
        .or_else(|| SCALARS.iter().find(|p| p.0 == k).map(|p| p.1 as i64))
        .or_else(|| EXTRA.iter().find(|p| p.0 == k).map(|p| p.2 as i64))
}

pub fn fresh(i: usize) -> Value {
    let i = i % 8;
    let mut d = json!({"name":(["Léo","Zoé","Sacha","Maya","Noé","Lina","Tom","Aya"][i]),
      "nick":"","birthday":"","mood":0,"pose":0,"shirt":0,"accessory":0,"personality":i%6,
      "height":64,"weight":64,"custom":{},"raw":"","outfit":outfit()});
    for (k, v) in KEYS.iter().zip(DEFAULTS) {
        d[*k] = json!(v);
    }
    for &(k, v, _) in EXTRA {
        d[k] = json!(v);
    }
    for (k, a) in [
        ("color", [5, 7, 3, 1, 8, 0, 4, 2]),
        ("hair", [1, 2, 4, 5, 3, 7, 6, 9]),
        ("hair_color", [1, 3, 8, 0, 7, 6, 5, 1]),
        ("skin", [0, 6, 2, 3, 0, 1, 6, 2]),
        ("eye", [0, 0, 0, 2, 1, 5, 0, 0]),
        ("glasses", [0, 0, 1, 0, 0, 0, 0, 0]),
        ("pose", [0, 0, 0, 0, 0, 1, 0, 0]),
        ("mood", [0, 1, 0, 0, 1, 0, 0, 0]),
    ] {
        d[k] = json!(a[i]);
    }
    for (k, n) in [
        ("iris", 8),
        ("lip", 1),
        ("brow_size", 3),
        ("brow_tall", 1),
        ("eye_size", 3),
        ("mouth_size", 3),
    ] {
        d[k] = json!(n);
    }
    d
}

// Same eight starter portraits as in 2.x. Never apply presets to a saved Mii.
pub fn starter(i: usize) -> Value {
    let i = i % 8;
    let mut d = fresh([1, 6, 4, 2, 0, 5, 3, 7][i]);
    for (k, a) in [
        ("face", [9, 1, 7, 1, 1, 9, 4, 7]),
        ("hair", [78, 76, 51, 72, 62, 85, 29, 96]),
        ("hair_color", [3, 8, 7, 1, 1, 6, 3, 0]),
        ("skin", [0, 4, 0, 6, 0, 3, 7, 4]),
        ("color", [7, 1, 8, 3, 5, 4, 0, 2]),
        ("eye", [25, 32, 18, 60, 2, 34, 32, 25]),
        ("iris", [1, 0, 48, 1, 0, 10, 1, 0]),
        ("eye_tall", [3, 3, 3, 4, 3, 4, 3, 3]),
        ("eye_y", [13, 12, 13, 13, 13, 13, 13, 12]),
        ("brow", [7, 17, 7, 7, 17, 7, 7, 7]),
        ("brow_size", [3, 3, 3, 2, 3, 3, 2, 3]),
        ("brow_color", [3, 0, 6, 1, 1, 5, 3, 0]),
        ("brow_y", [11, 11, 9, 11, 11, 11, 11, 11]),
        ("nose", [1, 1, 1, 0, 1, 1, 0, 1]),
        ("nose_size", [1, 2, 1, 1, 1, 1, 1, 2]),
        ("mouth", [19, 22, 19, 19, 19, 22, 5, 19]),
        ("mouth_tall", [3, 2, 2, 3, 3, 3, 4, 3]),
        ("mouth_y", [12, 13, 12, 12, 12, 12, 12, 13]),
    ] {
        d[k] = json!(a[i]);
    }
    for (k, n) in [
        ("brow_tall", 0),
        ("brow_gap", 3),
        ("lip", 0),
        ("pose", 0),
        ("mood", 0),
        ("glasses", 0),
        ("glass_y", 11),
        ("glasses3d", if i == 2 { 12 } else { 0 }),
        ("eye_gap", if i == 2 { 4 } else { 3 }),
        ("eye_size", if i == 2 { 4 } else { 3 }),
    ] {
        d[k] = json!(n);
    }
    d["hide_lipstick"] = json!(1);
    d["hide_eyeshadow"] = json!(1);
    d["eye_rot"] = json!(EYE_ZERO[num(&d["eye"]) as usize]);
    d["brow_rot"] = json!(BROW_ZERO[num(&d["brow"]) as usize]);
    for k in ["face", "eye", "brow", "mouth", "nose"] {
        d[format!("island_{k}")] = json!(num(&d[k]) + 1);
    }
    d["legacy_hair"] = json!(LEGACY_CUTS
        .iter()
        .position(|&n| n == num(&d["hair"]) as u8)
        .map_or(0, |x| x + 1));
    if d["legacy_hair"] == 0 {
        d["island_hair"] = json!(1);
    }
    for k in ["island_top", "island_bottom", "island_shoes"] {
        d["outfit"][k] = json!(1);
    }
    d
}
pub fn merge_defaults(value: &mut Value, defaults: Value) {
    if let (Some(map), Value::Object(defaults)) = (value.as_object_mut(), defaults) {
        for (k, v) in defaults {
            match map.get_mut(&k) {
                None => {
                    map.insert(k, v);
                }
                Some(old) if v.is_object() && old.is_object() => merge_defaults(old, v),
                Some(old) if v.is_number() => {
                    if let Some(n) = integer(old) {
                        *old = json!(n)
                    }
                }
                _ => {}
            }
        }
    }
}
pub fn prepare(input: &Value) -> Value {
    let mut d = if input.is_object() {
        input.clone()
    } else {
        json!({})
    };
    merge_defaults(&mut d, fresh(0));
    d
}
fn number_ok(v: &Value, max: i64) -> bool {
    integer(v).is_some_and(|n| (0..=max).contains(&n))
}
pub fn valid_outfit(v: &Value) -> bool {
    let Some(map) = v.as_object() else {
        return false;
    };
    let defaults = outfit();
    for (k, val) in map {
        if let Some(max) = limit(&format!("outfit.{k}")) {
            if !number_ok(val, max) {
                return false;
            }
        } else {
            let Some(s) = val.as_str() else { return false };
            if !defaults[k].is_string() {
                return false;
            }
            let valid = match k.as_str() {
                "art" => {
                    s.is_empty() || (s.len() == 144 && s.bytes().all(|b| matches!(b, b'0'..=b'4')))
                }
                "model" => {
                    s.is_empty() || (s.len() == 64 && s.bytes().all(|b| b.is_ascii_hexdigit()))
                }
                _ => {
                    hex(s)
                        || (s.is_empty()
                            && (k.ends_with("_dye")
                                || matches!(k.as_str(), "top" | "lace" | "sole")))
                }
            };
            if !valid {
                return false;
            }
        }
    }
    let base = ["island_top", "island_bottom", "island_shoes"];
    !map.iter()
        .any(|(k, x)| k.starts_with("island_") && num(x) > 0)
        || base.iter().all(|&k| num(&v[k]) > 0)
}
pub fn valid_avatar(d: &Value) -> bool {
    if !d.is_object() || text(&d["name"]).trim().is_empty() || text(&d["name"]).chars().count() > 24
    {
        return false;
    }
    if ["nick", "birthday", "raw"]
        .iter()
        .any(|&k| !d[k].as_str().is_some_and(|s| s.chars().count() <= 128))
    {
        return false;
    }
    if !text(&d["raw"]).is_empty()
        && !STANDARD
            .decode(text(&d["raw"]))
            .is_ok_and(|b| b.len() == 88)
    {
        return false;
    }
    if !KEYS
        .iter()
        .zip(MAX_VALUES)
        .all(|(&k, m)| number_ok(&d[k], m.into()))
        || !SCALARS.iter().all(|&(k, m)| number_ok(&d[k], m.into()))
        || !EXTRA
            .iter()
            .all(|&(k, _, m)| d.get(k).is_none_or(|v| number_ok(v, m.into())))
    {
        return false;
    }
    if !d["custom"].as_object().is_some_and(|m| {
        m.iter().all(|(k, v)| {
            let color = text(v).trim_start_matches('#');
            TINTS.contains(&k.as_str())
                && matches!(color.len(), 3 | 4 | 6 | 8)
                && color.bytes().all(|b| b.is_ascii_hexdigit())
        })
    }) {
        return false;
    }
    if d.get("meme_id")
        .is_some_and(|m| !number_ok(m, 40) || num(m) < 1)
    {
        return false;
    }
    d.get("outfit").is_none_or(valid_outfit)
}
fn valid_look(v: &Value) -> bool {
    number_ok(&v["shirt"], 11)
        && valid_outfit(&v["outfit"])
        && hex(text(&v["outfit"]["top"]))
        && v.get("accessory").is_none_or(|a| number_ok(a, 5))
}
pub fn valid_db(d: &Value) -> bool {
    integer(&d["version"]) == Some(1)
        && d["people"]
            .as_array()
            .is_some_and(|p| p.iter().all(valid_avatar))
        && d["scores"]
            .as_object()
            .is_some_and(|m| m.values().all(Value::is_number))
        && number_ok(&d["points"], 1_000_000_000)
        && ["dark", "music", "sounds"]
            .iter()
            .all(|&k| d["settings"][k].is_boolean())
        && number_ok(&d["settings"]["quality"], 2)
        && hex(text(&d["settings"]["accent"]).trim_start_matches('#'))
        && d.get("looks").is_none_or(|v| {
            v.as_array()
                .is_some_and(|a| a.len() <= 12 && a.iter().all(valid_look))
        })
        && d.get("draft").is_none_or(|d| {
            if d["name"].as_str().is_some_and(|n| n.trim().is_empty()) {
                // In 2.x clearing the name autosaved the unfinished draft.
                let mut draft = d.clone();
                draft["name"] = serde_json::json!("Mii");
                return valid_avatar(&draft);
            }
            d.is_null() || d.as_object().is_some_and(|m| m.is_empty()) || valid_avatar(d)
        })
}
