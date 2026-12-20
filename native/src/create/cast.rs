//! Original Plaza collection. Permanent numbers are one-based in the save.
use super::*;

pub(super) const TITLES: [&str; 40] = [
    "Wide Putin",
    "Nice",
    "Frappe-moi, je t’empoisonne",
    "Distracted Boyfriend",
    "Drake Hotline Bling",
    "This Is Fine",
    "Woman Yelling at a Cat",
    "Mind Blown",
    "Doge",
    "Stonks",
    "Change My Mind",
    "Two Buttons",
    "Side-Eyeing Chloe",
    "Hide the Pain Harold",
    "Disaster Girl",
    "Salt Bae",
    "Success Kid",
    "Coffin Dance",
    "Pablo Escobar Waiting",
    "Confused Math Lady",
    "Le double qui pointe du doigt",
    "Pop Cat",
    "Keyboard Cat",
    "Is This a Pigeon?",
    "They Don’t Know",
    "Always Has Been",
    "Flex Tape",
    "Here We Go Again",
    "The Dress",
    "C’est pas faux",
    "Le plan en quatre étapes",
    "Roll Safe",
    "T’es pas net, Baptiste",
    "Allô quoi",
    "Les calculs sont pas bons, Kevin",
    "La marmotte qui crie",
    "Ice Bucket Challenge",
    "Sad Keanu",
    "Bongo Cat",
    "Rickroll",
];
pub(super) const CAST: [(&str, i32, &str, i32, i32, usize, &str, usize, usize, i32); 40] = [
    ("Max Large", 62, "6a4530", 0, 1, 16, "1c2945", 0, 0, -2),
    ("Nico", 62, "b05c28", 1, 7, 9, "2869ac", 1, 1, 10),
    ("Toxine", 76, "211728", 3, 9, 6, "7230ac", 2, 2, -11),
    ("Roméo", 62, "522a19", 1, 4, 0, "2089cc", 3, 3, 12),
    ("Tempo", 41, "281d20", 4, 1, 1, "df2839", 4, 4, -14),
    ("Braise", 33, "803c20", 2, 7, 4, "e69b29", 5, 5, 7),
    ("Diva", 78, "bd753a", 0, 9, 15, "242135", 6, 6, -14),
    ("Cosmo", 51, "7c45bb", 3, 7, 10, "7134ca", 7, 7, -5),
    ("Shiba", 96, "e59737", 2, 7, 5, "f59c2b", 3, 8, 16),
    ("Bull", 30, "332221", 0, 4, 16, "162945", 8, 9, 4),
    ("Débat", 49, "63311d", 2, 1, 8, "38527b", 9, 5, 6),
    ("Panique", 57, "fcac35", 0, 7, 6, "1575ac", 10, 10, -10),
    ("Lou", 85, "d49148", 0, 9, 3, "ef8bb9", 11, 3, 14),
    ("Hector", 51, "f4f1de", 0, 4, 1, "e4ecfc", 12, 5, 4),
    ("Étincelle", 78, "813f24", 1, 9, 6, "423246", 13, 3, -12),
    ("Selim", 45, "251613", 3, 1, 3, "fff5e0", 9, 6, 12),
    ("Victor", 62, "915931", 1, 7, 6, "339c94", 2, 11, -7),
    ("Cortège", 76, "15121c", 6, 1, 16, "191824", 1, 7, 3),
    ("Patience", 45, "3a241c", 3, 4, 1, "efe4c9", 14, 12, -6),
    ("Théorème", 85, "72402d", 2, 1, 8, "432451", 11, 10, 9),
    ("Écho", 62, "34152b", 1, 7, 9, "dc2347", 7, 6, 5),
    ("Pop", 53, "f1e2c7", 0, 7, 5, "ab57e5", 7, 7, 13),
    ("Arpège", 28, "dc7735", 2, 4, 1, "ee6239", 1, 13, -12),
    ("Papillon", 49, "312121", 0, 4, 16, "314e72", 3, 6, 16),
    ("Solo", 78, "331f50", 1, 9, 6, "56337b", 14, 12, 8),
    ("Nova", 57, "522f2b", 3, 7, 10, "eaf4fb", 10, 14, -10),
    ("Scotch", 45, "5d3d28", 0, 1, 1, "172734", 4, 6, 11),
    ("Retour", 76, "211825", 6, 1, 3, "f6f7fa", 0, 0, -4),
    ("Azur", 32, "28397a", 0, 9, 15, "5364d6", 11, 8, 9),
    ("Sire", 51, "914321", 1, 4, 11, "9c6131", 3, 8, -11),
    ("Plan B", 62, "c47c4c", 1, 7, 16, "39547b", 9, 6, 8),
    ("Futé", 76, "241815", 4, 1, 1, "253146", 13, 15, -9),
    ("Veilleur", 33, "6a362d", 0, 4, 6, "5d7e9c", 0, 12, 10),
    ("Allô", 85, "bc7544", 2, 9, 2, "ec4282", 6, 10, -14),
    ("Kévin", 62, "622b22", 1, 1, 9, "ef5627", 2, 16, 13),
    ("Alto", 96, "b06536", 3, 7, 10, "dd5633", 7, 7, -16),
    ("Glaçon", 45, "315586", 0, 9, 0, "2584c8", 10, 7, 11),
    ("Mélancolie", 51, "3b241d", 1, 4, 1, "373442", 14, 12, -6),
    ("Bongo", 28, "f6d5aa", 2, 7, 5, "5656ca", 1, 13, 14),
    ("Vinyle", 62, "b94729", 0, 1, 16, "252641", 4, 17, -12),
];
pub(super) const FACES: [[i32; 6]; 15] = [
    [2, 23, 2, 11, 0, 3],
    [60, 22, 3, 10, 0, 4],
    [32, 23, 3, 11, -2, 4],
    [25, 2, 5, 9, 1, 3],
    [18, 22, 3, 10, 0, 4],
    [2, 19, 3, 10, 1, 3],
    [34, 2, 4, 10, -2, 5],
    [32, 2, 5, 9, 0, 5],
    [2, 5, 2, 11, -1, 3],
    [18, 19, 2, 10, -1, 3],
    [25, 2, 5, 9, 2, 4],
    [25, 23, 2, 10, 1, 3],
    [18, 22, 1, 9, 2, 3],
    [32, 19, 1, 10, -1, 3],
    [2, 23, 1, 10, 2, 2],
];
pub(super) const STANCES: [[i32; 6]; 18] = [
    [11, 14, 30, -32, 3, 18],
    [112, 57, 20, -42, 7, 6],
    [60, 108, -34, -9, -8, 9],
    [18, 29, 25, -35, 7, 13],
    [22, 121, -13, 28, 5, 6],
    [20, 30, -65, -59, -6, 0],
    [15, 96, -10, 0, 3, 8],
    [121, 121, 22, 22, 10, 5],
    [67, 71, -29, -29, -4, 7],
    [16, 104, -12, 8, 6, 3],
    [60, 127, -18, 33, -7, 7],
    [113, 24, 17, -24, -10, 12],
    [12, 12, -24, -28, -18, 2],
    [63, 54, -58, -73, -6, 11],
    [88, 10, -30, 18, 8, 10],
    [16, 75, -23, -36, -4, 1],
    [92, 32, 8, 13, -11, 11],
    [44, 90, -39, 8, 7, 16],
];
const CLUES: [&str; 40] = [
    "Un couloir bien trop étroit",
    "Un clic et tout s’emboîte",
    "Une menace pour le moins étrange",
    "Un passant se retourne",
    "Un non, puis un grand oui",
    "Un café au milieu des flammes",
    "Une dispute autour d’une assiette",
    "Une révélation cosmique",
    "Très surprise. Beaucoup incroyable.",
    "La courbe ne cesse de monter",
    "Un débat derrière une table",
    "Choisir entre deux boutons",
    "Ce regard dans la voiture",
    "La douleur derrière le sourire",
    "La maison brûle derrière elle",
    "Une pincée très théâtrale",
    "Le poing serré dans le sable",
    "Des funérailles en rythme",
    "Longue attente solitaire",
    "Des formules plein la tête",
    "Deux exemplaires et deux suspects",
    "Ouvre et ferme la bouche",
    "Un concert sur les touches",
    "Un étrange oiseau",
    "Dans un coin de la fête",
    "En orbite, une vérité se dévoile",
    "La fuite est colmatée",
    "Encore une fois dans la rue",
    "Bleu et noir ou blanc et or",
    "Un mot que je ne connais pas",
    "Quatre cases pour un échec",
    "Un doigt sur la tempe",
    "Un petit feu dans la chambre",
    "Un téléphone et du shampooing",
    "La somme ne tombe pas juste",
    "Un cri dans la montagne",
    "De l’eau glacée sur la tête",
    "Seul avec un sandwich",
    "Une paire de tambours",
    "Le lien cachait une chanson",
];
pub(super) fn avatar(id: usize) -> Value {
    let (name, hair, dye, skin, face, look, color, expr, _, _) = CAST[id];
    let [eye, mouth, tall, y, rot, size] = FACES[expr];
    let eye = if id == 9 { 2 } else { eye };
    let brow = if matches!(face, 7 | 9) { 7 } else { 17 };
    let (_, [shirt, cut, shoe], [_, trim, pants, feet], _) = app::data::LOOKS[look];
    let mut d = app::fresh(0);
    for (key, n) in [
        ("hair", hair),
        ("skin", skin),
        ("face", face),
        ("shirt", shirt.into()),
        ("eye", eye),
        ("eye_rot", app::data::EYE_ZERO[eye as usize].into()),
        ("eye_tall", tall),
        ("eye_y", 13),
        ("eye_gap", if id == 12 { 4 } else { 3 }),
        ("brow", brow),
        (
            "brow_rot",
            (app::data::BROW_ZERO[brow as usize] as i32 + rot).clamp(0, 11),
        ),
        ("brow_gap", 3),
        ("brow_y", y),
        ("brow_tall", 0),
        ("nose", 1),
        ("nose_size", 1),
        ("mouth", mouth),
        ("mouth_size", size),
        ("mouth_y", if id == 12 { 12 } else { 13 }),
        ("mouth_tall", if matches!(expr, 6 | 7 | 10) { 5 } else { 2 }),
        ("lip", 0),
        ("glass_y", 11),
        ("iris", [0, 1, 10, 48][id % 4]),
        ("mood", if matches!(id, 1 | 39) { 4 } else { 0 }),
        (
            "beard",
            match id {
                13 => 5,
                4 | 15 | 29 | 37 => 4,
                _ => 0,
            },
        ),
        (
            "accessory",
            match id {
                8 | 21 | 22 | 35 | 38 => 2,
                6 | 33 => 1,
                _ => 0,
            },
        ),
        ("stache", if matches!(id, 18 | 29) { 2 } else { 0 }),
        ("weight", if id == 0 { 106 } else { 64 }),
        (
            "glasses",
            match id {
                15 | 17 => 2,
                10 | 19 | 23 | 30 => 1,
                _ => 0,
            },
        ),
    ] {
        d[key] = json!(n);
    }
    d["name"] = json!(name);
    d["meme_id"] = json!(id + 1);
    d["custom"] =
        json!({"hair_color":dye,"brow_color":dye,"beard_color":dye,"color":color,"frame":"21182b"});
    for (k, c) in [
        ("top", color),
        ("trim", trim),
        ("pants", pants),
        ("feet", feet),
    ] {
        d["outfit"][k] = json!(c);
    }
    d["outfit"]["cut"] = json!(cut);
    d["outfit"]["shoe"] = json!(shoe);
    d["group"] = json!("Mèmes");
    d["trash"] = json!(false);
    d["fav"] = json!(false);
    d["stats"] = json!({});
    d
}
pub(super) fn tableau(id: usize) -> Value {
    let mut d = avatar(id);
    let stance = STANCES[CAST[id].8];
    let mut v = pose::REST;
    v[0] = stance[0];
    v[1] = stance[1];
    v[15] = -stance[2];
    v[16] = -stance[3];
    v[4] = CAST[id].9;
    v[13] = stance[4];
    v[17] = stance[5];
    v[18] = -stance[5];
    if matches!(id, 15 | 26 | 31) {
        v[1] = 106;
        v[33] = 98;
    }
    d["channels"] = json!(v.as_slice());
    let extras: &[usize] = match id {
        2 => &[34],
        3 => &[12, 14],
        4 => &[4],
        6 => &[12],
        17 => &[17, 17, 17],
        20 => &[20],
        24 => &[1, 32],
        25 => &[27],
        28 => &[33],
        _ => &[],
    };
    if !extras.is_empty() {
        d["guests"] = json!(extras.iter().map(|&m| avatar(m)).collect::<Vec<_>>());
    }
    let col = id % 4;
    let row = (id % 20) / 4;
    let x = [0, 350, 701, 1051, 1402];
    let y = [[0, 229, 445, 657, 889, 1122], [0, 224, 447, 672, 897, 1122]][id / 20];
    json!({"avatar":d,"height":234,"light":"day","background":if id<20{"art/meme_a.png"}else{"art/meme_b.png"},
        "crop":[x[col]+2,y[row]+2,x[col+1]-x[col]-4,y[row+1]-y[row]-4],"backdrop":true,
        "caption":CLUES[id]})
}
pub(super) fn award(s: &mut Value, id: usize) -> &'static str {
    if people(s)
        .iter()
        .any(|a| active(a) && idx(&a["meme_id"]) == id + 1)
    {
        return "Déjà obtenu";
    }
    if let Some(i) = people(s).iter().position(|a| idx(&a["meme_id"]) == id + 1) {
        s["db"]["people"][i]["trash"] = json!(false);
        saved(s);
        return "Mii restauré";
    }
    let Some(list) = s["db"]["people"].as_array_mut() else {
        return "Bibliothèque indisponible";
    };
    list.push(avatar(id));
    saved(s);
    "Mii gagné"
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn every_reward_is_valid_and_unique() {
        let mut s = app::initial("");
        for i in 0..40 {
            assert!(app::valid_avatar(&avatar(i)), "Invalid avatar {i}");
            assert!(tableau(i)["crop"][2].as_u64().unwrap() > 300);
            award(&mut s, i);
            award(&mut s, i);
        }
        assert_eq!(people(&s).len(), 40);
        s["db"]["people"][2]["trash"] = json!(true);
        assert_eq!(award(&mut s, 2), "Mii restauré");
        assert_eq!(people(&s).len(), 40);
    }
}
