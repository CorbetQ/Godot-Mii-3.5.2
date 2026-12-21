//! Single source for the on-device reader and Android PDF renderer.
//! No avatar, live QR, filename or other private data enters a handbook.
use super::{ui::*, *};

struct Guide {
    title: &'static str,
    icon: &'static str,
    figure: &'static str,
    target: &'static str,
    steps: [(&'static str, &'static str); 3],
    tip: &'static str,
}
const MANUAL: &[Guide] = &[
    Guide {
        title:"Créer et reprendre un Mii", icon:"plus", figure:"reprise", target:"new",
        steps:[
            ("Choisir une base","Touche Créer puis un portrait. Pour partir d’une photo, ouvre Face2Mii et cadre un visage bien éclairé."),
            ("Corriger les traits","Dans l’Atelier, choisis une catégorie puis une vignette. Fais glisser le modèle pour l’examiner de côté. Annuler revient sur le dernier geste."),
            ("Conserver le résultat","Dans Profil, saisis un prénom puis touche Enregistrer. Avec Retour, tu peux garder un brouillon et le reprendre depuis l’accueil."),
        ],
        tip:"Un seul brouillon est disponible. Enregistre ton travail avant de commencer un autre Mii.",
    },
    Guide {
        title:"Coiffure et visage",icon:"hair",figure:"atelier",target:"editor",
        steps:[
            ("Préparer une coupe","Sous Cheveux, choisis une coupe complète ou assemble une frange et une nuque. Choisis l’attache avant de régler sa position."),
            ("Examiner la nuque","Passe à la vue Dos. Reviens de face pour juger les pointes et la teinte. Les flèches permettent de tourner par pas de 45°."),
            ("Régler le maquillage","Sous Yeux, choisis la couleur du fard ou masque-le. Sous Bouche, masque le rouge à lèvres. Les ajustements recentrent les traits sans changer leur forme."),
        ],
        tip:"Verrouille une catégorie avant d’utiliser Aléatoire pour conserver ses choix.",
    },
    Guide {
        title:"Tenues et motifs", icon:"closet", figure:"tier-2", target:"dressing",
        steps:[
            ("Habiller le Mii","Choisis une tenue ou assemble des pièces. Dans Tête, ajuste la taille et la hauteur du chapeau. Accessoires accepte aussi un modèle GLB."),
            ("Dessiner une image","Sous Motifs, charge une image ou choisis Dessiner. La première case gomme. Les quatre onglets Encre recolorent toutes les cases de même numéro."),
            ("Garder une tenue","Dans Mes tenues, touche Garder cette tenue pour la réutiliser. Enregistre aussi le Mii pour conserver ses changements."),
        ],
        tip:"Un motif s’applique sur la tenue classique. Annuler rétablit la tenue précédente en une seule fois.",
    },
    Guide {
        title:"Organiser la bibliothèque", icon:"library", figure:"bibliotheque",target:"library",
        steps:[
            ("Sélectionner un Mii","Ouvre son portrait pour l’utiliser dans les outils. Ajoute une étoile pour le retrouver dans Favoris. Dupliquer prépare une copie modifiable."),
            ("Créer un groupe","Dans la fiche, saisis un nom de groupe. Dans Groupes, utilise les flèches pour afficher les membres. Touche le nom pour revoir tous les groupes."),
            ("Retrouver une fiche","La recherche accepte prénom, surnom et groupe. Vérifie le filtre actif. Pour récupérer un Mii, ouvre sa fiche dans Corbeille puis touche Restaurer ce Mii."),
        ],
        tip:"La recherche ignore les accents. Efface le texte avant de parcourir toute la bibliothèque.",
    },
    Guide {
        title:"Vie sur la Plaza",icon:"home",figure:"Place-duo",target:"life",
        steps:[
            ("Faire connaissance","Enregistre au moins deux Mii. Ouvre Ma Plaza et choisis un voisin pour le saluer ou préparer une activité à deux."),
            ("Personnaliser le quotidien","Dans Maison, change la décoration et invite un voisin. Dans Caractère, modifie les habitudes du Mii sélectionné."),
            ("Retrouver ses souvenirs","Ouvre le Journal pour revoir les rencontres. Les étoiles gagnées dans Arcade permettent de débloquer de nouvelles tenues dans Boutique."),
        ],
        tip:"Tous les outils permet aussi d’ouvrir directement la Maison, le Journal ou la Boutique.",
    },
    Guide {
        title:"Photographier un groupe",icon:"photo",figure:"light-sunset",target:"photo",
        steps:[
            ("Choisir le cadrage","Dans Studio photo, Scène permet les invités. Portrait resserre le cadrage et Tête isole le visage. Modifie la pose et l’expression sous Mii."),
            ("Éclairer les visages","Dans Caméra, affine le cadrage. Dans Lumières, compare les éclairages et ajuste l’exposition avant d’appliquer un style sous Effets."),
            ("Enregistrer un souvenir","Ajoute une légende puis touche Enregistrer en PNG. La résolution des photos se règle dans Graphismes."),
        ],
        tip:"Retire les invités pour contrôler le cadrage du personnage principal.",
    },
    Guide {
        title:"Animations et Cinéma",icon:"turn",figure:"light-night",target:"create",
        steps:[
            ("Créer le mouvement","Dans Animations, avance dans le temps, règle le corps et le visage puis ajoute une image clé. Change l’instant et prépare la pose suivante."),
            ("Ajouter du son","Dans Cinéma, ouvre le panneau audio. Importe une piste ou utilise Dictaphone. Vérifie le niveau et choisis le personnage qui parle."),
            ("Vérifier le montage","Écoute la séquence avant d’exporter. Choisis MP4 pour conserver le son. Une image GIF animée est toujours silencieuse."),
        ],
        tip:"La musique de l’application et la piste sonore du film se règlent séparément.",
    },
    Guide {
        title:"Échanger entre amis",icon:"share",figure:"",target:"share",
        steps:[
            ("Choisir le contenu","Dans Partage, vérifie le prénom puis choisis un QR, une tenue ou une animation. L’autre téléphone ouvre Recevoir pour scanner ou importer une image."),
            ("Utiliser le Wi-Fi local","Connecte les téléphones au même réseau. Le destinataire ouvre Recevoir puis Wi-Fi local. L’expéditeur choisit son nom ou scanne son QR de connexion."),
            ("Confirmer ensemble","Compare les codes affichés sur les deux appareils. En cas de différence, refuse. Le destinataire vérifie le contenu avant de l’enregistrer."),
        ],
        tip:"Afficher le code de connexion ne suffit pas à valider un transfert.",
    },
    Guide {
        title:"Échanger une carte PlazaPass",icon:"wifi",figure:"",target:"share.pass",
        steps:[
            ("Préparer sa carte","Choisis ton Mii et vérifie son nom. La carte partage aussi sa tenue et ton total d’étoiles. Tu peux y joindre tes mèmes."),
            ("Se retrouver","Sur le même Wi-Fi, un ami touche Inviter un ami et l’autre scanne l’invitation puis confirme. Ce QR temporaire est à usage unique."),
            ("Vérifier la réception","Examine le Mii reçu avant de l’ajouter. Les étoiles indiquées sur la carte de ton ami n’augmentent pas ton solde."),
        ],
        tip:"Le surnom, la date d’anniversaire et les fichiers privés restent sur le téléphone.",
    },
    Guide {
        title:"Retrouver un Mii sur capture",icon:"gallery",figure:"tier-1",target:"share.screen",
        steps:[
            ("Choisir le portrait","Dans Console2Mii, importe une capture du portrait et centre le visage. La première estimation concerne notamment le teint, les cheveux et les lunettes."),
            ("Compléter les traits","Sous chaque rubrique, charge une capture de la page correspondante de l’éditeur console. Recadre uniquement la grille des choix."),
            ("Contrôler la sélection","Vérifie quelle case est reconnue avant de passer à la suite. Corrige les formes et les couleurs dans l’Atelier avant d’enregistrer."),
        ],
        tip:"Une capture ne contient pas les données du Mii. La reconstitution est une approximation.",
    },
    Guide {
        title:"Créer son quiz de mèmes",icon:"arcade",figure:"",target:"share.memes",
        steps:[
            ("Préparer la scène","Dans Mes mèmes, choisis le personnage. Fais défiler les décors et les poses pour rejouer la situation à faire deviner."),
            ("Rédiger les choix","Entre le titre correct dans Bonne réponse puis trois propositions différentes. Vérifie que le titre ne figure pas déjà dans le décor."),
            ("Tester le pack","Enregistre la scène et lance une partie. Les choix sont mélangés. Pour échanger les scènes, exporte le pack ou joins-le à ta carte PlazaPass."),
        ],
        tip:"Le pack personnel peut contenir jusqu’à 30 scènes. Les 40 scènes d’origine restent dans Arcade.",
    },
    Guide {
        title:"Consoles et sauvegardes",icon:"handheld",figure:"",target:"share.console",
        steps:[
            ("Choisir la console","Dans Partage, ouvre Consoles. Choisis la console et le modèle de départ. La fiche de recréation indique les choix à reproduire dans l’éditeur de la console."),
            ("Conserver une fiche","Exporte le PDF pour suivre les réglages hors connexion. Les options de transfert varient selon la console et sa palette."),
            ("Garder les originaux","Dans Réglages, ouvre Sauvegardes puis touche Exporter une copie. Conserve le JSON en lieu sûr avant toute restauration. Garde tes médias et GLB séparément."),
        ],
        tip:"Une fiche de recréation guide la saisie manuelle. Seule une sauvegarde conserve toute la bibliothèque.",
    },
    Guide {
        title:"Autonomie et accessibilité",icon:"quality",figure:"graphismes",target:"settings",
        steps:[
            ("Choisir le rendu","Dans Graphismes, compare Éco, Normal et Élevé. Suivre l’économiseur de batterie adapte l’aperçu au mode Android. La protection thermique reste active."),
            ("Adapter la lecture","Dans Interface et accessibilité, essaie Texte agrandi ou Contraste renforcé. La poignée en bas déplie la barre de navigation rétractable."),
            ("Retrouver la musique","Dans Musique et sons, touche Reprendre la musique d’origine. Vérifie que la musique est activée et que le volume musical est supérieur à zéro."),
        ],
        tip:"Pour gagner de la place, vide le cache des portraits dans Graphismes. Les Mii enregistrés sont conservés.",
    },
];
const TECHNICAL:&[Guide] = &[
    Guide {
        title:"Du profil au modèle 3D",icon:"body",figure:"tier-2",target:"editor",
        steps:[
            ("Sélection des pièces","La fiche stocke des numéros de modèles, des réglages et des teintes. Le moteur assemble le visage, les cheveux, le corps et les accessoires selon ces valeurs."),
            ("Application des couleurs","Les couleurs personnalisées complètent les palettes. Le motif d’une tenue classique contient 144 cases. Zéro laisse voir le tissu et les chiffres 1 à 4 choisissent une encre."),
            ("Pose et export","Les transformations placent chaque pièce dans la pose demandée. Dans Partage, exporter en GLB fige une géométrie utilisable par un logiciel 3D."),
        ],
        tip:"Pour pouvoir modifier les traits dans Mii Plaza, garde le fichier du Mii en plus du modèle 3D.",
    },
    Guide {
        title:"Enregistrement local",icon:"file",figure:"bibliotheque",target:"share.backup",
        steps:[
            ("Fichier privé","La base plaza.json contient people pour les fiches, settings pour les réglages et draft pour le brouillon. Un Mii à la corbeille conserve sa place avec le marqueur trash."),
            ("Écriture protégée","Une nouvelle version est écrite et synchronisée avant de remplacer le fichier. Si la copie principale est invalide, le démarrage vérifie aussi plaza.json.bak."),
            ("Export volontaire","Une copie JSON contient des données personnelles. Le sélecteur Android permet de choisir sa destination. Évite de la publier avec une capture ou un fichier de partage."),
        ],
        tip:"Les piles Annuler et Rétablir appartiennent à la session d’édition. Le brouillon conserve le dernier état.",
    },
    Guide {
        title:"Lire un CharInfo",icon:"search",figure:"",target:"share.inspect",
        steps:[
            ("Identifier les octets","Dans Explorateur, ouvre CharInfo. La structure occupe 88 octets numérotés de 0 à 87. Les octets 0 à 15 portent l’identifiant quand il est disponible."),
            ("Retrouver le prénom","Dès l’octet 16, les lettres utilisent UTF-16 en petit-boutiste. Exemple pour A, le premier octet vaut 41 en hexadécimal et le second vaut 00."),
            ("Comparer les réglages","La couleur favorite est en 39, le genre en 40, la taille et la corpulence en 41 et 42. Les 43 valeurs des traits vont de 45 à 87."),
        ],
        tip:"Modifie un trait sur une copie puis reviens dans l’Explorateur pour comparer les valeurs.",
    },
    Guide {
        title:"QR et conversion",icon:"qr",figure:"",target:"share.inspect",
        steps:[
            ("Composer le QR Plaza","Les champs exportables forment une enveloppe JSON. La compression zlib réduit son poids. Le texte en base64 reçoit le préfixe MP1 pour un Mii et LOOK1 pour une tenue."),
            ("Lire les données","Dans Explorateur, compare QR Plaza et JSON. Tableau déplie les objets en chemins. Les positions dans le texte compressé ne correspondent pas aux octets du CharInfo."),
            ("Adapter à la console","Les formats console imposent leurs propres champs. Une teinte personnalisée peut être rapprochée d’une couleur disponible. Vérifie le résultat avant de transmettre."),
        ],
        tip:"Les fichiers 3D importés restent locaux. Pour transférer leur géométrie, exporte le modèle complet.",
    },
    Guide {
        title:"Rendu et énergie",icon:"quality",figure:"tier-0",target:"settings",
        steps:[
            ("Évaluer le coût","Le rendu OpenGL ES transforme les modèles et produit une image. Le post-traitement relit ensuite les pixels pour appliquer par exemple le halo et le lissage."),
            ("Réduire le travail","Le profil Éco allège le rendu. Les vignettes en cache évitent de recalculer les mêmes portraits. Désactiver les effets coûteux réduit le nombre d’opérations par image."),
            ("Contrôler la qualité","Compare une scène identique avec la même lumière. Bascule entre Normal et Élevé dans Graphismes, puis vérifie le résultat sous l’éclairage de nuit."),
        ],
        tip:"Énergie et stockage affiche une estimation de capacité. Elle varie avec l’espace libre et la réserve choisie.",
    },
];

fn guides(s: &Value) -> &'static [Guide] {
    if s["technical"] == true {
        TECHNICAL
    } else {
        MANUAL
    }
}
fn title(s: &Value) -> &'static str {
    if s["technical"] == true {
        "Documentation technique"
    } else {
        "Manuel illustré"
    }
}
pub(super) fn update(s: &mut Value, action: &str, arg: &str) {
    match action {
        "book.open" => {
            s["technical"] = json!(arg == "technical");
            s["book_query"] = json!("");
            enter(s, "help.book");
        }
        "book.search" if s["route"] == "help.book" => {
            s["book_query"] = json!(arg.chars().take(64).collect::<String>())
        }
        "book.read" if matches!(text(&s["route"]), "help.book" | "help.lesson") => {
            let Ok(i) = arg.parse::<usize>() else {
                return;
            };
            if i >= guides(s).len() {
                return;
            }
            s["lesson"] = json!(i);
            enter(s, "help.lesson");
        }
        "book.pdf" if matches!(text(&s["route"]), "help.book" | "help.lesson") => {
            let all = s["route"] == "help.book";
            let pages = guides(s)
                .iter()
                .enumerate()
                .filter(|(i, _)| all || s["lesson"] == *i)
                .map(|(_, g)| {
                    json!({
                        "title":g.title,"icon":g.icon,"figure":g.figure,"steps":g.steps,"tip":g.tip
                    })
                })
                .collect::<Vec<_>>();
            if pages.is_empty() {
                return;
            }
            let arg =
                json!({"title":title(s),"pages":pages,"technical":s["technical"]}).to_string();
            s["effect"] = json!({"action":"native.handbook","arg":arg});
        }
        _ => {}
    }
}
pub(super) fn screen(s: &Value) -> Value {
    let guides = guides(s);
    let at = idx(&s["lesson"]).unwrap_or(0).min(guides.len() - 1);
    let mut items = Vec::new();
    if s["route"] == "help.lesson" {
        let g = &guides[at];
        items.push(pager("book.read", at, guides.len()));
        items.push(section(g.title));
        if !g.figure.is_empty() {
            items.push(json!({"type":"image","book":g.figure,"label":g.title}));
        }
        for (i, (heading, body)) in g.steps.iter().enumerate() {
            items.extend([section(&format!("{} · {heading}", i + 1)), note(body)]);
        }
        items.extend([
            section("À retenir"),
            note(g.tip),
            primary(go("Essayer", g.target, g.icon)),
            icon("Exporter ce guide en PDF", "book.pdf", "", "file"),
            button("Sommaire", "back", ""),
        ]);
        json!({"id":format!("lesson.{at}"),"title":title(s),"nav":"settings","items":items})
    } else {
        let query = fold(text(&s["book_query"]).trim());
        items.push(input(
            "Rechercher dans le manuel",
            text(&s["book_query"]),
            "book.search",
        ));
        if !query.is_empty() {
            items.push(button("Effacer la recherche", "book.search", ""));
        }
        let mut count = 0;
        for (i, g) in guides.iter().enumerate() {
            let matches = |v: &str| query.is_empty() || fold(v).contains(&query);
            if matches(g.title)
                || matches(g.tip)
                || g.steps.iter().any(|(a, b)| matches(a) || matches(b))
            {
                count += 1;
                items.push(icon(g.title, "book.read", i, g.icon));
            }
        }
        if count == 0 {
            items.push(note("Aucun guide trouvé pour cette recherche."));
        }
        items.push(primary(icon(
            "Exporter le manuel complet en PDF",
            "book.pdf",
            "",
            "file",
        )));
        json!({"title":title(s),"nav":"settings","items":items})
    }
}
