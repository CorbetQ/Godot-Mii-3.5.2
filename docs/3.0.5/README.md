# Rendu rétro sur Android

Les [cinq thèmes](../3.0.4/README.md) et leurs [musiques](../3.0.4/musique.md) s’activent dans **Réglages → Graphismes → Style visuel**. Le correctif 3.0.5 concerne le rendu des portraits et des décors.

## Même scène, cinq consoles

Rendus du moteur Rust sur Google SwiftShader 4.0.0.1, OpenGL ES 3.0, à 640 × 360 pixels. Ces images isolent le rendu 3D de la vue Android et permettent d’inspecter chaque palette.

| NES | Super NES |
|---|---|
| ![NES](nes.png) | ![SNES](snes.png) |
| **Game Boy** | **Virtual Boy** |
| ![Game Boy](gb.png) | ![Virtual Boy](vb.png) |

### Nintendo 64

![Nintendo 64](n64.png)

## Ce que les captures ont révélé

Au premier démarrage, le menu peut apparaître pendant que le pilote compile les shaders. Une fois la première image de la scène affichée, l’émulateur Android 11 montrait encore un décor noir sur NES, un visage magenta sur SNES et une image noire sur Game Boy. Le défaut suivait les lectures de palettes dans des tableaux de constantes indexés par le shader. Le même programme sur Mesa produisait les couleurs attendues.

Le [shader de sortie](../../native/src/render/finish.frag) choisit désormais les teintes par conditions et calcule les deux motifs de tramage sur une grille de 4 × 4. Le [décor](../../native/src/render/studio.frag) sélectionne directement les lignes des nuages et des étoiles. Sur Mesa, les cinq PNG de référence à 640 × 360 restent identiques octet par octet après le correctif.

Le [contrôle sur émulateur](../../android/smoke.py) attend le portrait, vérifie le ciel et la peau pour le Mii de test NES et SNES, compte les quatre tons de la Game Boy et du Virtual Boy, puis vérifie la couleur des menus et la mise en lecture de chaque banque. La comparaison locale et le test Android n’évaluent pas la fidélité acoustique sur un haut-parleur physique.
