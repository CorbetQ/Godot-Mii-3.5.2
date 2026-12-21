# Mii Plaza 3.0.1 • Retrouvailles

[Installer sur Android](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/tag/v3.0.1) · [Notes de version](../releases/3.0.1.md) · [Première version Rust](../3.0.0/README.md)

## 500 habitants dans Ma Plaza

![500 profils synthétiques distincts en vue d’ensemble](crowd-unique.png)

| Vue du village | Rencontre | Suivi |
|---|---|---|
| ![Village](crowd-village.png) | ![Dialogue de deux Mii](crowd-chat.png) | ![Habitant sélectionné](crowd-focus.png) |

Ces images proviennent du moteur Rust sur Mesa en rendu logiciel. Le test utilise des données de démonstration. Dans l’application, la place se remplit avec les Mii de ta bibliothèque, hors corbeille. Les cinq visiteurs de démonstration ne sont présentés que si la bibliothèque est vide. Au-delà de 500 habitants, tu peux changer de place.

- **Touche un Mii**, puis choisis Suivre. Le bouton Retour rétablit la vue d’ensemble. Utilise la Loupe, les flèches, le glissement ou le pincement pour explorer.
- **Ville** permet d’agrandir la vue, de lancer une visite, de mettre en pause et de choisir 25, 100, 250 ou 500 Mii. Tu peux aussi ouvrir directement la place au démarrage.
- Les promenades, les pauses et les rencontres se poursuivent pendant la visite. Le journal, la maison, les trophées, les défis en duo et les liens entre voisins sont accessibles depuis la place.

Le [simulateur](../../native/src/crowd.rs) suit les déplacements à pas fixes et limite les recherches aux voisins. La sélection conserve l’identité de chaque habitant. En plan large, le [moteur](../../native/src/render/square.rs) prépare progressivement une planche de portraits à partir des modèles. Les dessins des personnages lointains et de leurs ombres sont regroupés. Les plus proches passent en 3D articulée. Selon la qualité, jusqu’à trois, six ou neuf modèles détaillés peuvent être visibles. L’ouverture initiale d’une grande place peut être lente. Les changements de caméra réutilisent les portraits déjà calculés.

![Loupe dans la grande place, 49 habitants visibles](crowd-closer.png)

Au zoom, les Mii en périphérie restent des portraits. Avec 500 apparences, les cases de 64 × 112 pixels se cadrent individuellement sur le modèle et ses accessoires. Un tampon de profondeur partagé évite de stocker la profondeur des 500 images. L’ensemble de la planche utilise moins de 14 Mio hors structures et pilotes.

## Cinéma et musique

Dans **Cinéma → Ajouter une voix ou un son**, utilise le dictaphone ou importe un extrait. Règle son volume, choisis qui parle et vérifie le montage en préécoute. Les lèvres réagissent au niveau de la piste. Le son traverse les coupes, la musique de fond s’interrompt pendant la préécoute et l’export MP4 comprend une piste AAC quand un extrait est présent. Les projets à trois plans gardent leur montage. Comme en 2.x, l’extrait personnel est écarté à la sortie du Cinéma. Le GIF reste muet.

Dans **Réglages → Musique et sons → Reprendre la musique d’origine**, la confirmation retire la copie privée. L’original du téléphone reste intact. Le lecteur renouvelle la demande de priorité audio si nécessaire, ignore les rappels tardifs de l’ancien morceau et relance Mélodie Plaza quand elle est prête. Le réglage général et le volume restent prioritaires. La version publique embarque [la boucle instrumentale](../../tools/audio/render_home.py) du projet, aucune piste personnelle.

## Même personnage, mêmes paramètres

| Scène | 3.0.0 | 3.0.1 |
|---|---|---|
| Verrière | ![Visage avant](avant/portrait-studio.png) | ![Visage après](apres/portrait-studio.png) |
| Nuit | ![Barbe avant](avant/barbe-night.png) | ![Barbe après](apres/barbe-night.png) |
| Soleil couchant | ![Tissu avant](avant/tissage-sunset.png) | ![Tissu après](apres/tissage-sunset.png) |

La lumière suit l’orientation des cheveux. Le grain s’atténue avec la distance. La barbe et les montures retrouvent leurs textures, les sourcils clairs des contours adoucis et la peau un éclairage indirect plus chaud. Les profils Wii, 3DS, Wii U et Switch ont chacun une courbe d’éclairage distincte. En Élevé, le shader calcule les reflets GGX, l’occlusion de contact et les ombres filtrées. Pendant le flou du zoom, les traitements coûteux de finition sont suspendus. Éco privilégie les aplats.

Les neuf styles de consoles changent aussi les couleurs, la forme des commandes et le traitement des icônes de l’interface. Les QR restent lisibles. Les habillages reprennent des caractéristiques visuelles des machines, sans reproduire leurs contraintes matérielles à l’identique.

## Autres parcours rétablis

| Parcours | Fonctions |
|---|---|
| Atelier et Dressing | Retour à la catégorie et au cadrage précédents, réinitialisation avec annulation, miroir, remplissage, motifs depuis une photo, tenue aléatoire et nettoyage des pièces 3D inutilisées |
| Bibliothèque et création | Groupes, Fusion réglable, records, placement et orientation des acteurs, légendes, 24 gestes à ralentir ou figer |
| Partage | PlazaPass sur le même Wi-Fi, captures Wii et Switch avec Console2Mii, création, jeu et échange de packs de mèmes. L’ajout à la bibliothèque exige une confirmation |
| Réglages et aide | Barre rétractable, apparitions animées QR et Face2Mii, cache des portraits, copies locales avant migration ou restauration, recherche parmi 31 outils, 13 guides pratiques et 5 guides techniques illustrés exportables en PDF |

## Batterie et mesures

Les plafonds de 30, 60 ou 120 images par seconde s’appliquent aux rotations tactiles. La résolution adaptative ajuste les aperçus animés après une charge prolongée, avec une baisse plus rapide que la remontée. Les photos et vidéos exportées gardent la résolution choisie.

**Réglages → Graphismes → Suivre l’économiseur de batterie** est activé par défaut. Quand Android signale l’économie d’énergie, la scène passe en Éco et la place vise huit images par seconde. Si tu désactives ce réglage, ton profil reste actif. La protection thermique indépendante continue de réduire la charge en cas de chauffe. Quelle que soit l’option, les scènes fixes se redessinent sur demande, les mouvements s’arrêtent lors de la mise en arrière-plan et le déplacement de caméra seul ne provoque aucune écriture de la bibliothèque.

| Banc Linux | Mesure |
|---|---|
| [Simulation de 500 Mii](simulation.txt), médiane de cinq séries de 120 secondes simulées, temps CPU du fil | 1,63 ms par seconde simulée en Élevé, 0,65 ms en économie, hors GPU et Android |
| [Assemblage des modèles](assemblage.txt), médiane de trois séries de 48 poses | 4,25 ms avec les ressources en cache, 2,80 ms avec le masque du visage réutilisé. Chaque pose produit le même GLB sur les trois parcours |
| [500 apparences distinctes](place.txt), Mesa logiciel, 720 × 480, deux fils d’exécution | Première préparation progressive en 119 passes, soit 5,84 s sur cet hôte. Retour à la vue large en une passe |

Ces mesures isolent des calculs. Elles ne donnent pas la consommation électrique du Galaxy S25 FE. Pour la mesurer, [power.py](../../android/power.py) relève le compteur du téléphone entier hors charge. Répéter chaque parcours à luminosité, température initiale et réseau comparables. Mesurer séparément l’accueil, les promenades et l’export vidéo. La réception avec deux téléphones, le microphone physique et la température après une utilisation prolongée restent à contrôler sur matériel.

## Reproduire les contrôles

Les [instructions de compilation](../../README.md#développement) précisent les dépendances. Les tests de l’émulateur utilisent exclusivement un appareil Android 11 jetable de GitHub Actions. Ils installent la 3.0.0 puis la mise à jour sans désinstallation.

```bash
./android/build.sh
./android/test-apk.sh
cargo test --locked --release --manifest-path native/Cargo.toml --lib crowd::tests::measure_simulation -- --ignored --nocapture
cargo run --locked --release --manifest-path native/Cargo.toml --example cost
EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 cargo run --locked --release --manifest-path native/Cargo.toml --example capture -- --assets android/build/stage --out /tmp/ma-place --size 420x350 --verify --crowd-unique
```
