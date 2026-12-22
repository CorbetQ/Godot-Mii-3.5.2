# Cinq alphabets pour l’interface rétro

![Les cinq familles dans les couleurs du thème clair](specimen.png)

Spécimen composé avec FreeType à partir des dix fichiers TrueType fournis. Le titre et la navigation utilisent le gras. La troisième ligne montre le dessin courant des textes explicatifs. Les largeurs et le rendu des pixels peuvent varier avec la densité et la taille de texte choisies dans Android.

| Profil | Famille | Détail à observer |
|---|---|---|
| NES | Plaza Arcade | Fûts épais, A pointu et zéro barré |
| Super NES | Plaza Lagoon | Transitions en petits paliers et boucles plus souples |
| Game Boy | Plaza Pocket | Minuscules condensées et empattements du i |
| Virtual Boy | Plaza Vector | Angles droits et boucles à coins opposés |
| Nintendo 64 | Plaza Summit | Extrémités adoucies et capitales plus larges |

## Sources et provenance

Les dessins des caractères sont originaux et conçus pour Mii Plaza. Toutes les matrices, variantes, règles de tracé et métriques se trouvent dans [le générateur Python](../../../tools/pixel_fonts.py). Les fontes ne reprennent aucun fichier ni alphabet de jeu ou de console. Aucune police tierce n’est utilisée pour fabriquer ces dix fichiers. FontTools et Pillow sont des outils de production, absents de l’APK.

Les [fichiers intégrés](../../../android/src/main/res/font/) contiennent chacun 247 caractères, dont les accents français, les ligatures œ et æ, les flèches et les symboles de commande. Les chiffres ont une largeur fixe pour maintenir les compteurs en place. Android peut utiliser sa police de secours pour les caractères manquants dans les noms personnels.

[PixelType](../../../android/src/main/java/fr/corbetq/plaza/PixelType.kt) applique les fontes locales aux vues Android et coupe le lissage des lettres. Le texte garde les mécanismes de sélection, de lecture assistée et de redimensionnement de la plateforme.

## Reconstruction et contrôle

Depuis la racine du dépôt, dans un environnement Python isolé, installer les dépendances puis comparer la reconstruction aux fichiers intégrés.

```sh
python3 -m pip install fonttools==4.61.1 Pillow==13.0.0
python3 tools/pixel_fonts.py --check
```

Le contrôle compare les octets générés, les caractères attendus, les limites du dessin, les chiffres et les largeurs de libellés de navigation. Pour reconstruire les TTF après modification des matrices et mettre à jour le spécimen, exécuter la commande suivante.

```sh
python3 tools/pixel_fonts.py --specimen docs/3.0.4/polices/specimen.png
```
