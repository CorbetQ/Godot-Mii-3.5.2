//! Offline help for the native editor. The links use the same routes as the
//! home screen so the user can try a step and return to the exact chapter.
use super::{ui::*, *};
pub(super) fn screen(s: &Value) -> Value {
    let topic = text(&s["route"]);
    let mut items = Vec::new();
    let title = match topic {
        "help.start" => {
            items.extend([
                section("Créer son premier Mii"),
                note("Touche Créer dans la barre du bas. Choisis un modèle ou ouvre Face2Mii. Pour une photo, place le visage de face sous une lumière douce. Vérifie le résultat proposé avant de l’enregistrer."),
                section("Examiner un détail"),
                note("Fais glisser ton doigt sur le modèle pour le tourner. Fais défiler les onglets horizontalement pour trouver les catégories. Touche une vignette pour appliquer le trait. Les boutons − et + changent le zoom."),
                section("Donner un nom"),
                note("Dans Profil, touche Prénom, saisis le texte et valide. L’anniversaire est facultatif. Pour le 5 mars, indique 05/03. Enregistrer ajoute le Mii à ta bibliothèque."),
                section("Revenir sur un changement"),
                note("Annuler remonte d’une modification dans l’Atelier. Rétablir la rejoue. Avec Retour, garde le brouillon pour le reprendre à l’accueil ou supprime les modifications. Le Mii déjà enregistré reste intact."),
                go("Créer un Mii","new","plus")
            ]);
            "Premiers pas"
        }
        "help.edit" => {
            items.extend([
                section("Composer une coupe"),
                note("Dans Cheveux, choisis une coupe complète ou assemble une frange et une nuque. Choisis une attache avant sa position. La sélection des onglets ne change pas la coupe. Reprendre ma coupe entière réactive la dernière coupe complète."),
                section("Maquillage et couleurs"),
                note("Dans Yeux, active Masquer le fard ou ouvre Fard pour en changer la teinte. Dans Bouche, utilise Masquer le rouge à lèvres. La teinte reste disponible si tu réactives le maquillage. Une couleur personnalisée accepte six chiffres hexadécimaux, par exemple 408BC1."),
                section("Tenues"),
                note("Dans Dressing, commence par une tenue complète puis modifie ses pièces. Tête ajuste les accessoires. Dans Motifs, sélectionne Dessiner, choisis l’encre et touche les cases. La première encre gomme un point. Dans Mes tenues, garde un ensemble pour un autre Mii."),
                section("Organiser la bibliothèque"),
                note("Touche une fiche pour choisir le Mii actif, ajouter une étoile ou indiquer un groupe. Dupliquer prépare une copie à modifier. Pour récupérer un Mii, ouvre Corbeille puis sa fiche et choisis Restaurer."),
                go("Ouvrir la bibliothèque","library","library")
            ]);
            "Atelier et dressing"
        }
        "help.share" => {
            items.extend([
                section("Partager un Mii"),
                note("Dans Partage, vérifie le nom du Mii puis touche Envoyer. Affiche le code QR devant l’autre appareil ou transmets un fichier. Pour importer, touche Recevoir et utilise la caméra, une image ou un fichier. Vérifie l’aperçu avant de valider."),
                section("Wi-Fi local"),
                note("Connecte les deux appareils au même réseau Wi-Fi. Choisis Wi-Fi local sur les deux appareils, puis suis les instructions de connexion. Compare les codes affichés avant d’accepter. Un QR de connexion seul ne confirme pas la réception."),
                section("Consoles et modèles 3D"),
                note("Dans Envoyer, sélectionne la console cible pour afficher les options adaptées. Les options propres à Plaza peuvent être simplifiées. Pour garder la géométrie, choisis Exporter le modèle 3D."),
                section("Conserver une sauvegarde"),
                note("Dans Réglages, ouvre Sauvegardes puis Exporter une copie. Conserve le fichier JSON dans un emplacement privé. Restaurer un fichier remplace ta bibliothèque actuelle. Garde séparément tes photos, tes musiques et tes fichiers 3D."),
                go("Ouvrir Partage","share","share"),go("Sauvegardes","share.backup","file")
            ]);
            "Échanges et sauvegardes"
        }
        "help.play" => {
            items.extend([
                section("Studio photo"),
                note("Choisis un Mii, puis le cadrage, le décor et la lumière. Fais glisser le modèle pour l’orienter. Vérifie les invités avant de capturer le portrait et choisis où conserver l’image."),
                section("Animations"),
                note("Ajuste une pose et une expression, enregistre une image clé, puis change les réglages pour l’image suivante. Lance la lecture pour contrôler le passage d’une pose à l’autre."),
                section("Ma Plaza et Arcade"),
                note("Crée plusieurs Mii pour organiser des rencontres dans Ma Plaza. Arcade propose des jeux courts. Dans Guess the Meme, choisis le titre qui correspond à la scène présentée."),
                go("Tous les loisirs","create","arcade")
            ]);
            "Photos et loisirs"
        }
        "help.power" => {
            items.extend([
                section("Prolonger l’autonomie"),
                note("Dans Réglages puis Graphismes, choisis Éco. Désactive les ombres et le post-traitement. Tu peux revenir à Normal ou Élevé et réinitialiser le rendu à tout moment."),
                section("Quand le téléphone chauffe"),
                note("Le mode d’économie d’énergie d’Android et une température élevée peuvent faire passer la scène en qualité réduite. Tes préférences graphiques restent enregistrées. Une scène immobile ne doit pas être redessinée en continu."),
                section("Stockage"),
                note("Énergie et stockage affiche une estimation fondée sur la taille des données et la mémoire disponible. Une réserve laisse de la place aux autres applications. La corbeille conserve ses fichiers pour que tu puisses restaurer les Mii."),
                section("Musique et confort"),
                note("Dans Musique et sons, touche Musiques de Mii Plaza pour écouter les thèmes de l’accueil, de l’Atelier et du partage. Touche à nouveau la version choisie ou reviens en arrière pour reprendre ta musique habituelle."),
                note("Tu peux régler séparément la musique et les effets ou choisir une piste locale. Interface et accessibilité propose le mode sombre, le contraste, le texte agrandi et les vibrations."),
                go("Énergie et stockage","diag","quality"),go("Réglages","settings","settings")
            ]);
            "Énergie et confort"
        }
        "help.credits" => {
            items.extend([
                section("Mii Plaza"),
                note("Projet communautaire de CorbetQ, issu de Godot-Mii-3.5.2 par Timiimiimii. Version Android native en Rust et Kotlin avec OpenGL ES. Projet indépendant de Nintendo."),
                section("Modèles et textures"),
                note("Visages AFLResHigh_2_3 du projet de Timiimiimii. Collection Île adaptée des ressources fournies pour Tomodachi Life. Les Mii et marques associées appartiennent à Nintendo. Les droits restent ceux de leurs titulaires."),
                section("Musique"),
                note("De main en main, composition originale de Mii Plaza. Banque de production CC0 de FreePats et Versilian Studios. Prises de Roberto, Andrea Biasior, Xavimart, Gonzalo, Sam Gossner, Simon Dalzell et Elan Hickler. Les références musicales restent distinctes des sons intégrés."),
                section("Typographie et lecture QR"),
                note("Nunito par The Nunito Project Authors, licence SIL OFL 1.1. ZXing et JourneyApps sous Apache 2.0. Module QR adapté du travail d’Arian Kordi, copyright 2026, licence zlib."),
                section("Photo et logiciel"),
                note("Face2Mii utilise les modèles MediaPipe Face Landmarker et Hair Segmenter avec LiteRT de Google AI Edge. AndroidX, CameraX, Kotlin et LiteRT sous licence Apache 2.0. Bibliothèques Rust utilisées par le projet, dont glow, glam, image, serde_json, jni, flate2 et base64."),
                section("Sources et notices"),
                note("github.com/CorbetQ/Godot-Mii-3.5.2\nLes crédits détaillés et les notices de licence figurent dans le dépôt et les ressources de l’application.")
            ]);
            "Crédits"
        }
        _ => {
            items.extend([
                primary(icon("Manuel illustré", "book.open", "manual", "reading")),
                icon("Documentation technique", "book.open", "technical", "file"),
                section("Aide rapide"),
                go("Premiers pas", "help.start", "plus"),
                go("Atelier et dressing", "help.edit", "editor"),
                go("Échanges et sauvegardes", "help.share", "share"),
                go("Photos et loisirs", "help.play", "photo"),
                go("Énergie et confort", "help.power", "quality"),
                go("Crédits", "help.credits", "reading"),
            ]);
            "Aide"
        }
    };
    json!({"title":title,"nav":"settings","items":items})
}
