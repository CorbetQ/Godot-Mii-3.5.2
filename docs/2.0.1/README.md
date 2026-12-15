# Mii Plaza 2.0.1 · Reflets doux et textiles

[Rapport illustré et mesures (PDF)](matieres.pdf) · [Version Android](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/tag/v2.0.1)

Les captures ci-dessous viennent des ressources des deux APK publics, chargées dans Godot 4.7.2 avec le même cadrage, le même éclairage et les mêmes modèles. Le moteur tourne sur ordinateur avec Mesa llvmpipe. Les résultats visuels et les temps de rendu sur un téléphone peuvent varier.

| 2.0.0 | 2.0.1 |
| --- | --- |
| ![Frange, ancien reflet](frange-avant.png) | ![Frange, reflet diffus et granuleux](frange.png) |
| ![Tête inclinée en 2.0.0](inclinaison-avant.png) | ![Reflet sur le sommet en 2.0.1](inclinaison.png) |
| ![Barbe rousse en 2.0.0](barbe-avant.png) | ![Barbe rousse mate en 2.0.1](barbe.png) |
| ![Quadrillage de la laine en 2.0.0](laine-avant.png) | ![Mailles du pull en 2.0.1](laine.png) |

## Comment le rendu fonctionne

Les 131 maillages Hair1 fournissent des tangentes. Le shader les projette dans le plan de la surface. Il calcule ensuite l’écart entre cette direction et la bissectrice lumière–caméra. On obtient un reflet transversal qui se déplace avec la tête. Une petite texture de bruit en niveaux de gris module exclusivement ce reflet. Elle reste fixée aux coordonnées locales, même quand la coiffure est retournée. La barbe conserve une réponse plus mate. La couverture des masques est appliquée une seule fois.

La peau et les vêtements conservent les trois valeurs principales du cel-shading. La normale géométrique pilote les contours des ombres. Le relief fin agit sur la lumière réfléchie. La composante spéculaire combine distribution GGX, visibilité de Smith approchée et Fresnel de Schlick. Les pics sont comprimés pour l’affichage mobile. Les joues reçoivent une légère teinte chaude. Cette approximation artistique ne simule ni chaque fibre ni la diffusion de la lumière sous la peau.

Les six cartes RGBA de 256 × 256 regroupent les pentes du relief dans les canaux rouge et vert, une variation de pigment dans le bleu et la rugosité dans l’alpha. Le grain des reflets utilise une septième carte monochrome de 128 × 128. Les résolutions réduites sont préfiltrées. Les matériaux réutilisent un cache plafonné à 256 entrées. Les articulations et motifs personnalisés gardent leurs propres paramètres.

## Barre rétractable

Les commandes fermées sont masquées et désactivées. Le cadre limite le dessin pendant la transition. Une fois ouverte, la barre réserve 48 unités d’interface supplémentaires à la poignée. Les vues de test simulent un écran de 591 × 1 280 avec une zone réservée de 67 pixels en bas. La poignée système d’Android ne figure pas sur ces captures Godot.

| État | 2.0.0 | 2.0.1 |
| --- | --- | --- |
| Repliée | ![Onglets sous la limite](repliee-avant.png) | ![Poignée seule](repliee.png) |
| Ouverte | ![Bouton recouvert](ouverte-avant.png) | ![Bouton dégagé](ouverte.png) |

## Reproduire les contrôles

Depuis la racine du dépôt, avec Godot 4.7.2 et un affichage OpenGL disponible, utiliser les commandes suivantes. La première régénère les textures déterministes déjà incluses dans les sources. Les sorties de test utilisent une bibliothèque isolée.

```bash
godot --headless --path mobile --script "$PWD/tools/bake_surfaces.gd"
godot --headless --path mobile --import
export PLAZA_TEST=1
export PLAZA_CAPTURES="$(mktemp -d)"
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --path mobile --script res://tests/materials.gd
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --path mobile --script res://tests/preferences.gd
```

La commande `android/test-apk.sh chemin/vers/MiiPlaza-2.0.1.apk` vérifie les ressources extraites de l’APK. Pour comparer les versions publiques, extraire le répertoire `assets` de chaque APK, compresser son contenu à la racine d’un ZIP puis passer ce ZIP à `--main-pack` avec le chemin absolu de `mobile/tests/materials.gd`. La variable `PLAZA_COMPARE=bench` active la mesure de quatre scènes en rotation.
