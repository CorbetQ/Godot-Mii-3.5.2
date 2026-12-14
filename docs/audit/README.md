# Audit des portraits et des ressources

Les 39 profils fournis par le projet Godot ont été rendus avant et après correction. **Les 39 se rapprochent du rendu de référence** dans cette mesure de face, avec les fichiers du fork chargés. L’erreur moyenne absolue des canaux rouge, vert et bleu passe de **51,79 à 9,35 sur 255**, une réduction de 81,9 %. Cette mesure ne quantifie ni la qualité artistique ni la fidélité des corps ou des animations.

![Même profil dans chaque colonne. Référence adaptée, ancien rendu puis nouveau rendu.](comparaison.png)

[Résultats des 39 profils](ecarts.csv) · [Inventaire du pack par fichier](inventaire.csv)

## Sources et méthode

| Source | Contrôle effectué |
|---|---|
| [Godot-Mii-3.5.2, b6b930e](https://github.com/Timiimiimii/Godot-Mii-3.5.2/tree/b6b930e52239d2b481ee58d3dc158b78873e7b0f) | Comparaison des empreintes, maillages, textures, palettes, unités et rendu de la scène MiiHead. |
| [Plaza avant correction, 070458b](https://github.com/CorbetQ/Godot-Mii-3.5.2/tree/070458b83aa2fb61bd3956ec637de671f654bd6a) | Lecture directe des mêmes fichiers CharInfo avec Godot 4.7.2. |
| [PocketPass, dépôt de publication](https://github.com/Hinoaaaaaf212/pocketpass-release/tree/3a81fb0fff04ad73fdede0c0518b3cba7c286349) | Inventaire public, captures de [l’éditeur](https://pocketpass.xyz/assets/thor-piip-bottom.webp) et de [l’aperçu](https://pocketpass.xyz/assets/thor-piip-top.webp). |
| [PocketPass v0.2.8-beta](https://github.com/Hinoaaaaaf212/pocketpass-release/releases/tag/v0.2.8-beta) | Lecture de la liste des fichiers de l’APK officiel et vérification de son empreinte SHA-256. Aucune ressource PocketPass intégrée dans Plaza. |

**Référence adaptée.** Dans une copie temporaire du projet amont, la scène originale ne démarrait pas seule. Un shader externe manque et les chemins Amiimal/Fur et Mouth/MouthSprite sont absents. Seuls les appels à ces éléments externes et la partie animation du jeu hôte ont été écartés. Le nœud HeadSet a été remis à l’échelle unitaire pour avoir le même cadrage. Les fonctions de dessin des têtes et les fichiers sources du dépôt n’ont pas été remplacés dans le fork.

Les captures utilisent une caméra orthographique de taille 95 à la position (0, 32, 100), un éclairage directionnel et un fond uni, à 256 × 256 pixels. Les deux moteurs utilisent Mesa en rendu logiciel. On retient les pixels du rendu de référence dont au moins une composante diffère du fond de plus de 12 unités. Pour chaque profil, on fait la moyenne des différences absolues par canal sur cette zone. On moyenne ensuite les 39 résultats, avec le même poids par fichier, y compris les exemples présents dans les deux dossiers. Le masque ne pénalise pas un dépassement hors silhouette. Un angle différent, l’anticrénelage ou l’éclairage peuvent modifier le résultat.

## Constats et corrections

| Élément | Défaut observé avant correction | Correction ou limite |
|---|---|---|
| Archive | Plusieurs GLB homonymes dans des dossiers incompatibles pouvaient faire disparaître la tête. | Filtrage des deux dossiers AFLResHigh, validation des empreintes à la lecture et modèle intégré de secours. |
| Yeux | Des pupilles blanches, des sclères teintées et une rotation uniforme. | Le vert détermine le blanc et le bleu la couleur de l’iris. La rotation dépend du modèle et du pivot interne. |
| Sourcils | Étirement et inclinaison indépendants du modèle. | Les 28 angles de référence et le pivot interne sont utilisés. |
| Cheveux | L’indice 8 produisait du turquoise au lieu du noir. La hauteur ne suivait pas la forme du crâne. | Palette CharInfo, décalage selon les 12 formes et texture des coiffures avec couvre-chef. |
| Bouche | Des lèvres blanches pouvaient ressembler à des dents. | Couleurs séparées pour les deux lèvres et les dents. L’étirement vertical reste modifiable dans Plaza. |
| Lunettes | Deux décalcomanies épousaient le visage et se déformaient au lieu de rester sur une monture. | Le maillage Glass_0 porte deux verres symétriques, avec hauteur et taille réglables. |
| Nez | Contour incomplet, indépendant du volume. | Association de chaque contour au maillage Noseline et au volume lorsqu’il existe. Les types 0 et 2 n’ont pas de volume source. |
| Peau | Maquillage et rides projetés sur le mauvais support. | Projection symétrique sur le crâne et correction des 10 teintes de peau. |
| Barbe et moustache | Les types 4 et 5 cherchaient des GLB absents. | Trois barbes en relief et deux en texture. Correction de la taille des moustaches et des grains de beauté. |
| QR classiques | Les indices des palettes 3DS et Wii U étaient interprétés comme des couleurs CharInfo. | Conversion à la lecture et assertions sur deux QR synthétiques. Les consoles physiques restent à tester. Réimporter depuis le QR d’origine si une ancienne copie s’affiche mal. |
| Vignettes | Une demi-monture ou une couche isolée ne montrait pas le résultat sur le visage. | Prévisualisation du portrait pour lunettes, moustache, nez, maquillage, lignes, forme et cheveux. |

## Couverture et écarts restants

Le catalogue compte **589 GLB et 248 PNG** uniques par nom, validés et décodés dans Godot. Les quatre doublons sous `New folder` sont exclus. Les variantes Hair2, Forehead2 et Cap2 sont contrôlées mais ne sont pas sélectionnées par le moteur de portraits, comme dans la fonction _MakeHair du dépôt initial. L’indice 30 sans maillage Hair1 est une coupe sans cheveux. Les éléments d’indice 132 sont hors de la plage de coiffures proposée de 0 à 131. Les sources Blender, PSD, caches d’import et ressources du jeu hôte ne sont pas des choix supplémentaires du catalogue.

**PocketPass.** L’APK vérifié porte l’empreinte `a52c2a538f01455a7d83272ffcc8848a7efbfaffd94df142f507170f86190e16`. Ses 30 SVG d’éditeur et son fond incluent huit catégories, neuf pictogrammes de réglage et cinq de vêtements. On y trouve deux scènes de corps, six fichiers de tenues, un mannequin et un squelette. Les ressources du visage sont regroupées dans `AFLResHigh_2_3.dat` (4 541 632 octets). Les fichiers C# de construction des têtes présents dans cette version ne contiennent qu’un octet. Impossible d’en déduire une correspondance exacte des indices, du placement ou des shaders. Aucun score de ressemblance avec PocketPass n’est revendiqué.

**Corps et vêtements.** Le projet Godot utilise notamment MiiBody.glb et un squelette. Plaza construit un seul corps paramétrique à partir de sections de maillage, avec quatre hauts, six choix d’accessoires dont un choix vide et quatre poses. Il manque des coupes de corps, le réglage indépendant des bas et des chaussures et un ajustement des chapeaux à chaque coiffure. Vérifier en priorité les volumes latéraux sur les coiffures longues et le contact front-cheveux. Plum, Fer et Zluuuue présentent les écarts de couleur résiduels les plus élevés dans le corpus.

**Rendu intégré.** L’APK seul et les jeux utilisent les personnages procéduraux de Plaza. Ils proposent notamment 12 coiffures, 6 variantes d’yeux, 4 sourcils, 6 nez et 5 bouches. Le pack local ouvre le catalogue étendu pour les portraits statiques. Les vignettes du pack, les modèles procéduraux et le dessin des pictogrammes ne sont pas interchangeables. Les anciens profils gardent leurs indices, mais la correction de la palette change leur rendu. Les couleurs personnalisées explicites restent prioritaires.

**Autres ressources.** Les pictogrammes, les décors 2D et les sons de Plaza sont dessinés ou synthétisés par le projet. Les polices et licences sont conservées dans mobile/art et android/src/main/res/raw. Les pistes audio, voix et éléments de boutique de PocketPass n’ont pas été repris. La comparaison chiffrée est limitée aux portraits fixes. Elle ne couvre pas tous les assemblages possibles, le comportement en mouvement, les profils extrêmes ni un téléphone physique.

## Contrôles reproductibles

Depuis le répertoire mobile avec Godot 4.7.2, les commandes ci-dessous vérifient le catalogue, les conversions et le chargement du pack. La génération des tables lit le script local de référence. Elle ne télécharge aucun fichier.

```bash
python3 tests/calibrate.py
python3 tests/inventory.py
godot --headless --import
godot --headless -s tests/assets.gd
godot --headless -s tests/check.gd
PLAZA_TEST_PACK=/chemin/fork.zip XDG_DATA_HOME="$(mktemp -d)" PLAZA_TEST=1 godot --audio-driver Dummy --script tests/smoke.gd
```

Pour refaire la comparaison des 39 portraits, utiliser un clone avec historique, un affichage OpenGL sous Linux, NumPy et Pillow. Depuis le répertoire de son choix, exécuter `GODOT3=/chemin/godot3 GODOT4=/chemin/godot4 python3 /chemin/du/fork/docs/audit/compare.py`. Le script utilise des copies temporaires des trois révisions et écrit `mesures.csv` dans le dossier courant. Utiliser Godot 3.5.2 et 4.7.2 pour se rapprocher de ces mesures.
