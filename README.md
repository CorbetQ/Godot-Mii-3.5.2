# Mii Plaza pour Android

Crée des Mii en 3D, organise tes collections et échange des portraits entre amis. L’application fonctionne en français, hors connexion et sans compte. Projet indépendant et non affilié à Nintendo.

**[Télécharger Mii Plaza 1.1.1](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/tag/v1.1.1)** · Android 8 ou plus récent · ARM64, ARMv7 et x86-64 · OpenGL ES 3

Les huit modèles de départ ont de nouveaux visages. Le cel-shading dessine les ombres par paliers sur la peau, les cheveux et les vêtements. Le studio propose cinq décors 3D et un fond transparent. Les 18 looks du dressing sont personnalisables.

[Notes de version](docs/releases/1.1.1.md) · [Audit ergonomique et captures de la 1.1.0](docs/ergonomie/README.md)

## Installation

Installer `MiiPlaza-1.1.1.apk` directement sur la version précédente, sans désinstaller l’application. Une sauvegarde de la bibliothèque est disponible dans les réglages.

Dès la première ouverture, les visages utilisent les modèles et les textures de Godot-Mii-3.5.2. Les 589 maillages et les 248 textures sont intégrés à l’APK. La place, l’atelier, le dressing, les fiches, les photos et l’arcade utilisent le même rendu hors ligne. Aucun ZIP à importer. Le corps et les vêtements restent ceux de Plaza.

<p>
<img src="docs/screens/accueil.png" width="29%" alt="La place et ses raccourcis">
<img src="docs/screens/atelier.png" width="29%" alt="L’atelier et sa palette">
<img src="docs/screens/bibliotheque.png" width="29%" alt="Les modèles de départ">
</p>

![Atelier en paysage](docs/screens/paysage.png)

<p>
<img src="docs/screens/ajuster.png" width="29%" alt="Les cinq réglages des yeux">
<img src="docs/screens/nuancier.png" width="29%" alt="Le nuancier des yeux">
<img src="docs/screens/accessoires.png" width="29%" alt="Essai d’une casquette en 3D">
</p>

## Dressing

Depuis la place ou l’atelier, ouvrir **Dressing**. Choisir l’un des 18 ensembles de **Looks** ou associer 12 hauts, 12 bas et 12 paires de chaussures. Faire tourner le personnage du doigt et toucher **Zoom** pour vérifier les détails. Les pastilles des onglets de pièces permettent de teindre le tissu et les finitions. Pour lier de nouveau le haut à la couleur du profil, choisir **Hauts → Suivre la couleur préférée**.

Dans **Motif**, partir d’un des six modèles ou dessiner sur la grille de 12 × 12 cases. Choisir une des quatre encres, activer **Miroir** pour un dessin symétrique ou **Remplir** pour colorier une zone. Les flèches permettent d’annuler ou de rétablir les modifications.

**Looks → Mémoriser** conserve la tenue avec ses couleurs et son motif dans **Mes tenues**. Les 12 emplacements sont communs à tous les Mii de la bibliothèque. **Appliquer la tenue** revient à l’atelier. Toucher **Enregistrer** pour conserver le Mii habillé.

<p>
<img src="docs/ergonomie/nouveautes.png" width="30%" alt="Deuxième page du catalogue">
<img src="docs/ergonomie/modeles.png" width="30%" alt="Les modèles de motifs">
<img src="docs/ergonomie/mes-tenues.png" width="30%" alt="Tenue mémorisée pour un autre Mii">
</p>

## Studio photo

Choisir **Décors** pour passer de la plage au parc, aux toits de la ville, au studio ou à l’espace, débloqué à cinq étoiles. Le damier représente le fond transparent. Dans **Personnages**, toucher le prénom pour sélectionner un sujet, puis utiliser les flèches pour lui attribuer un autre Mii. Glisser le sujet actif dans l’image. **Effets** regroupe la lumière, les filtres, les cadres, les étoiles, le retardateur et la résolution. Un filtre coloré est suspendu sur le fond transparent.

<p>
<img src="docs/ergonomie/studio1.png" width="35%" alt="Sélecteur et aperçu de la plage">
<img src="docs/ergonomie/decors.png" width="32%" alt="La ville au crépuscule">
</p>

## Musique

Dans **Réglages → Importer une musique**, choisir un fichier MP3 ou Ogg Vorbis de 32 Mio maximum. Le morceau joue en boucle. Utiliser **Musique** sur la place pour mettre en pause ou reprendre, ou **Par défaut** dans les réglages pour retirer la copie importée et revenir au morceau intégré. Le fichier d’origine reste intact. La musique personnelle reste sur cet appareil et ne figure ni dans les QR ni dans la sauvegarde de la bibliothèque.

La version publique du code joue la mélodie Plaza quand aucun morceau n’est fourni. Pour une compilation locale avec un morceau par défaut, placer le MP3 dans `mobile/art/default.mp3` avant l’import Godot. Le MP3 et son fichier d’import sont ignorés par Git. Une première installation active la musique et une mise à jour conserve le réglage de l’utilisateur.

## Mode d’emploi

* Dans **Atelier**, glisser sur le visage pour tourner, pincer pour zoomer ou utiliser les boutons + et −. Les flèches jaunes parcourent les modèles. **Ajuster** regroupe les curseurs disponibles pour le trait choisi. Les boutons + et − de chaque ligne modifient la valeur d’un cran. En paysage, les catégories passent à gauche. **Fixer** exclut une catégorie de la création aléatoire. Le profil contient le prénom, le surnom, la personnalité et l’anniversaire facultatif.
* Ouvrir **Plus** pour voir toutes les teintes ou toucher la couleur en haut à droite du nuancier pour en créer une. Les yeux, les cheveux, les sourcils, les lèvres, les lunettes et la pilosité proposent chacun 100 teintes. Les indices sont conservés dans le fichier CharInfo. Les palettes suivent les indices du script Godot d’origine.
* Dans l’onglet du corps, choisir **Tenue** pour ouvrir le dressing ou **Access.** pour essayer une casquette ou un bonnet. Le couvre-chef reprend la couleur du haut.
* Dans **Bibliothèque**, toucher un modèle pour en faire une copie. La fiche de chaque avatar enregistré permet de modifier, dupliquer, nommer une collection, ajouter aux favoris, partager ou mettre à la corbeille. Sélectionner **Corbeille** pour restaurer.
* Dans **Partage**, choisir un avatar par sa fiche ou passer de l’un à l’autre avec les flèches. Le format `.miiplaza` et le QR Plaza conservent les réglages personnalisés, y compris les informations de profil. Vérifier ces informations avant l’envoi. Le fichier `.charinfo` de 88 octets conserve les traits compatibles et un nom de 10 unités UTF-16. Les tenues et couleurs libres sont propres à Plaza. Le QR Plaza est lisible dans cette application. Les QR 3DS et Wii U standards sont pris en charge en lecture seule. La caméra est facultative.
* Dans **Studio photo**, changer de sujet avec son nom et changer d’avatar avec les flèches. Faire glisser le sujet actif sur la scène. Composer une photo avec un à huit personnages, des poses, cinq décors, un fond transparent, du texte, des cadres et des étoiles. Les PNG mesurent 1080 ou 2160 pixels de côté. Android 8 et 9 utilisent le sélecteur de fichiers, les versions plus récentes enregistrent dans Images/Mii Plaza.
* Dans **Arcade**, retrouver le portrait, retourner les paires ou guider son personnage vers les bulles bleues. Les niveaux facile, normal et expert donnent respectivement 5, 10 et 15 étoiles par victoire. L’espace, le nœud et le thème or se débloquent à 5, 10 et 20 étoiles.
* Dans **Réglages**, sauvegarder la bibliothèque avant une désinstallation. Le fichier JSON contient aussi les tenues mémorisées, les records, les préférences et le brouillon. Une restauration remplace les données locales après confirmation.

La disposition en paysage et l’accès aux réglages s’inspirent du [Piip Maker de PocketPass](https://github.com/Hinoaaaaaf212/pocketpass-release) et du [Studio Mii de la Wii U](https://www.nintendo.co.jp/support/manual/wiiu/hardware/miistudio/pdf/manual_haaj.pdf). Le code de cet atelier et les nouveaux accessoires ont été créés pour Plaza.

## Vérification des portraits

[Audit des modèles et textures](docs/audit/README.md) · [Comparatif avant et après correction](docs/audit/comparaison.png) · [Inventaire des 837 fichiers](docs/audit/inventaire.csv)

## Développement

Le projet historique Godot 3.5.2 est conservé à la racine. Lire [son README](docs/GodotMii-original.md). Ouvrir **mobile/project.godot** dans Godot 4.7.2 pour le projet mobile. Le lecteur de portraits reconnaît le dossier local du fork en mode éditeur et vérifie les empreintes des fichiers. Les fonctions natives de QR, du sélecteur de documents et de partage nécessitent Android.

Le point d’entrée est `mobile/main.tscn`. Le script principal pilote les écrans. Les scripts AvatarData et Store traitent les données, Stage, Portrait, Puppet et Body le rendu et Arcade les jeux. Le module Kotlin est dans `android/`. Il communique avec Godot via le singleton Plaza et le signal `received`.

Pour construire sous Linux, prévoir JDK 17, Android SDK 36, Build Tools 35.0.0 et 36.1.0, Godot 4.7.2, curl et unzip. Définir `JAVA_HOME` et `ANDROID_HOME`, puis lancer depuis la racine du fork.

```bash
./android/build.sh
```

Le script vérifie l’AAR de Godot, importe le projet, teste les fichiers historiques, crée les données du jeu, exécute les tests Kotlin et construit la version release avec Gradle 8.11.1. La version sans signature se trouve dans `android/build/outputs/apk/release/`. Pour une version installable avec la clé dédiée, fournir les chemins absolus `PLAZA_KEYSTORE` et `PLAZA_PASSWORD_FILE` avant la commande. L’alias est `plaza`. Garder ces fichiers hors du dépôt. Le script produit alors l’APK signé et SHA256SUMS dans `android/build/`.

Tests visuels avec un affichage OpenGL disponible et un espace de données temporaire.

```bash
cd mobile
godot --headless --import
godot --headless -s tests/check.gd
XDG_DATA_HOME="$(mktemp -d)" PLAZA_TEST=1 godot --audio-driver Dummy --script tests/smoke.gd
XDG_DATA_HOME="$(mktemp -d)" PLAZA_TEST=1 godot --audio-driver Dummy --script tests/wardrobe.gd
```

La compilation vérifie les empreintes des 837 fichiers de portraits dans l’APK. Pour vérifier le démarrage et le rendu avec les données exportées, lancer `./android/test-apk.sh` à la racine du dépôt après la compilation. Ce test nécessite aussi zip, unzip et un affichage OpenGL. Il utilise un dossier de données vierge pour chaque scénario. Les suites couvrent aussi les interactions, la mise en page et les six exports du studio. Pour régénérer les vignettes après une modification des décors, exécuter `godot --audio-driver Dummy --script tests/thumbnails.gd` dans `mobile`, puis réimporter le projet.

Les deux images QR de `android/src/test/resources/` sont des exemples synthétiques. Elles représentent Milo et Lina et ont été générées avec le module de référence d’Arian Kordi. Les essais sur de vraies consoles restent à faire.

## Crédits

Les maillages et les textures de visage proviennent des deux dossiers AFLResHigh_2_3 du projet [Godot-Mii-3.5.2 de Timiimiimii](https://github.com/Timiimiimii/Godot-Mii-3.5.2). Merci à son auteur. Le dépôt d’origine ne précise pas de licence générale. Vérifier les droits applicables avant de redistribuer les ressources.

* [Godot Engine](https://godotengine.org/license/) sous licence MIT, [avis tiers](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt).
* Police Nunito de Google Fonts sous [SIL OFL 1.1](mobile/art/OFL.txt), instances statiques 670 et 850.
* [ZXing](https://github.com/zxing/zxing), [JourneyApps](https://github.com/journeyapps/zxing-android-embedded), AndroidX et Kotlin sous Apache 2.0.
* Conversion en lecture seule adaptée en Kotlin du [module QR d’Arian Kordi](https://github.com/ariankordi/nwf-mii-cemu-toy/tree/530b3633bebd25354dd152bfa99fa25cbd88e15b/assets/js/qr), [licence zlib](android/QR-LICENSE.md).
* Références de conception consultées dans les manuels [Wii U](https://www.nintendo.co.jp/support/wiiu/pdf/wiiu_emanual.pdf) et [Mii Studio](https://www.nintendo.co.jp/support/manual/wiiu/hardware/miistudio/pdf/manual_haaj.pdf). Les signes distinctifs de leurs titulaires restent leur propriété.
