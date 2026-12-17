# Mii Plaza 2.1.6 · Comparaisons visuelles

## Enlever le fard sans modifier le regard

Dans **Atelier → Yeux → Fard**, touche **Transparent**. Pour retrouver la couleur mémorisée, touche **Avec fard**. Les pastilles choisissent une nouvelle couleur et réactivent le fard. La première pastille rétablit le fard par défaut. **Plus** ouvre le nuancier. Les modèles sans zone de fard gardent leur apparence.

| Avec fard | Transparent |
| --- | --- |
| ![Fard violet](couleur.png) | ![Peau visible sous le fard masqué](transparent.png) |

Dans les trois éditeurs classiques, touche **Atelier +** pour accéder directement à la liste des détails de l’œil.

La transparence s’applique au pigment. Sur les yeux de la collection Île, le rouge du masque localise le fard, le vert le blanc de l’œil et le bleu l’iris. Le trait noir reste visible. Sur les anciens maquillages mixtes, le moteur distingue aussi la couleur des joues. Le rendu à l’écran et les textures de peau exportées en 3D suivent le même réglage.

Les champs facultatifs `eyeshadow` et `hide_eyeshadow` sont conservés dans le fichier et le QR Plaza. Les anciennes fiches restent lisibles. Sur le modèle classique `Eye_20`, le fard par défaut prend la même teinte brune que les yeux Île. L’ancienne teinte cyan peut être rétablie dans le nuancier. Les 88 octets de CharInfo ne contiennent pas ces options propres à Plaza. Une conversion vers la console ne les transporte donc pas.

## Comprendre l’estimation de stockage

| Disque connu, RAM absente | Espace disque inconnu |
| --- | --- |
| ![Estimation sur disque](disque.png) | ![Mesure impossible et jauge vide](indisponible.png) |

Le test de gauche simule **14,79 Gio disponibles, 8 Mii actifs, 2 dans la corbeille et 2 Gio à réserver**. Les fiches sont fictives. Leur taille influence le résultat. Cette capture ne mesure pas un téléphone réel et ne garantit pas que la mémoire vive suffira pour ouvrir autant de fiches.

Android mesure le disque avec StatFs. Pour la mémoire, l’application consulte le service système, puis le nombre et la taille des pages physiques, puis le plafond mémoire du processus Java. Elle tient compte des copies temporaires, du cache et des projets. Quand les deux budgets sont connus, le plus petit s’applique. Le total est arrondi à la centaine inférieure avant de déduire les Mii existants, corbeille comprise.

Si la mémoire reste inconnue, l’écran indique **Estimation sur disque**. Si le disque est illisible, la jauge reste neutre. Un espace effectivement insuffisant après réservation affiche zéro place. Aucun de ces cas ne supprime les Mii.

## Neuf styles sur le même Mii

Les captures ont été produites dans Godot en 432 × 768, avec les mêmes traits et les animations désactivées. Les images de référence ont servi à comparer les formes, les couleurs et la lumière. Les décors sont dessinés par le moteur de Plaza. Les réglages adaptent le rendu à un téléphone tactile et ne simulent pas le matériel complet des consoles.

### NES

Référence visuelle retenue pour ce style — [Super Mario Bros. 3](https://raw.githubusercontent.com/libretro-thumbnails/Nintendo_-_Nintendo_Entertainment_System/master/Named_Snaps/Super%20Mario%20Bros.%203%20%28USA%29.png).

Les aplats du ciel et les liserés noirs séparent chaque plan. Les collines basses, les cadres carrés à double filet et les repères de couleur suivent cette logique. Le personnage est échantillonné sur une grille de 128 colonnes pour 432 unités de largeur. La palette commune contient 25 couleurs.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![NES avant](nes-avant.png) | ![NES après](nes-apres.png) | ![NES dans la bibliothèque](nes-bibliotheque.png) |

### SNES

Référence visuelle retenue pour ce style — [Super Mario World](https://raw.githubusercontent.com/libretro-thumbnails/Nintendo_-_Super_Nintendo_Entertainment_System/master/Named_Snaps/Super%20Mario%20World%20%28USA%29.png).

Les collines bleues portent de grands reflets ovales et des ombres en damier. Les boutons ont un socle mauve et une zone réservée au titre. La lumière passe par quatre paliers et la palette utilise des rampes encodées sur cinq bits par composante, avec un plafond de 256 couleurs.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![SNES avant](snes-avant.png) | ![SNES après](snes-apres.png) | ![SNES dans la bibliothèque](snes-bibliotheque.png) |

### Game Boy

Référence visuelle retenue pour ce style — [Super Mario Land 2](https://raw.githubusercontent.com/libretro-thumbnails/Nintendo_-_Game_Boy/master/Named_Snaps/Super%20Mario%20Land%202%20-%206%20Golden%20Coins%20%28USA%2C%20Europe%29.png).

Les silhouettes se lisent grâce aux quatre valeurs du motif tramé. Les arbres s’abaissent derrière le Mii pour en détacher les bras. Les quatre tons sont teintés de vert olive. Les textes ont leur propre grille plus fine.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![Game Boy avant](gb-avant.png) | ![Game Boy après](gb-apres.png) | ![Game Boy dans la bibliothèque](gb-bibliotheque.png) |

### N64

Référence visuelle retenue pour ce style — [Super Mario 64](https://raw.githubusercontent.com/libretro-thumbnails/Nintendo_-_Nintendo_64/master/Named_Snaps/Super%20Mario%2064%20%28USA%29.png).

Les aplats de lumière changent d’une facette à l’autre. Les arbres polygonaux, le chemin et la roche mouchetée donnent de la profondeur. L’éclairage des modèles utilise une source principale, les sprites interpolent trois échantillons sur une grille de 32 × 32 au plus, et le rendu 3D applique une trame ordonnée avant réduction en RVB 5 bits.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![N64 avant](n64-avant.png) | ![N64 après](n64-apres.png) | ![N64 dans la bibliothèque](n64-bibliotheque.png) |

### Mii Channel

Référence visuelle retenue pour ce style — les deux captures de la Chaîne Mii fournies par le propriétaire.

Le verre gris-bleu des commandes et le fond vert d’eau rappellent les panneaux arrondis de l’éditeur. Un dégradé turquoise indique le choix actif. La lumière du portrait réchauffe les ombres et élargit le reflet des cheveux.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![Mii Channel avant](wii-avant.png) | ![Mii Channel après](wii-apres.png) | ![Mii Channel dans la bibliothèque](wii-bibliotheque.png) |

### Mii 3DS

Référence visuelle retenue pour ce style — la capture de l’éditeur 3DS fournie par le propriétaire.

Le damier turquoise se courbe près des bords. La barre de catégories verticale et le cadre orange reprennent la hiérarchie observée entre les deux écrans. La lumière sépare les volumes par un palier plus marqué. Le rendu du portrait utilise une quantification RVB 5/6/5.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![Mii 3DS avant](3ds-avant.png) | ![Mii 3DS après](3ds-apres.png) | ![Mii 3DS dans la bibliothèque](3ds-bibliotheque.png) |

### Mii Wii U

Référence visuelle retenue pour ce style — la capture de l’éditeur Wii U fournie par le propriétaire.

Le bandeau vert brillant, les touches jaunes et la sélection citron délimitent les outils. Une lumière chaude au bord du visage et une bande satinée légèrement granuleuse sur la chevelure accentuent la courbure.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![Mii Wii U avant](wiiu-avant.png) | ![Mii Wii U après](wiiu-apres.png) | ![Mii Wii U dans la bibliothèque](wiiu-bibliotheque.png) |

### Virtual Boy

Référence visuelle retenue pour ce style — [Mario’s Tennis](https://raw.githubusercontent.com/libretro-thumbnails/Nintendo_-_Virtual_Boy/master/Named_Snaps/Mario%27s%20Tennis%20%28Japan%2C%20USA%29.png).

Le profil des collines apparaît en pointillés au-dessus des lignes de fuite. Le personnage utilise un contour lumineux, des ombres tramées et quatre intensités de rouge, noir compris. Le téléphone présente une seule vue, sans stéréoscopie.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![Virtual Boy avant](vb-avant.png) | ![Virtual Boy après](vb-apres.png) | ![Virtual Boy dans la bibliothèque](vb-bibliotheque.png) |

### Nintendo Switch

Référence visuelle retenue pour ce style — [le menu HOME présenté par Nintendo](https://www.nintendo.com/jp/hardware/detail/switch/img/09-local-feature/local-feature-pic.png).

Une double bordure cyan suit la tuile ciblée. Le bandeau affiche l’heure du téléphone. Les raccourcis circulaires et les fonds unis laissent les six commandes accessibles en portrait. Un léger contre-jour détache les cheveux du fond neutre.

| 2.1.5 | 2.1.6 | Bibliothèque 2.1.6 |
| --- | --- | --- |
| ![Nintendo Switch avant](switch-avant.png) | ![Nintendo Switch après](switch-apres.png) | ![Nintendo Switch dans la bibliothèque](switch-bibliotheque.png) |

## Vérifications reproductibles

- `mobile/tests/storage.gd` simule les mesures absentes, la réserve et le calcul avec la corbeille.
- `mobile/tests/console_styles.gd` lit les pixels du masque avant et après transparence. Il contrôle aussi le blush dans la texture exportée, les anciens fichiers, l’annulation, le nombre de couleurs et l’exclusion des QR du filtre.
- Sur le personnage de test, le mode N64 passe de 6 718 à 2 624 triangles visibles. La réduction dépend de la coiffure et des accessoires.
- Les tests graphiques tournent sous OpenGL avec rendu logiciel. Ils ne mesurent ni la cadence ni la mémoire réelle d’un Galaxy S25 FE.
