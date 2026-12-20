// Calibrated palettes, neutral rotations and editor grids from the 2.1 data.
// Order matters. See docs/1.3.8 and docs/2.0.3 for provenance.

pub const WII_HAIR: [i32; 72] = [
    33, 40, 51, 44, 39, 70, 45, 49, 59, 56, 68, 31, 32, 47, 37, 48, 66, 52, 58, 50, 55, 64, 60, 62,
    43, 38, 42, 23, 67, 54, 36, 41, 65, 30, 57, 34, 12, 13, 69, 26, 4, 25, 1, 19, 5, 8, 27, 7, 14,
    3, 22, 10, 6, 20, 11, 63, 17, 35, 21, 0, 61, 16, 46, 9, 18, 2, 28, 53, 71, 24, 15, 29,
];
pub const NX_HAIR: [i32; 132] = [
    33, 47, 40, 37, 32, 107, 48, 51, 55, 70, 44, 66, 52, 50, 38, 49, 43, 31, 56, 68, 62, 115, 76,
    119, 64, 81, 116, 121, 22, 58, 60, 87, 125, 117, 73, 75, 42, 89, 57, 54, 80, 34, 23, 86, 88,
    118, 39, 36, 45, 67, 59, 65, 41, 30, 12, 16, 10, 82, 128, 129, 14, 95, 105, 100, 6, 20, 93,
    102, 27, 4, 17, 110, 123, 8, 106, 72, 3, 21, 0, 98, 63, 90, 11, 120, 5, 74, 108, 94, 124, 25,
    99, 69, 35, 13, 122, 113, 53, 24, 85, 83, 71, 131, 96, 101, 29, 7, 15, 112, 79, 1, 109, 127,
    91, 26, 61, 103, 2, 77, 18, 92, 84, 9, 19, 130, 97, 104, 46, 78, 28, 114, 126, 111,
];
pub const EYES: [i32; 60] = [
    2, 4, 0, 8, 39, 17, 1, 26, 16, 15, 27, 20, 33, 11, 19, 32, 9, 12, 23, 34, 21, 25, 40, 35, 5,
    41, 13, 36, 37, 6, 24, 30, 31, 18, 28, 46, 7, 44, 38, 42, 45, 29, 3, 43, 22, 10, 14, 47, 48,
    49, 50, 53, 59, 56, 54, 58, 57, 55, 51, 52,
];
pub const BROWS: [i32; 24] = [
    6, 0, 12, 1, 9, 19, 7, 21, 8, 17, 5, 4, 11, 10, 2, 3, 14, 20, 15, 13, 22, 18, 16, 23,
];
pub const NOSES: [i32; 18] = [1, 10, 2, 3, 6, 0, 5, 4, 8, 9, 7, 11, 13, 14, 12, 17, 16, 15];
pub const WII_MOUTH: [i32; 24] = [
    23, 1, 18, 21, 22, 5, 0, 8, 10, 16, 6, 13, 7, 9, 2, 11, 3, 4, 15, 17, 20, 19, 14, 12,
];
pub const NX_MOUTH: [i32; 36] = [
    23, 1, 19, 21, 22, 5, 0, 8, 10, 16, 6, 13, 7, 9, 2, 17, 3, 4, 15, 11, 20, 18, 14, 12, 27, 30,
    24, 25, 29, 28, 26, 35, 31, 34, 33, 32,
];
pub const NX_GLASSES: [i32; 20] = [
    0, 4, 9, 2, 10, 3, 12, 5, 1, 11, 13, 8, 14, 7, 6, 18, 17, 19, 16, 15,
];
pub const NX_FACE: [i32; 12] = [0, 1, 8, 2, 3, 9, 4, 5, 10, 6, 7, 11];
pub const NX_SKIN: [i32; 10] = [0, 7, 1, 4, 5, 6, 3, 2, 8, 9];
pub const ALL_COLORS: [i32; 100] = [
    2, 24, 10, 23, 15, 20, 21, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41,
    42, 43, 44, 45, 46, 47, 48, 16, 49, 12, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 13, 60, 61, 62,
    63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 5, 11, 75, 76, 77, 78, 79, 80, 81, 82, 14, 83,
    6, 17, 7, 84, 85, 86, 87, 88, 1, 3, 89, 19, 90, 91, 22, 92, 93, 94, 8, 0, 95, 9, 18, 4, 96, 97,
    98, 99,
];
pub const COLORS: [&str; 12] = [
    "Rouge",
    "Orange",
    "Jaune",
    "Vert clair",
    "Vert",
    "Bleu",
    "Bleu clair",
    "Rose",
    "Violet",
    "Marron",
    "Blanc",
    "Noir",
];
pub const STEPS: [&str; 10] = [
    "Profil",
    "Visage",
    "Cheveux",
    "Sourcils",
    "Yeux",
    "Nez",
    "Bouche",
    "Pilosité",
    "Lunettes",
    "Grain de beauté",
];
pub const LIP_MODELS: [i32; 10] = [1, 5, 0, 13, 7, 4, 11, 27, 24, 29];
pub const REVERSIBLE: [i32; 49] = [
    47, 107, 48, 51, 55, 70, 43, 56, 62, 115, 64, 81, 116, 121, 60, 87, 73, 34, 39, 12, 16, 128,
    14, 95, 105, 93, 102, 123, 106, 0, 98, 63, 5, 74, 99, 69, 85, 71, 96, 101, 1, 109, 61, 103, 77,
    84, 19, 46, 78,
];
pub const VER3_MOUTH: [i32; 36] = [
    23, 1, 18, 21, 22, 5, 0, 8, 10, 16, 6, 13, 7, 9, 2, 11, 3, 4, 15, 17, 20, 19, 14, 12, 27, 30,
    24, 25, 29, 28, 26, 35, 31, 34, 33, 32,
];
pub const FIELDS: [(&str, usize, u8, u8); 41] = [
    ("color", 0, 1, 11),
    ("height", 22, 8, 127),
    ("weight", 22, 0, 127),
    ("face", 32, 13, 7),
    ("skin", 32, 10, 5),
    ("texture", 32, 6, 11),
    ("hair", 34, 9, 71),
    ("hair_color", 34, 6, 7),
    ("flip", 34, 5, 1),
    ("brow", 36, 11, 23),
    ("brow_rot", 36, 6, 11),
    ("brow_color", 38, 13, 7),
    ("brow_size", 38, 9, 8),
    ("brow_y", 38, 4, 18),
    ("brow_gap", 38, 0, 12),
    ("eye", 40, 10, 47),
    ("eye_rot", 40, 5, 7),
    ("eye_y", 40, 0, 18),
    ("iris", 42, 13, 5),
    ("eye_size", 42, 9, 7),
    ("eye_gap", 42, 5, 12),
    ("nose", 44, 12, 11),
    ("nose_size", 44, 8, 8),
    ("nose_y", 44, 3, 18),
    ("mouth", 46, 11, 23),
    ("lip", 46, 9, 2),
    ("mouth_size", 46, 5, 8),
    ("mouth_y", 46, 0, 18),
    ("glasses", 48, 12, 8),
    ("frame", 48, 9, 5),
    ("glass_size", 48, 5, 7),
    ("glass_y", 48, 0, 20),
    ("stache", 50, 14, 3),
    ("beard", 50, 12, 3),
    ("beard_color", 50, 9, 7),
    ("stache_size", 50, 5, 8),
    ("stache_y", 50, 0, 16),
    ("mole", 52, 15, 1),
    ("mole_size", 52, 11, 8),
    ("mole_y", 52, 6, 30),
    ("mole_x", 52, 1, 16),
];
pub const TEXTURES: [[i32; 2]; 12] = [
    [0, 0],
    [0, 1],
    [0, 6],
    [0, 9],
    [5, 0],
    [2, 0],
    [3, 0],
    [7, 0],
    [8, 0],
    [0, 10],
    [9, 0],
    [11, 0],
];
pub const SHAPES: &[(&str, &[i32])] = &[
    (
        "eye",
        &[
            48, 3, 7, 7, 13, 27, 37, 7, 48, 24, 7, 45, 7, 7, 47, 9, 44, 42, 26, 34,
        ],
    ),
    ("brow", &[1, 23, 23, 4]),
    (
        "mouth",
        &[13, 34, 34, 10, 24, 13, 10, 34, 0, 34, 6, 13, 20, 34, 17, 11],
    ),
    ("glasses", &[1, 2, 2, 4, 7, 7, 6, 7, 8, 7, 7]),
];
pub const REPLACE: &[(&str, &[i32])] = &[
    ("face", &[0, 1, 0, 6]),
    (
        "hair",
        &[
            6, 71, 22, 5, 68, 17, 11, 56, 11, 13, 6, 54, 9, 6, 67, 5, 65, 35, 0, 1, 2, 4, 5, 6, 7,
            9, 11, 13, 14, 15, 17, 18, 19, 20, 21, 33, 25, 26, 27, 28, 29, 35, 46, 56, 58, 60, 35,
            62, 63, 64, 35, 6, 5, 42, 11, 31, 15, 6, 9, 6,
        ],
    ),
    ("eye", &[40, 40, 24, 42, 44, 27, 40, 17, 15, 34, 38, 40]),
    ("nose", &[11, 1, 1, 11, 9, 11]),
    ("mouth", &[0, 19, 6, 0, 23, 13, 18, 2, 2, 20, 14, 9]),
    ("beard", &[1, 3]),
    ("stache", &[1, 2]),
];

pub const LABELS: [&str; 43] = [
    "Forme du visage",
    "Teint",
    "Rides",
    "Maquillage",
    "Coupe de cheveux",
    "Couleur des cheveux",
    "Coupe inversée",
    "Forme des yeux",
    "Iris",
    "Taille des yeux",
    "Hauteur des yeux",
    "Rotation des yeux",
    "Écart des yeux",
    "Position des yeux",
    "Forme des sourcils",
    "Teinte des sourcils",
    "Taille des sourcils",
    "Hauteur des sourcils",
    "Rotation des sourcils",
    "Écart des sourcils",
    "Position des sourcils",
    "Forme du nez",
    "Taille du nez",
    "Position du nez",
    "Forme de la bouche",
    "Teinte des lèvres",
    "Largeur de la bouche",
    "Hauteur de la bouche",
    "Position de la bouche",
    "Teinte de la barbe",
    "Barbe",
    "Moustache",
    "Taille de la moustache",
    "Position de la moustache",
    "Monture",
    "Couleur des lunettes",
    "Taille des lunettes",
    "Position des lunettes",
    "Grain de beauté",
    "Taille du grain",
    "Position horizontale du grain",
    "Position verticale du grain",
    "Octet de réserve",
];
