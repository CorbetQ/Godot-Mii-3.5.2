# Neuf profils de rendu pour Mii Plaza 3.0.2

Sur un même portrait, la silhouette, la couleur de la peau et les yeux donnent de meilleurs repères qu’un filtre uniforme sur la capture. La NES impose des groupes de couleurs locaux. La N64 associe une silhouette économe en sommets à des textures filtrées. La Wii U peut dessiner un reflet continu sur une mèche sans en détailler chaque cheveu.

Cette étude distingue les caractéristiques documentées du matériel, les configurations courantes et les choix artistiques de Mii Plaza. Les captures des éditeurs Mii fournies pour le projet guident ces choix. Elles ne révèlent ni les shaders internes, ni le nombre de triangles des modèles, ni les réglages exacts des matériaux.

## Lire les chiffres

| Profil | Grille de référence pour une image | Ce qui marque le portrait |
|---|---|---|
| NES | 256 × 240 | Petits groupes de couleurs contrastées, encre sombre |
| Super NES | 256 × 224 en mode 1 courant | Ombres colorées en paliers, reflets plus nuancés |
| Game Boy originale | 160 × 144 | Quatre valeurs, détails tracés sur la grille |
| Virtual Boy | 384 × 224 par œil | Noir profond, trois intensités rouges |
| Nintendo 64 | 320 × 240 courant | Facettes, ombrage interpolé, interpolation triangulaire des textures |
| Wii | 640 × 480 pour un mode 60 Hz courant | Volumes arrondis, ombre diffuse et reflet compact |
| Nintendo 3DS | 400 × 240 par œil en stéréo, 320 × 240 en bas | Traits francs sur un petit écran |
| Wii U | GamePad 854 × 480, TV jusqu’en 1080p | Reflet satiné étendu et ombre douce |
| Nintendo Switch | Dalle 1280 × 720, TV jusqu’en 1080p sur les modèles compatibles | Arêtes propres, couleurs franches, séparation fine des matières |

La grille de calcul, la taille du tampon image et le signal envoyé à l’écran peuvent différer. Les téléviseurs analogiques rognent parfois les bords et étirent le signal sur une surface 4:3. Les nombres de lignes PAL et NTSC incluent aussi des périodes sans image visible. En entrelacé, deux trames forment une image complète. Une fréquence de balayage de 60 Hz ne garantit donc pas 60 images complètes distinctes par seconde.

Sur téléphone, conserver le rapport largeur/hauteur du cadrage permet de garder les yeux ronds, y compris en portrait. Les valeurs du tableau décrivent les consoles. La [sélection du profil et de la cible de rendu](../../native/src/render.rs) adapte la grille au cadre disponible. Les [matériaux](../../native/src/render/avatar.frag) et la [passe finale](../../native/src/render/finish.frag) interviennent à deux moments différents. La réduction de palette agit après l’éclairage. Elle ne peut à elle seule modifier la forme d’un menton ou la densité d’un maillage.

### Grilles maximales de Mii Plaza

Les sélections 60 Hz et 50 Hz désignent ici des cadrages de référence. Elles laissent la cadence réelle du téléphone et des animations inchangée. Le moteur garde des pixels carrés et adapte la définition au cadre.

| Profil | Cadrage 60 Hz | Cadrage 50 Hz |
|---|---|---|
| NES | 256 × 224 recadré | 256 × 240 complet |
| Super NES | 256 × 224 | 256 × 239 avec lignes supplémentaires |
| Nintendo 64 | 320 × 240 | 320 × 288 en FPAL |
| Wii | 640 × 480 | 640 × 528 |

Les profils Game Boy, Virtual Boy et 3DS prennent respectivement pour repères 160 × 144, 384 × 224 et 400 × 240. Pour la Wii U, le choix porte sur le GamePad à 854 × 480 ou la TV à 1920 × 1080. Pour la Switch, il porte sur l’écran portable à 1280 × 720 ou la TV à 1920 × 1080. Ces valeurs orientent l’adaptation du portrait, sans forcer une mise à l’échelle de l’écran Android entier.

## Tuiles et sprites

Un sprite matériel est un petit élément positionné à l’écran. Un seul personnage peut en consommer plusieurs. Les limites par ligne concernent les éléments qui croisent une même ligne horizontale. Dans Mii Plaza, simuler leur disparition pourrait effacer un œil ou une paire de lunettes. Les profils privilégient la lisibilité et la palette. Ils n’émulent pas les dépassements de la mémoire des sprites (OAM).

### NES et Famicom

- **Signal.** Le PPU produit 256 × 240 pixels. Une capture ramenée à 224 lignes peut correspondre à un recadrage de huit lignes en haut et en bas. La Famicom japonaise et la NES nord-américaine tournent autour de 60,10 Hz, la NES PAL européenne autour de 50,01 Hz. La conversion du signal composite et les bits d’accentuation influent sur les teintes. Les 64 codes de base ne correspondent pas à 64 couleurs RVB uniques.
- **Construction.** Les tuiles de 8 × 8 utilisent deux bits par pixel. Dans le cas courant, quatre zones de 16 × 16 se partagent un octet d’attributs. Chaque zone choisit une des quatre sous-palettes de fond. Les sprites ont quatre autres sous-palettes. Avec trois entrées opaques par banque et un fond commun, on obtient au plus 25 couleurs distinctes sans changement en cours de balayage. Un sprite mesure 8 × 8 ou 8 × 16. L’OAM en contient 64 et le PPU en retient jusqu’à huit par ligne.
- **Adaptation.** La passe finale estime la teinte au centre des blocs de fond de 16 × 16. Elle réserve des teintes neutres à l’encre et aux points lumineux des visages. Le choix de banque du personnage suit la couleur du pixel. Un vrai sprite garderait la même banque sur toute sa surface.

Sources — [PPU][nesppu] · [recadrage][nescrop] · [sélection par ligne][nesspr2] · [attributs][nescolor] · [palettes][nespal] · [sprites][nesspr] · [horloges et variantes][nesvid].

### Super NES et Super Famicom

- **Signal.** En mode 1, 256 × 224 constitue une cible courante. Les deux familles vidéo acceptent 224 ou 239 lignes actives. En balayage progressif, on compte 262 lignes au total au Japon et en Amérique du Nord pour environ 60 Hz, contre 312 en PAL à environ 50 Hz. Conserver une même fenêtre de 224 lignes peut produire des bordures plus grandes en PAL. Les modes 5 et 6 peuvent atteindre 512 colonnes. L’entrelacement permet 448 ou 478 lignes actives.
- **Construction.** Le mode 1 associe deux plans à quatre bits par pixel et un à deux bits. La mémoire CGRAM compte 256 entrées de 15 bits, soit 32 niveaux par canal. Les additions, soustractions et modes de couleur directe étendent les possibilités au-delà de cette table. Les sprites disposent de huit banques de quinze couleurs opaques et d’un index transparent. Deux limites interviennent parmi les 128 sprites déclarés, avec au plus 32 sprites puis 34 fragments de huit pixels de large par ligne. Le mode 7 transforme un plan par calcul affine. Les puces de cartouche comme le Super FX ont d’autres capacités.
- **Adaptation.** Huit rampes de quinze paliers arrondis à la précision BGR555 font évoluer la teinte des ombres vers celle des hautes lumières. Cette approximation conserve les nuances des joues. Elle ne reconstruit pas les plans de tuiles originaux.

Sources — [plans et modes][snes] · [registres][snestime] · [balayage][snesreg2] · [couleurs][snespal] · [mélange][snescol] · [sprites][snesspr] · [architecture et extensions][cosuper-nintendo].

### Game Boy originale

- **Écran.** Les modèles DMG japonais, européens et américains utilisent 160 × 144 pixels à environ 59,73 Hz. Chaque image occupe 154 lignes de 456 cycles de point à 4 194 304 Hz. Les variantes Pocket changent notamment le rendu de la dalle. Le Super Game Boy dépend de la console hôte et la Game Boy Color dispose de palettes couleur distinctes.
- **Construction.** Le fond et la fenêtre utilisent la table BGP à quatre valeurs. Les objets ont deux tables OBP0 et OBP1 avec l’index zéro transparent. Les objets de 8 × 8 ou 8 × 16 sont limités à 40 entrées et dix par ligne. Le processeur graphique compose des tuiles sans source lumineuse 3D.
- **Adaptation.** La luminance sélectionne quatre verts olive. Ces verts évoquent le LCD réfléchissant sous un éclairage donné. La machine encode des niveaux. Le contour sombre et le tramage ordonné aident à lire les mèches et les joues avec quatre valeurs.

Sources — Pan Docs, [caractéristiques][gblcd] · [balayage][gb] · [palettes][gbpal] · [objets][gbspr].

### Virtual Boy

- **Écran.** Deux colonnes de 224 LED rouges et des miroirs oscillants forment chacune une image de 384 × 224 à 50 Hz. Ce fonctionnement est propre à l’afficheur des appareils japonais et nord-américains. La fréquence de 50 Hz est indépendante du PAL.
- **Construction.** Deux bits par pixel permettent le noir et trois intensités de rouge réglables. Le VIP traite jusqu’à 32 fenêtres appelées *Worlds*, des tuiles de 8 × 8 et une OAM de 1 024 objets. Quatre palettes concernent les fonds et quatre les objets. La charge dépend du travail pour les deux yeux. Le total d’objets déclarables n’indique pas combien de sprites apparaîtront sur chaque ligne. Les décalages de parallaxe et les transformations de plans créent du relief, avec possibilité de dessin logiciel supplémentaire.
- **Adaptation.** Sur un seul écran, la passe finale emploie les valeurs rouges 0, 85, 170 et 255. Un liseré lumineux sépare le sujet du fond sombre. Cet espacement régulier est un choix de contraste pour le téléphone. Il ne reproduit ni la persistance des LED ni la vision binoculaire.

Source — Rodrigo Copetti, [Virtual Boy Architecture][covirtual-boy], sections consacrées aux afficheurs, aux palettes et au VIP.

## Géométrie, textures et lumière

À partir de la N64, le portrait et les éléments 2D peuvent partager un moteur de rasterisation. Les limites de sprites par ligne des anciennes consoles perdent leur pertinence. Le coût d’une image dépend notamment des transformations de sommets, des surfaces redessinées, des accès aux textures et des effets. Un nombre commercial de polygones par seconde ne donne aucune limite fiable de triangles par Mii. Pour viser 60 images par seconde, toute la scène dispose d’environ 16,7 ms par image, contre 33,3 ms à 30 images par seconde.

### Nintendo 64

- **Sortie.** Le manuel de `osViSetMode` distingue les modes NTSC, MPAL et PAL en 320 × 240 ou 640 × 480 entrelacé à haute résolution. Le mode FPAL étendu passe à 320 × 288 ou 640 × 576 entrelacé. Le Japon et l’Amérique du Nord utilisent le NTSC, le Brésil le PAL-M à cadence proche du NTSC et l’Europe le PAL à 50 Hz. Le VI peut redimensionner et filtrer le tampon.
- **Géométrie.** Le RSP exécute un microcode pour les transformations et, couramment, l’éclairage aux sommets. Le RDP interpole les couleurs sur le triangle, combine textures et teintes, puis peut traiter brouillard, profondeur et couverture des bords. Une silhouette anguleuse peut donc coexister avec un dégradé lisse sur la joue.
- **Textures.** La TMEM de 4 Kio peut contenir 2 048 texels de 16 bits, par exemple 64 × 32, avant autres allocations. Les palettes, niveaux de détail et chargements successifs influent sur la place utile. Les huit descripteurs de tuile partagent cette mémoire. En filtrage courant, trois texels du voisinage 2 × 2 contribuent suivant la diagonale. Sur un tampon de 16 bits, le tramage évite des marches trop franches à cinq bits par composante. Le VI peut en atténuer la trace. Des tampons 32 bits existent aussi.
- **Adaptation.** Un [maillage simplifié](../../native/src/render/gpu.rs) réduit les triangles. Le [calcul par sommet](../../native/src/render/avatar.vert) produit l’éclairage Gouraud. Les normales de facettes contribuent davantage sur les vêtements et les cheveux que sur la peau. Le filtre choisit trois texels avec des poids à cinq bits fractionnaires, sur un niveau de texture visant 32 pixels de côté. L’atlas regroupant les traits du visage dispose de 256 pixels pour préserver les yeux et la bouche. Ce choix dépasse la TMEM d’origine. La quantification finale utilise le motif 4 × 4 *Magic Square* dans la grille interne. La passe de sortie conserve l’alpha nécessaire à Android. Pour contrôler le relief, regarder le bord d’une frange de trois quarts, puis un dégradé sur une joue. Le premier révèle le maillage, le second le tramage.

Sources — Nintendo, [modes vidéo][n64manual3] · [textures du RDP][n64dev] · [mélange et couverture][n64manual] · [tramage][n64dither] · [VI][n64vi] · [architecture, TMEM et filtrage][conintendo-64].

### Wii et Chaîne Mii

- **Sortie.** Les configurations de référence de libogc incluent 640 × 480 à 60 Hz en NTSC au Japon et en Amérique du Nord, ainsi que des modes européens à 60 Hz. En PAL à 50 Hz, le mode `TVPal528Int` emploie 640 × 528. Dans `TVPal576IntDfScale`, un rendu de 640 × 480 est copié sur 576 lignes. Le grand écran anamorphique modifie les proportions de présentation sans exiger davantage de colonnes dans le tampon.
- **Matériaux.** GX propose notamment RGB8 avec profondeur 24 bits, RGBA6 avec profondeur 24 bits et RGB565 avec profondeur 16 bits en anticrénelage multisample. Le moteur de transformation peut employer huit lumières. Le mélangeur TEV combine les couleurs de sommets, les textures et les constantes sur un maximum de seize étapes avec huit emplacements de textures. Ces possibilités suffisent à produire une ombre, un reflet stylisé et une teinte de matière distincte dans un même dessin.
- **Direction visuelle.** Dans les vues de la Chaîne Mii fournies, les mèches forment de grandes masses, avec un reflet localisé et un front lumineux. Le shader associe un éclairage diffus interpolé depuis les sommets à un éclat additif chaud évoquant le TEV. Il réduit cet éclat sur la peau et préserve le masque des traits du visage.

Sources — libogc, [modes vidéo][wiiv] · [formats, lumières et TEV][wiilib] · [architecture de la Wii][cowii] · [origine de la chaîne GX][cogamecube].

### Nintendo 3DS et éditeur Mii

- **Écrans.** Sur la 3DS originale, l’écran supérieur de 800 × 240 affecte 400 × 240 à chaque œil en stéréo. L’écran tactile fait 320 × 240. Les variantes XL agrandissent la surface. La gamme 2DS présente une vue plane. La région du système ne change pas la grille de ces écrans.
- **Matériaux.** Le PICA200 programme le traitement des sommets et confie la couleur finale à des unités configurables. Citro3D expose six combinateurs de textures et jusqu’à huit lumières avec des tables de réponse. Les textures peuvent utiliser RGBA8, RGB565, ETC1 ou ETC1A4 entre autres. Le tampon d’affichage BGR8 par défaut de libctru est un autre choix, indépendant du format d’une texture. Calculer deux vues augmente le travail de géométrie et de remplissage.
- **Direction visuelle.** Deux courbes de diffusion et un liseré froid évoquent les tables de réponse du PICA200. Un dégradé court et un reflet simple sur la frange résistent mieux au petit format. Les 320 colonnes correspondent à la surface de commandes de l’éditeur.

Sources — [fiche Nintendo, PDF][nintendo3dsc] · [architecture et variantes][co3ds2] · [tampons][3dsfb] · [textures][picatex] · [combinateurs][picaenv] · [lumières][picalights].

### Wii U et éditeur Mii

- **Sortie.** La dalle du GamePad comporte 854 × 480 pixels. La fiche japonaise indique des sorties TV 480i, 480p, 720p, 1080i et 1080p. L’API GX2 distingue les cibles GamePad et TV et les modes de sortie. Le même écran 1080p peut afficher un jeu calculé à une définition inférieure. Déduire la résolution de l’éditeur du seul câble HDMI serait incertain.
- **Matériaux.** Le GPU Latte de famille Radeon prend en charge les programmes de sommets, de géométrie et de pixels. Les formats GX2 incluent RGBA8 normalisé et sRGB, ainsi que des textures compressées BC1 à BC3. La précision des gradients dépend de toute la chaîne de lecture, d’éclairage et d’écriture. Le traitement simultané du téléviseur et du GamePad dépend du nombre de vues réellement calculées.
- **Direction visuelle.** Les références montrent un large bandeau satiné courbe sur les cheveux bruns. Le mode de qualité élevée ajoute un grain fixé dans les coordonnées locales du modèle, uniquement à l’intérieur du reflet. La barbe reçoit un éclat atténué. La zone claire doit suivre l’orientation du volume quand la tête tourne. Un point blanc fixe ferait penser à du plastique verni.

Sources — [sorties Nintendo Japon][wiiujp] · [dalle du GamePad][drchw] · [Latte][wiiu2] · [modes et surfaces GX2][wiiugx] · [programmes graphiques][wiiuproc].

### Nintendo Switch de première génération

- **Sortie.** Les écrans LCD, OLED et Lite comptent 1280 × 720 pixels. Les versions compatibles avec le mode TV permettent jusqu’à 1920 × 1080 en HDMI. La Lite reste portable. Les différences de contraste OLED/LCD et de réglage du téléviseur influencent le résultat perçu. La région ne définit pas la palette ni la grille de calcul.
- **Matériaux.** Le processeur Tegra dispose de shaders programmables. Les formats exposés par deko3d incluent RGBA8 normalisé, RGBA8 sRGB et plusieurs formats BC. Une image 1080p représente 2,25 fois les pixels d’une image 720p. Le coût des effets plein écran suit davantage ce rapport que celui des animations ou des sommets.
- **Direction visuelle.** Une lumière enveloppante neutre et un reflet de grande fenêtre sur les matières dures distinguent les montures du visage. Le masque des traits reçoit sa propre correction de lumière pour protéger les cils. Vérifier les hautes lumières sur une peau claire et les détails d’une chevelure noire. La saturation seule peut faire perdre les deux.

Sources — [caractéristiques des trois modèles Nintendo][switch] · [étapes de rendu et formats graphiques deko3d][switchdev].

## Cel-shading de Mii Plaza

Le mode illustré possède sa propre direction artistique. Dans la fonction [`illustration`](../../native/src/render/avatar.frag), trois seuils découpent l’éclairage en quatre zones. Ils dépendent de l’orientation générale de la surface. La largeur de transition suit la variation du signal sur les pixels voisins grâce à `fwidth`. Le bord reste net en gros plan et se stabilise quand le personnage rétrécit.

La peau garde une ombre rosée. Les textiles prennent une ombre plus violette. Les ombres portées ont leur propre facteur pour éviter de redécouper la zone déjà sombre sous la frange. Un double trait de lumière suit l’arc des cheveux, avec une intensité réduite sur la barbe. Le reflet des lunettes est plus concentré. Les détails imprimés du visage conservent leur encre, ce qui évite de doubler le contour des sourcils avec un reflet blanc.

## Repères de validation sur téléphone

1. **Figer le sujet et la lumière.** Comparer le même visage de face puis de trois quarts. Inclure les lunettes, une mèche, un vêtement très coloré et deux carnations.
2. **Inspecter les pixels opaques de la scène.** Sur Game Boy, rechercher quatre tons au maximum. Sur Virtual Boy, vérifier que les composantes verte et bleue restent nulles. Pour la NES et la SNES, analyser séparément les fonds et le personnage. Le mélange des pixels semi-transparents avec Android peut ajouter des couleurs à la capture.
3. **Contrôler le mouvement.** Sur un panoramique lent, le tramage doit rester stable dans la grille. Sur N64, vérifier les coutures de textures. Sur les modèles modernes, suivre le mouvement du reflet et l’absence de halo autour des sourcils.
4. **Comparer les cadrages.** Le passage d’une grille à l’autre doit conserver les proportions du visage. En mode portable, vérifier les yeux et la bouche à taille réelle. En mode TV, surveiller le coût des pixels supplémentaires.
5. **Isoler les contrôles fonctionnels.** Vérifier les QR exportés et affichés sur un autre lecteur. Le tramage, les reflets et les contours décoratifs doivent rester hors des modules et de la marge blanche.

Cette grille de vérification décrit les contrôles à effectuer. Les chiffres de débit, de température et d’autonomie nécessitent des mesures sur téléphone avec des scènes et durées identiques.

[nesppu]: https://www.nesdev.org/wiki/PPU
[nescrop]: https://www.nesdev.org/wiki/Overscan
[nesspr2]: https://www.nesdev.org/wiki/PPU_sprite_evaluation
[nescolor]: https://www.nesdev.org/wiki/PPU_attribute_tables
[nespal]: https://www.nesdev.org/wiki/PPU_palettes
[nesspr]: https://www.nesdev.org/wiki/PPU_OAM
[nesvid]: https://www.nesdev.org/wiki/Cycle_reference_chart
[snes]: https://snes.nesdev.org/wiki/Backgrounds
[snestime]: https://snes.nesdev.org/wiki/PPU_registers
[snesreg2]: https://snes.nesdev.org/wiki/Timing
[snespal]: https://snes.nesdev.org/wiki/Palettes
[snescol]: https://snes.nesdev.org/wiki/Color_math
[snesspr]: https://snes.nesdev.org/wiki/Sprites
[cosuper-nintendo]: https://www.copetti.org/writings/consoles/super-nintendo/
[gblcd]: https://gbdev.io/pandocs/Specifications.html
[gb]: https://gbdev.io/pandocs/Rendering.html
[gbpal]: https://gbdev.io/pandocs/Palettes.html
[gbspr]: https://gbdev.io/pandocs/OAM.html
[covirtual-boy]: https://www.copetti.org/writings/consoles/virtual-boy/
[n64manual3]: https://ultra64.ca/files/documentation/online-manuals/man/n64man/os/osViSetMode.html
[n64dev]: https://ultra64.ca/files/documentation/online-manuals/man/pro-man/pro13/13-01.html
[n64manual]: https://ultra64.ca/files/documentation/online-manuals/man/pro-man/pro12/12-07.html
[n64dither]: https://ultra64.ca/files/documentation/online-manuals/man/n64man/gdp/gDPSetColorDither.html
[n64vi]: https://n64brew.dev/wiki/Video_Interface
[conintendo-64]: https://www.copetti.org/writings/consoles/nintendo-64/
[wiiv]: https://raw.githubusercontent.com/devkitPro/libogc/master/libogc/video.c
[wiilib]: https://raw.githubusercontent.com/devkitPro/libogc/master/gc/ogc/gx.h
[cowii]: https://www.copetti.org/writings/consoles/wii/
[cogamecube]: https://www.copetti.org/writings/consoles/gamecube/
[nintendo3dsc]: https://www.nintendo.co.jp/ir/pdf/2010/100929e.pdf
[co3ds2]: https://www.copetti.org/writings/consoles/nintendo-3ds/
[3dsfb]: https://raw.githubusercontent.com/devkitPro/libctru/master/libctru/include/3ds/gfx.h
[picatex]: https://raw.githubusercontent.com/devkitPro/libctru/master/libctru/include/3ds/gpu/enums.h
[picaenv]: https://raw.githubusercontent.com/devkitPro/citro3d/master/source/texenv.c
[picalights]: https://raw.githubusercontent.com/devkitPro/citro3d/master/source/light.c
[wiiujp]: https://www.nintendo.co.jp/hardware/wiiu/specs/index.html
[drchw]: https://wiiubrew.org/wiki/GamePad
[wiiu2]: https://wiiubrew.org/wiki/Hardware/Latte
[wiiugx]: https://raw.githubusercontent.com/devkitPro/wut/master/include/gx2/enum.h
[wiiuproc]: https://raw.githubusercontent.com/devkitPro/wut/master/include/gx2/shaders.h
[switch]: https://www.nintendo.com/us/gaming-systems/switch/tech-specs/
[switchdev]: https://raw.githubusercontent.com/devkitPro/deko3d/master/include/deko3d.h
