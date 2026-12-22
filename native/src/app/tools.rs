//! One searchable entry point, using the same actions as the main sections.
use super::{ui::*, *};
const SECTIONS: &[&str] = &["Tous", "Création", "Loisirs", "Partage", "Appareil"];
// Section, label, icon, action, argument, keywords.
const LINKS: &[(usize, &str, &str, &str, &str, &str)] = &[
    (
        1,
        "Créer un Mii",
        "plus",
        "go",
        "new",
        "modèle visage débuter",
    ),
    (
        1,
        "Fusion de deux Mii",
        "face",
        "go",
        "fusion",
        "mélanger héritage portrait",
    ),
    (
        1,
        "Atelier",
        "editor",
        "go",
        "editor",
        "modifier cheveux bouche sourcils yeux profil éditer",
    ),
    (
        1,
        "Bibliothèque",
        "library",
        "go",
        "library",
        "chercher amis groupe corbeille favoris",
    ),
    (
        1,
        "Face2Mii",
        "scan",
        "go",
        "share.face",
        "portrait photo caméra visage selfie local",
    ),
    (
        1,
        "Dressing",
        "closet",
        "go",
        "dressing",
        "motif vêtement tenue accessoire chapeau importer image glb",
    ),
    (
        1,
        "Studio photo",
        "photo",
        "go",
        "photo",
        "portrait groupe capture lumière",
    ),
    (
        1,
        "Animations",
        "turn",
        "go",
        "animation",
        "pose expression visage image clé",
    ),
    (
        1,
        "Cinéma",
        "gallery",
        "go",
        "create.cinema",
        "film vidéo son voix gif mp4",
    ),
    (
        2,
        "Ma Plaza",
        "home",
        "tools.place",
        "0",
        "place île voisins rencontre fusion",
    ),
    (
        2,
        "Maison",
        "home",
        "tools.place",
        "1",
        "décorer intérieur voisin",
    ),
    (
        2,
        "Caractère",
        "portrait",
        "tools.place",
        "2",
        "habitudes amitié liens personnalité",
    ),
    (
        2,
        "Journal",
        "reading",
        "tools.place",
        "3",
        "souvenirs rencontres",
    ),
    (
        2,
        "Boutique",
        "star",
        "tools.place",
        "4",
        "étoiles collection tenue bonus",
    ),
    (
        2,
        "Arcade",
        "arcade",
        "go",
        "games",
        "jeux défis guess the meme",
    ),
    (
        3,
        "Envoyer",
        "share",
        "go",
        "share",
        "qr code wifi partage mii tenue fichier",
    ),
    (
        3,
        "Recevoir",
        "receive",
        "receive",
        "",
        "qr code wifi importer caméra scanner",
    ),
    (
        3,
        "Consoles",
        "handheld",
        "go",
        "share.console",
        "fiche pdf recréer 3ds wii switch conversion",
    ),
    (
        3,
        "PlazaPass",
        "wifi",
        "go",
        "share.pass",
        "invitation échanger carte ami wifi local",
    ),
    (
        3,
        "Console2Mii",
        "gallery",
        "go",
        "share.screen",
        "capture lecture grille importer visage",
    ),
    (
        3,
        "Mes mèmes",
        "arcade",
        "go",
        "share.memes",
        "pack créer quiz jouer guess the meme",
    ),
    (
        3,
        "Partager une animation",
        "turn",
        "go",
        "share.animations",
        "qr code pose",
    ),
    (
        3,
        "Exporter le modèle 3D",
        "body",
        "share.glb",
        "",
        "glb fichier",
    ),
    (
        4,
        "Interface et accessibilité",
        "settings",
        "tools.pref",
        "interface",
        "texte contraste vibration sombre clair barre",
    ),
    (
        4,
        "Musique et sons",
        "music",
        "tools.pref",
        "sound",
        "volume importer audio mp3 effets thème",
    ),
    (
        4,
        "Musiques de Mii Plaza",
        "music",
        "tools.pref",
        "tracks",
        "écouter lecteur bande originale chassé-croisé de main en main a little more like you",
    ),
    (
        4,
        "Graphismes",
        "quality",
        "tools.pref",
        "visual",
        "rendu qualité effets ombre lumière style",
    ),
    (
        4,
        "Énergie et stockage",
        "quality",
        "go",
        "diag",
        "batterie performance benchmark capacité limite mémoire",
    ),
    (
        4,
        "Sauvegardes",
        "file",
        "go",
        "share.backup",
        "exporter restaurer copie json données",
    ),
    (
        4,
        "Explorateur",
        "search",
        "go",
        "share.inspect",
        "charinfo qr code json table octet",
    ),
    (
        4,
        "Mises à jour",
        "receive",
        "go",
        "share.update",
        "apk téléchargement version",
    ),
    (
        4,
        "Aide et crédits",
        "reading",
        "go",
        "help",
        "manuel technique guide illustré pdf tutoriel",
    ),
];
pub(super) fn update(s: &mut Value, action: &str, arg: &str) {
    match action {
        "tools.pref" => {
            navigate(s, "settings");
            settings::update(s, "pref.tab", arg);
        }
        "tools.place" => {
            s["life"]["tab"] = json!(arg.parse::<usize>().unwrap_or_default().min(4));
            navigate(s, "life");
        }
        "tools.section" => {
            s["tool_section"] = json!(arg
                .parse::<usize>()
                .unwrap_or_default()
                .min(SECTIONS.len() - 1))
        }
        "tools.search" => s["tool_query"] = json!(arg.trim().chars().take(64).collect::<String>()),
        "tools.clear" => {
            s["tool_section"] = json!(0);
            s["tool_query"] = json!("");
        }
        _ => {}
    }
}
pub(super) fn screen(s: &Value) -> Value {
    let section_id = idx(&s["tool_section"]).unwrap_or_default();
    let query = text(&s["tool_query"]);
    let words = fold(query);
    let mut items = vec![
        input("Rechercher un outil", query, "tools.search"),
        tabs(
            SECTIONS
                .iter()
                .enumerate()
                .map(|(i, name)| chosen(button(name, "tools.section", i), i == section_id))
                .collect(),
        ),
    ];
    if !query.is_empty() {
        items.push(button("Réinitialiser la recherche", "tools.clear", ""));
    }
    let mut count = 0;
    for (i, &heading) in SECTIONS.iter().enumerate().skip(1) {
        if section_id != 0 && section_id != i {
            continue;
        }
        let links = LINKS
            .iter()
            .filter_map(|&(id, title, img, act, arg, keys)| {
                if id != i {
                    return None;
                }
                let synonyms = fold(&format!("{title} {keys} {heading}"));
                words
                    .split_whitespace()
                    .all(|w| synonyms.contains(w))
                    .then(|| icon(title, act, arg, img))
            })
            .collect::<Vec<_>>();
        if !links.is_empty() {
            count += links.len();
            items.extend([section(heading), grid(2, links)]);
        }
    }
    if count == 0 {
        items.push(note(
            "Aucun outil trouvé. Essaie un mot plus court ou sélectionne Tous.",
        ));
    }
    json!({"title":"Tous les outils","nav":"home","items":items})
}
