# Mii Plaza 3.0.2 • Rendu et partage

[Étude des neuf consoles et sources](consoles.md) · [Génération et lecture des QR](qr.md) · [Notes de version](../releases/3.0.2.md)

## Essayer les réglages

Dans **Réglages → Graphismes**, choisis **Normal** ou **Élevé**, puis le style. Active **Post-traitement** pour ajuster l’éclat en Satin ou en Cel-shading. Le réglage initial vaut 65 sur 100. En Cel-shading, la largeur du trait va de 0 à 200 %. Le réglage 0 conserve les aplats et supprime le contour ajouté. **Réinitialiser le rendu** restaure les valeurs par défaut. Le mode Éco privilégie les aplats et coupe les effets coûteux.

Les formats PAL et NTSC modifient la hauteur de la grille de référence sur Wii, Nintendo 64, NES et Super NES. Les modes GamePad ou portable et téléviseur de la Wii U et de la Switch changent la définition maximale. Une fenêtre plus petite peut donc produire deux images identiques. La limite d’images par seconde se règle séparément. Le cadrage s’adapte à la fenêtre et les yeux restent ronds.

## Comparer à cadrage constant

Les deux séries proviennent de l’exécutable de capture de Mii Plaza sur Mesa llvmpipe 25.0.7, OpenGL ES 3.2, à 600 × 510 pixels. La colonne de gauche utilise la version 3.0.1, commit `11e48ef`. Les images sont les PNG directs du moteur. Ouvre une image pour examiner ses pixels à taille réelle.

| 3.0.1 | 3.0.2 |
|---|---|
| ![Ancien cel-shading avec une zone granuleuse sur la joue](avant-style-cel.png) | ![Quatre zones de lumière et trait sur la silhouette](style-cel.png) |
| ![Ancien Satin](avant-style-satin.png) | ![Reflet cuivré, verrière et lumière latérale](style-satin.png) |
| ![Ancien profil Nintendo 64](avant-style-n64.png) | ![Facettes, grille basse définition et tramage N64](style-n64.png) |
| ![Ancienne place au coucher du soleil](avant-crowd-fountain.png) | ![Reflets de la fontaine, lampes, vitres et ombres au sol](crowd-fountain.png) |

### Vues des autres consoles

| NES | Super NES | Game Boy | Virtual Boy |
|---|---|---|---|
| ![NES](style-nes.png) | ![Super NES](style-snes.png) | ![Game Boy](style-gb.png) | ![Virtual Boy](style-vb.png) |

| Chaîne Mii | Mii 3DS | Mii Wii U | Switch |
|---|---|---|---|
| ![Chaîne Mii](style-wii.png) | ![Mii 3DS](style-3ds.png) | ![Mii Wii U](style-wiiu.png) | ![Switch](style-switch.png) |

## Changements mesurables

- **Éclat.** Pour chaque pixel de l’image, on calcule le plus grand canal RVB moins le plus petit, puis on fait la moyenne, sur 255. Le portrait Satin passe de 40,96 à 59,60. Le cel-shading passe de 45,00 à 65,54. La place autour de la fontaine passe de 92,38 à 98,51. Cette mesure inclut le décor. Elle décrit l’écart entre les canaux, sans prédire les préférences ni la colorimétrie de l’écran du téléphone.
- **Couleurs rétro.** Le portrait de référence utilise 10 couleurs en NES et 36 en Super NES, contre 9 et 307 auparavant. La Super NES applique des rampes en BGR555. Les profils Game Boy et Virtual Boy conservent quatre valeurs distinctes chacun. Le nombre de couleurs d’un portrait varie avec les traits choisis.
- **Géométrie.** Le modèle de départ passe de 5 526 à 3 784 triangles en Nintendo 64, soit 31,5 % de moins. Des indices supplémentaires réutilisent les sommets du modèle complet pour 18 360 octets sur ce personnage. La simplification protège le masque du visage et les bords des textures. La forme de certains cheveux très clairs peut laisser apparaître de petits points sur le bord des mèches. L’export 3D garde la géométrie complète.

## Ce qui change dans le moteur

Le rendu Satin renforce le contraste entre la lumière principale, le ciel et la lumière réfléchie. La passe de finition limite le gain de couleur à la marge commune des trois canaux pour conserver les teintes déjà saturées. Le halo haute qualité utilise huit prélèvements sur deux rayons. Les ombres de contact, les reflets des vitrines et les variations de l’eau sont calculés dans les shaders de la place.

Le cel-shading prend la normale géométrique avant l’ajout des microtextures. Trois seuils dessinent quatre zones. La contribution des ombres portées diminue en lumière rasante pour éviter les stries de la mâchoire. Le trait est tracé du côté proche des ruptures de profondeur. Le contraste entre un sourcil imprimé et la peau ne suffit donc pas à créer un trait parasite.

Au lancement, Android présente le premier tampon avant la compilation des shaders. Le profil Satin dispose de programmes plus courts. Les variantes dédiées aux autres styles sont compilées lors de leur première utilisation dans un contexte graphique, puis conservées en mémoire jusqu’à sa fermeture. La vérification sur émulateur attend la présence du portrait avant de mesurer le coût de l’accueil.

La place et l’Atelier partagent le même calcul de grille. Le cache des habitants éloignés tient compte du style et du passage en Éco. Les vignettes de la bibliothèque incorporent les préférences dans leur clé de cache. Le plafond de calcul reste de 1,2 million de pixels pour la place et de 3,4 millions pour les portraits avec post-traitement. Les modes rétro lisent directement les cellules de la grille et évitent les passes de halo et d’occlusion modernes.

## Vérification reproductible

Depuis la racine du dépôt, après installation des [outils de construction](../../README.md#développement), avec Pillow pour les contrôles d’image, exécuter les commandes suivantes.

```sh
bash android/build.sh
bash android/test-apk.sh
export EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1
cargo run --locked --manifest-path native/Cargo.toml --example capture -- \
  --assets android/build/stage --out /tmp/plaza-302 --size 600x510 --verify --matrix --crowd
python3 native/tests/retro.py
```

Le contrôle de l’APK relit les ressources extraites, vérifie les trois bibliothèques natives et rejoue les captures. Le script rétro vérifie quinze cas, dont un portrait transparent et une plage en mode Éco. Les tests de session vérifient l’enregistrement des options, leurs bornes, le retour aux valeurs par défaut et le passage d’un style à l’autre.

Les essais locaux couvrent 78 tests Rust, le banc de simulation des 500 habitants exécuté séparément et 47 tests JVM. Le parcours Android vérifie aussi la mise à jour depuis la 3.0.1, l’ouverture du QR agrandi et les deux retours. Son résultat est consultable dans [GitHub Actions](https://github.com/CorbetQ/Godot-Mii-3.5.2/actions/workflows/android.yml).

Les profils sont des interprétations graphiques. Les limites de sprites par ligne, le signal analogique, les écrans stéréoscopiques et les cadences des consoles ne sont pas émulés. Les mesures de consommation, de chauffe et de fréquence sur Galaxy S25 FE, ainsi que la lecture par les caméras physiques des consoles, restent à effectuer.

**Paquet public.** L’APK signé 3.0.2 fait 88 590 979 octets, soit 49 152 octets supplémentaires par rapport à la 3.0.1. Le contrôle local compare 3 376 ressources extraites aux originaux de production et vérifie ARM64, ARMv7 et x86-64. La musique personnelle et les outils de production restent hors du paquet.
