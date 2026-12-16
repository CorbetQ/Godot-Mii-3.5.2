# Mii Plaza 2.1.4 · Les thèmes au quotidien

Dans **Réglages → Affichage → Styles graphiques**, choisis un style, puis visite la bibliothèque ou le dressing. Pour revenir à ton ambiance habituelle, choisis **Studio Rouge**. Le style graphique ne change ni les paramètres du Mii ni les octets de son QR.

## Même Mii, même angle, même éclairage

| Studio Rouge | N64 en 2.1.3 | N64 en 2.1.4 |
|---|---|---|
| ![Lina avec les matériaux d’origine](studio.png) | ![Lina avec les joues lisses et la sélection rouge](avant.png) | ![Lina avec une mâchoire facettée, des couettes anguleuses et la sélection jaune](atelier.png) |

Les captures proviennent de Godot 4.7.2 en mode de compatibilité OpenGL, avec un écran de 432 × 900. Le modèle de comparaison utilise le premier Mii de départ, une coiffure à couettes et un haut à manches longues. Le comptage additionne les triangles des maillages visibles de ce Mii sur l’accueil. Les valeurs dépendent de la tenue et des traits choisis.

| Partie | Studio Rouge | N64 en 2.1.3 | N64 en 2.1.4 |
|---|---:|---:|---:|
| Visage | 1 062 | 1 062 | 316 |
| Coiffure et attaches | 2 218 | 844 | 507 |
| Nez | 344 | 344 | 39 |
| Calque des expressions | 288 | 288 | 288 |
| Haut, pantalon et chaussures | 2 386 | 2 266 | 1 322 |
| Mains et cou visibles | 434 | 268 | 162 |
| **Total** | **6 732** | **5 072** | **2 634** |

Le nombre de triangles baisse de **48 %** par rapport au mode N64 précédent et de **61 %** par rapport à Studio Rouge. Cette mesure décrit la géométrie. Le gain de fréquence d’images dépend du téléphone.

## Ce qui rappelle la Nintendo 64

- **Volumes** — Le moteur rapproche les sommets avant de plier le squelette. Il conserve les poids d’un sommet proche du centre de chaque groupe et élimine les triangles dégénérés ou répétés. Sur le visage, les traits animés gardent leur calque courbe. Le mobile peut ainsi afficher des joues anguleuses tout en gardant les sourcils en place.
- **Éclairage** — Une normale par triangle rend les changements de plan visibles quand le Mii tourne. Ce choix artistique accentue le relief. La console savait aussi lisser les couleurs entre sommets et n’imposait aucun nombre fixe de triangles par personnage.
- **Résolution** — Le mode 320 × 240 sert de référence. Sur téléphone, un carré de 432 unités logiques correspond à une grille de 240 × 240 dans la scène. Les grandes vues à l’écran sont calculées à cette échelle, avec agrandissement au plus proche. Les textes et les cibles tactiles gardent leur précision. Les formats d’export conservent leurs dimensions.
- **Textures** — Le processeur graphique de la console disposait de 4 Kio de mémoire locale pour les textures. Une tuile 32 × 32 de 16 bits en occupe 2 Kio. Les vêtements simulent cette grille et interpolent trois texels du triangle le plus proche. Les images sources restent intactes.
- **Couleurs** — Un motif fixe de 4 × 4 pixels précède la quantification à 5 bits par composante RVB dans la scène. Il adoucit les bandes sur les teintes de peau sans bruit aléatoire.

| Place | Studio photo | Poses |
|---|---|---|
| ![Place avec arbres et fontaine à facettes](plaza.png) | ![Scène au crépuscule](photo.png) | ![Articulations et curseurs](poses.png) |

## Les commandes communes

| NES · Accueil | SNES · Réglages | Game Boy · Bibliothèque |
|---|---|---|
| ![Boutons à bord franc](nes.png) | ![Panneaux lilas et typographie pixel](snes.png) | ![Recherche et filtres en quatre tons](gb.png) |

| Mii Channel · Partage | Mii 3DS · Accueil | Mii Wii U · Confirmation |
|---|---|---|
| ![Reflets et cercles de la chaîne](channel.png) | ![Damier turquoise de l’accueil](3ds.png) | ![Choix du sort du brouillon](wiiu.png) |

| N64 · Dressing de nuit | Mii 3DS · Atelier de nuit | Mii Wii U · Bibliothèque de nuit |
|---|---|---|
| ![Dressing bleu nuit](nuit64.png) | ![Atelier sur damier sombre](nuit3ds.png) | ![Bibliothèque vert foncé](nuitu.png) |

Les champs de recherche, les boutons, les curseurs, les sélections, les panneaux et les fenêtres de confirmation partagent les mêmes paramètres de style. Le contraste renforcé désactive les motifs de fond des commandes. Les teintes d’avertissement et les couleurs choisies pour le Mii conservent leur sens. Les sélecteurs de fichiers et les autorisations restent sous le contrôle d’Android.

### Références techniques

[Manuel de programmation, mémoire de textures](https://ultra64.ca/files/documentation/online-manuals/man/pro-man/pro13/13-08.html) · [Modes vidéo de libdragon](https://github.com/DragonMinded/libdragon/blob/trunk/include/display.h) · [Tramage du RDP](https://github.com/DragonMinded/libdragon/blob/trunk/include/rdpq_mode.h) · [Interface vidéo et profondeur de couleur](https://n64brew.dev/wiki/Video_Interface)
