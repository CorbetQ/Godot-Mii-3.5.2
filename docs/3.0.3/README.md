# Les cinq styles rétro de Mii Plaza 3.0.3

Dans **Réglages → Graphismes**, sélectionne un des cinq styles rétro, puis règle **Définition rétro**. Le choix reste en mémoire quand tu changes de style. **Sprite** est activé à la première utilisation et après la mise à jour si la préférence n’existait pas.

| Mini · gros pixels | Sprite · par défaut | Écran · plus de détails |
|---|---|---|
| ![SNES Mini](mini.png) | ![SNES Sprite](sprite.png) | ![SNES Écran](ecran.png) |

Sur ces trois vues SNES du même Mii, le cadre mesure 500 × 500 pixels. Chaque point du dessin en occupe respectivement 7 × 7, 6 × 6 et 3 × 3. Écran convient particulièrement aux lunettes fines et aux visages éloignés.

## Même caméra, même Mii

Les captures ont été produites par le moteur Rust sur Mesa OpenGL ES, à 600 × 510 pixels. La version précédente allouait au portrait la totalité du cadre de référence de la console. L’échelle Sprite traite le personnage comme un élément du décor.

| Profil | 3.0.2 | 3.0.3 en Sprite |
|---|---|---|
| NES | ![NES avant](nes-avant.png) | ![NES après](nes-apres.png) |
| Super NES | ![SNES avant](snes-avant.png) | ![SNES après](snes-apres.png) |
| Game Boy | ![Game Boy avant](gb-avant.png) | ![Game Boy après](gb-apres.png) |
| Virtual Boy | ![Virtual Boy avant](vb-avant.png) | ![Virtual Boy après](vb-apres.png) |
| Nintendo 64 | ![Nintendo 64 avant](n64-avant.png) | ![Nintendo 64 après](n64-apres.png) |

## Combien de pixels dessinent le Mii ?

Les trois premières colonnes chiffrées indiquent les plafonds de calcul du portrait au format de référence NTSC ou portable. Les deux dernières donnent la grille utilisée pour une vue du corps sur une surface de 648 × 360 pixels.

| Profil | Mini | Sprite | Écran | 3.0.2 | 3.0.3 en Sprite |
|---|---:|---:|---:|---:|---:|
| NES | 56 × 48 | 80 × 72 | 256 × 224 | 256 × 142 | 72 × 40 |
| Super NES | 80 × 72 | 112 × 96 | 256 × 224 | 256 × 142 | 108 × 60 |
| Game Boy | 48 × 40 | 64 × 56 | 160 × 144 | 160 × 89 | 59 × 33 |
| Virtual Boy | 88 × 56 | 128 × 80 | 384 × 224 | 384 × 213 | 108 × 60 |
| Nintendo 64 | 128 × 96 | 192 × 144 | 320 × 240 | 320 × 178 | 162 × 90 |

La grille est ajustée au cadrage. Pour la NES en Sprite, 648 ÷ 80 impose un agrandissement d’au moins 8,1. Le moteur passe à 9 sur les deux axes. Les bords absorbent les éventuels pixels excédentaires. Les colonnes restent de largeur constante, notamment au niveau des yeux. Le mode PAL augmente le nombre de lignes disponibles pour les profils concernés et laisse le rythme des animations Android inchangé.

Sur la Plaza, les plafonds Mini et Sprite sont multipliés par 1,5 pour les profils 2D et 1,25 pour la Nintendo 64. Ils restent fixes pendant les déplacements. À très grande distance, ou en Mini, les traits les plus fins peuvent disparaître.

## Lumière, palettes et contours

- **NES** regroupe les couleurs du décor par zones de 16 × 16 points et sépare les teintes de peau, des vêtements et du trait. Un contour extérieur d’un point préserve les petites mains.
- **Super NES** utilise des ombres colorées, des paliers plus nombreux sur les fonds et une grille de cinq bits par composante. Le ciel et les reflets des cheveux restent distincts.
- **Game Boy** répartit les valeurs claires et foncées sur quatre tons. Le profil relève la luminosité des bleus saturés pour que le haut se distingue du pantalon.
- **Virtual Boy** associe un fond noir, trois intensités de rouge et des lignes de fuite. Le contour devient lumineux sur les fonds sombres.
- **Nintendo 64** quantifie les normales au sommet et interpole la lumière sur les triangles. Le filtrage à trois points et le tramage ordonné 4 × 4 précèdent l’affichage en 15 bits. Une contrainte de déplacement des sommets protège les mèches proches du crâne.

Les quatre styles 2D intègrent quatre échantillons des traits du visage avant la réduction de palette. Le moteur traite les contours, les palettes et le tramage à la résolution de la grille, puis recopie chaque case sans interpolation. L’interface et les QR gardent leur définition de lecture.

Mini et Sprite sont des choix artistiques. Écran reprend des modes vidéo de référence. Ces profils reproduisent des indices visuels sur téléphone. Les limites de sprites par ligne, le balayage analogique et la stéréoscopie du Virtual Boy restent hors simulation. Voir [les références techniques par console](../3.0.2/consoles.md).

## Contrôles reproductibles

Depuis la racine du dépôt, après préparation des ressources Android avec `android/build.sh`, avec Rust, Mesa EGL et Pillow installés, exécuter les commandes suivantes.

```sh
cargo test --locked --manifest-path native/Cargo.toml
python3 native/tests/retro.py
```

Le contrôle de 30 rendus mesure le pas horizontal et vertical à partir de chaque transition de couleur du PNG. Il vérifie aussi la prémultiplication de la transparence et les palettes. Il couvre portraits, fonds transparents et plage en 420 × 350, puis les trois niveaux en 319 × 449 avec le réglage PAL. Le portrait de contrôle en Sprite donne 10 couleurs opaques sur NES, 23 sur SNES, 4 sur Game Boy, 4 sur Virtual Boy et 257 sur Nintendo 64. Ces nombres dépendent du sujet et du fond.

Les captures proviennent du rendu logiciel Mesa. Elles ne mesurent ni la consommation ni la fidélité colorimétrique de la dalle d’un téléphone physique.

Pour cette version, 80 tests Rust et 47 tests unitaires Android ont réussi en local. Le test de mesure CPU, désactivé par défaut, ne fait pas partie de ce total. Les mêmes contrôles de grille et de couleur ont également réussi sur 45 vues du comparatif et de la Plaza. Sur un portrait de contrôle à 420 × 350, les sept styles hors de cette sélection rétro présentent au maximum un niveau d’écart sur 255 par composante entre les deux versions.
