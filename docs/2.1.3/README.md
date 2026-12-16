# Les rendus de Mii Plaza 2.1.3

Les captures ont été produites dans Godot 4.7.2 avec le même brouillon. Le style graphique se choisit dans **Réglages → Affichage → Styles graphiques**.

| NES | SNES | Game Boy | N64 |
|---|---|---|---|
| ![Contour noir et couleurs franches](home1.png) | ![Ombres colorées et ciel en paliers](home2.png) | ![Personnage et interface en quatre tons](home3.png) | ![Maillage réduit et sol à damier](home4.png) |

| Choix du style | Place Mii | Atelier 3DS |
|---|---|---|
| ![Sélecteur des styles avec aperçu](styles.png) | ![Place avec les Mii et les raccourcis](home5.png) | ![Aperçu en haut et grille des yeux en bas](editor6.png) |

### Atelier Mii Channel

![Onglets et grille des nez en paysage](wide5.png)

### Atelier Mii Wii U

![Bandeau vert et grille des sourcils en paysage](wide7.png)

### Rendu et vérifications

Les aperçus 3D sont composés sur fond transparent. Un filtre prend un échantillon par case et dessine le trait externe sur les pixels transparents voisins. La grille de référence fait 144 colonnes sur NES, 192 sur SNES et 108 sur Game Boy pour les 432 unités de largeur de l’application. Cela donne des pixels de 3, 2,25 et 4 unités. Les grilles sont ajustées aux vignettes et aux images exportées. Les textes gardent une grille plus fine et la taille tactile des boutons reste indépendante de la grille. Les images des QR échappent à la conversion de palette.

Les deux tables de couleurs RVB sont générées avec `python tools/console_palettes.py`. Chaque combinaison RVB 5/5/5 correspond à l’entrée la plus proche dans la palette cible. La Game Boy utilise directement quatre niveaux de luminosité. Les trois modes reprennent les couleurs et la lisibilité des jeux de plates-formes de leur époque, sans émulation des cycles vidéo.

En N64, le moteur réduit la résolution des anneaux du corps classique et regroupe les sommets des pièces compatibles avant le rendu. Le cache des maillages originaux reste intact. Le visage garde son support pour éviter de décaler les yeux et la bouche. Une seule source principale éclaire le personnage et les textures de vêtements utilisent une grille de 32 × 32.

Le test `mobile/tests/console_styles.gd` est aussi exécuté par `android/test-apk.sh` sur les ressources de l’APK. Il mesure les palettes, compare le nombre de triangles, teste l’accès aux pages, l’annulation et la sortie de l’Atelier, puis vérifie la restauration de Studio Rouge. Les nombres de triangles et de couleurs visibles varient selon le Mii et la scène.

La police Jersey 10 est distribuée sous [licence SIL OFL](../../mobile/art/Jersey-OFL.txt).

### Studio photo

| NES | SNES | Game Boy |
|---|---|---|
| ![Le parc en mode NES](photo1.png) | ![Le parc en mode SNES](photo2.png) | ![Le parc en mode Game Boy](photo3.png) |

Le Studio calcule les contours du personnage sur un fond transparent avant de les superposer au décor. L’ombre de contact suit le Mii sur le sol lorsqu’on le déplace. Les photos ci-dessus ont été exportées en PNG à 1 080 × 1 080 pixels.
