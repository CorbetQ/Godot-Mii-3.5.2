# Mii Plaza 3.0.0 • Rendu, consommation et migration

[Installer la version Android](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/tag/v3.0.0) · [Instructions de compilation](../../README.md#développement) · [Notes de version](../releases/3.0.0.md)

## Écrans Android

| Accueil après redémarrage | Atelier |
|---|---|
| ![Huit raccourcis et bouton de modification](reprise.png) | ![Portrait et variantes de visage](atelier.png) |
| Bibliothèque | Graphismes |
| ![Vignette du Mii enregistré](bibliotheque.png) | ![Profils et styles visuels](graphismes.png) |

Les captures viennent de [l’essai Android 11](https://github.com/CorbetQ/Godot-Mii-3.5.2/actions/runs/50643585599) en 720 × 1 480 pixels, à 320 ppp. Le scénario installe les deux APK signés en succession, ouvre l’Atelier, enregistre Léo et force la fermeture de l’application. Il vérifie le nom après redémarrage et la présence du portrait dans les grilles, parcourt Partage et Réglages, puis suspend et reprend l’application. Les images du panneau Graphismes avant et après la pause sont identiques. La compatibilité de sauvegardes 2.x déjà remplies relève des tests Rust sur des fichiers de test.

## Choisir un profil

Ouvre **Réglages → Graphismes** et observe le portrait en passant d’un profil à l’autre. Les captures suivantes proviennent du même moteur GLES avec Mesa sur ordinateur. Le visage, la pose, le cadrage et la lumière de verrière sont identiques.

| Éco | Normal | Élevé |
|---|---|---|
| ![Aplats, cheveux sans reflet](tier-0.png) | ![Lumière douce et reflets simples](tier-1.png) | ![Ombres de contact et reflet granuleux](tier-2.png) |
| 640 px au maximum sur le grand côté de la vue 3D | 960 px | 1 536 px |
| Aplats, sans passe de finition standard | Éclairage simplifié, lissage des bords en option | Matières, ombres et effets détaillés |

Les plafonds concernent la fenêtre 3D. Android compose le texte et les commandes à la résolution de l’écran. Les styles pixel utilisent leur propre grille. Le format de sortie des photos se règle séparément.

| Soleil couchant | Nuit |
|---|---|
| ![Lumière chaude latérale](light-sunset.png) | ![Lumière bleue et contours éclairés](light-night.png) |

## Ce qui sollicite le téléphone

- La surface 3D attend un changement de scène, un geste ou une image d’animation. Elle conserve les maillages quand seule la caméra ou la lumière change. Les animations demandées sont cadencées à environ 12 images par seconde. La pause Android retire les rappels. Les jeux chronométrés et le mélangeur audio ont leurs propres horloges.
- L’économiseur Android ou une température classée au moins modérée par Android 10 et les versions suivantes force temporairement le profil Éco. Les notifications système arrivent pendant que l’application est visible. La préférence enregistrée reste intacte.
- Chaque contexte réserve au plus 4 Mio de données de modèles et 6 Mio d’images décodées dans ses caches CPU, hors métadonnées et objets de travail. Les miniatures ont une enveloppe séparée de 6 Mio. Les fichiers GLB personnels sont exclus du cache de modèles. Le contexte des vignettes est libéré après une période d’inactivité.
- En Élevé, la scène intermédiaire est limitée à 3,4 millions de pixels et la carte d’ombre à 1 024 × 1 024. La lecture de vidéo, la génération d’une photo, l’export de film, une prise de vue Face2Mii et le test de performances restent des opérations coûteuses.
- Pour une session longue, commence par Normal. Pour minimiser la charge de l’aperçu, choisis Éco. Le test intégré mesure trois profils hors écran et propose un choix. Il ne mesure pas la batterie.

## Architecture

| Composant | Rôle |
|---|---|
| [Session](../../native/src/session.rs) et [application](../../native/src/app.rs) | État, navigation, profils, bibliothèque et commandes d’édition en Rust |
| [Création](../../native/src/create.rs) et [échanges](../../native/src/share.rs) | Studio, animation, scènes, jeux et parcours de partage |
| [Assemblage des Mii](../../native/src/model.rs) et [scène](../../native/src/scene.rs) | Maillages, tenues, masques, poses, GLB et réutilisation des ressources |
| [Rendu GLES 3](../../native/src/render.rs) | Gestion des cibles, lumières, ombres, textures et passes de rendu |
| [Matières](../../native/src/render/avatar.frag) et [finition](../../native/src/render/finish.frag) | Shaders GLSL ES, grain, lissage, occlusion en espace écran, halo, vignette et palettes |
| [Interface JNI](../../native/src/android.rs) et [hôte Android](../../android/src/main/java/fr/corbetq/plaza/) | Vues Android, gestes, accessibilité, pause, audio, caméra, stockage, codecs et intégration au système en Kotlin |
| [Préparation des ressources](../../native/stage.py) | Sélection des données graphiques, audio et texte. Les 3 285 composants de modèles incluent les éléments de la collection Île. Le paquet inclut aussi les données nécessaires aux anciens portraits. |

La matière combine la couleur de base, les normales et les canaux d’occlusion, de rugosité et de métal lorsqu’ils sont présents. Le profil Élevé emploie une distribution GGX et un terme de Fresnel de Schlick. Les étoffes et la peau peuvent utiliser un échantillonnage sur trois axes. Le reflet des cheveux reste large avec un grain local fin. La lumière directe se combine à une contribution de ciel, au rebond du sol et au contre-jour. Les reflets de verrière sont calculés analytiquement. Cette approche ne simule pas les réflexions de toute la scène.

Le projet Godot initial et les scripts historiques 2.x restent consultables dans le dépôt. La version 3 compile directement le paquet Android avec Cargo, le NDK et Gradle. Le fichier de données des vêtements est déjà préparé. La fabrication de l’APK n’exécute aucun outil Godot.

## Mesures reproductibles

| Comparaison | Référence | Nouvelle mesure |
|---|---:|---:|
| Taille de l’APK public, toutes architectures | 171 160 092 octets en 2.1.11 | 85 841 761 octets en 3.0.0 |
| Lectures de ressources sur 48 poses, même moteur Rust | 1 200 sans cache | 22 avec cache |
| Volume lu pendant ces poses | 18 088 272 octets | 368 988 octets |
| Préparation CPU médiane d’une pose | 5,932 ms | 2,688 ms |
| 95ᵉ percentile | 8,005 ms | 3,767 ms |

La comparaison des poses est une exécution Linux en mode release sur le même avatar et quatre poses successives répétées douze fois. [Le programme](../../native/examples/cost.rs) vérifie que les 48 empreintes SHA-256 des GLB correspondent deux à deux. La mesure exclut l’export GLB et le temps GPU. L’ordre sans cache puis avec cache peut favoriser la seconde série via le cache disque du système. La réduction du nombre de lectures est directement vérifiable. Les temps varient selon la machine.

```bash
./android/build.sh
./android/test-apk.sh
cargo run --locked --release --manifest-path native/Cargo.toml --example cost
EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 cargo run --locked --manifest-path native/Cargo.toml --example capture -- --assets android/build/stage --out /tmp/plaza-scenes --size 420x350 --verify --matrix
```

Les tests locaux de cette version couvrent 43 scénarios Rust, 32 tests JVM et 37 rendus Mesa, dont le fond transparent. Le contrôle de l’APK signé compare les 3 366 ressources préparées, les bibliothèques ARM64, ARMv7 et x86-64, les points d’entrée JNI et l’alignement ELF des bibliothèques Rust. Il recherche également la présence éventuelle de Godot, d’archives de travail et de pistes MP3. Les bibliothèques distribuées sont référencées dans les [notices](../../android/src/main/res/raw/rust_licenses.txt).

### Accueil immobile sur émulateur

Sur Android 11 x86-64, après stabilisation de l’accueil, le [relevé du processus Android](v3-cpu.txt) conserve les mêmes compteurs de temps processeur utilisateur et système sur 10,02 secondes. Les champs 14 et 15 de `/proc/PID/stat` restent à 41 et 755 unités. La [mémoire proportionnelle PSS](v3-memory.txt) relevée au début de la mesure est de 44 908 Kio, soit 43,9 Mio. Le test utilise SwiftShader, sans sortie audio physique. Le temps processeur de l’hôte et les composants système sont extérieurs au processus mesuré.

L’installation de la 2.1.11 a réussi, mais sa capture est encore blanche après 34 secondes sur cet émulateur. Nous avons écarté la comparaison de consommation entre versions. Aucune mesure énergétique sur Galaxy ne peut être tirée de ces chiffres.

## Données et limites

L’identifiant Android reste `fr.corbetq.plaza` avec le code de version 53. Le chargement contrôle `plaza.json` puis `plaza.json.bak`. Une copie valide est conservée dans `plaza.before-3.json` avant la première réécriture d’une bibliothèque existante. Une restauration suit une confirmation et crée `plaza.before-restore.json` si une bibliothèque existe. Les fichiers sont dans le stockage privé. **Fais un export externe avant toute mise à jour ou désinstallation.** Les données multimédias personnelles ne font pas partie du JSON.

![Deux voisins dans le décor 3D](Place-duo.png)

La place affiche le Mii et son voisin, avec recherche et quartiers de huit. L’ancienne foule et ses promenades autonomes ne sont plus simulées. Les films sont composés de trois plans de trois secondes. L’export GIF ou MP4 est muet et la synchronisation labiale n’est pas reprise. Les jeux, les parcours d’aide et les commandes ont été remaniés. Les anciens guides illustrés décrivent la version 2. Les accessoires importés doivent être des GLB statiques avec images PNG intégrées, de 5 Mo maximum.

Il reste à mesurer l’autonomie réelle sur Galaxy S25 FE, les performances GPU et la température après une utilisation prolongée. La validation des codecs, de l’audio et des échanges avec deux téléphones ou une console exige ces appareils. Pour une comparaison de batterie fiable, fixer la luminosité, la température de départ, le niveau de charge, les connexions et le volume. Rejouer sur chaque version les mêmes séquences d’accueil immobile, d’édition, d’animation et d’export, puis relever l’énergie et les températures sur plusieurs passages.

### Relevé facultatif sur téléphone

Avec ADB sans fil déjà autorisé, téléphone débranché et application au premier plan, `python3 android/power.py --seconds 600` lit la température de la batterie, le compteur de charge du téléphone et la mémoire PSS du processus toutes les minutes. La mesure ne modifie aucun réglage et ne lance aucune application. Elle renvoie une consommation en mAh de **tout le téléphone**. Elle affiche `null` si la charge est active lors d’un relevé, si le processus change ou si le compteur est indisponible ou trop peu précis. Garder les mêmes conditions radio et la même luminosité. Faire au moins trois passages et comparer les médianes de parcours identiques. Les fonctions de lecture ont été contrôlées sur des données de test. Aucune valeur d’autonomie sur téléphone n’a été extrapolée.
