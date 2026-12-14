# Mii Plaza pour Android

Crée des avatars en 3D, organise tes collections et échange des portraits entre amis. L’application fonctionne en français, hors connexion et sans compte. Projet indépendant et non affilié à Nintendo.

**[Télécharger Mii Plaza 1.0.0](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/tag/v1.0.0)** · Android 8 ou plus récent · ARM64, ARMv7 et x86-64 · OpenGL ES 3

## Installation

1. Installer `MiiPlaza-1.0.0.apk`. Pour mettre à jour la bêta, conserver l’application déjà installée. Une sauvegarde de la bibliothèque est disponible dans les réglages. Sur Android, autoriser l’installation pour le navigateur ou le gestionnaire de fichiers utilisé.
2. Pour utiliser les portraits du projet d’origine, ouvrir **Réglages → Voir le fork**, puis **Code → Download ZIP** sur GitHub. Sélectionner l’archive intacte dans **Réglages → Charger le ZIP**. Utiliser uniquement des ressources dont on a le droit de se servir.
3. Revenir dans **Atelier**. Le pack reste sur l’appareil. Aucun compte ni serveur de partage n’est nécessaire.

L’APK contient des modèles originaux. Les captures suivantes montrent le rendu Godot avec le dossier local du fork. Les mini-jeux utilisent le rendu intégré. Le dossier de ressources historiques reste séparé de l’APK.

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

Dans **Atelier → Dressing**, choisir l’une des six tenues de l’onglet **Looks** ou associer six hauts, six bas et six paires de chaussures. Faire tourner le personnage du doigt et toucher **Zoom** pour vérifier les détails. Les pastilles en bas permettent de changer les couleurs de chaque pièce et des finitions. Pour lier de nouveau le haut à la couleur du profil, choisir **Haut → Suivre la couleur préférée**.

Dans **Motif**, dessiner sur la grille de 12 × 12 cases. Toucher une des quatre encres, puis **Encre** pour changer sa couleur. Activer **Miroir** pour un dessin symétrique. Les flèches permettent d’annuler ou de rétablir un trait. **Appliquer la tenue** revient à l’atelier avec le nouveau look. Toucher **Enregistrer** pour le garder dans la bibliothèque.

<p>
<img src="docs/screens/looks.png" width="29%" alt="Six tenues prêtes à porter">
<img src="docs/screens/motif.png" width="29%" alt="Dessin en miroir sur le haut">
<img src="docs/screens/tenue.png" width="29%" alt="Aperçu de la tenue personnalisée">
</p>

## Mode d’emploi

* Dans **Atelier**, glisser sur le visage pour tourner, pincer pour zoomer ou utiliser les boutons + et −. Les flèches jaunes parcourent les modèles. **Ajuster** regroupe les curseurs disponibles pour le trait choisi. Les boutons + et − de chaque ligne modifient la valeur d’un cran. En paysage, les catégories passent à gauche. **Fixer** exclut une catégorie de la création aléatoire. Le profil contient le prénom, le surnom, la personnalité et l’anniversaire facultatif.
* Ouvrir **Plus** pour voir toutes les teintes ou toucher la couleur en haut à droite du nuancier pour en créer une. Les yeux, les cheveux, les sourcils, les lèvres, les lunettes et la pilosité proposent chacun 100 teintes. Les indices sont conservés dans le fichier CharInfo. Les palettes suivent les indices du script Godot d’origine.
* Dans l’onglet du corps, choisir **Tenue** pour ouvrir le dressing ou **Access.** pour essayer une casquette ou un bonnet. Le couvre-chef reprend la couleur du haut.
* Dans **Bibliothèque**, toucher un modèle pour en faire une copie. La fiche de chaque avatar enregistré permet de modifier, dupliquer, nommer une collection, ajouter aux favoris, partager ou mettre à la corbeille. Sélectionner **Corbeille** pour restaurer.
* Dans **Partage**, choisir un avatar par sa fiche. Le format `.miiplaza` et le QR Plaza conservent les réglages personnalisés, y compris les informations de profil. Vérifier ces informations avant l’envoi. Le fichier `.charinfo` de 88 octets conserve les traits compatibles et un nom de 10 unités UTF-16. Les tenues et couleurs libres sont propres à Plaza. Le QR Plaza est lisible dans cette application. Les QR 3DS et Wii U standards sont pris en charge en lecture seule. La caméra est facultative.
* Dans **Studio photo**, changer de sujet avec son nom et changer d’avatar avec les flèches. Faire glisser le sujet actif sur la scène. Composer une photo avec un à huit personnages, des poses, cinq décors, un fond transparent, du texte, des cadres et des étoiles. Les PNG mesurent 1080 ou 2160 pixels de côté. Android 8 et 9 utilisent le sélecteur de fichiers, les versions plus récentes enregistrent dans Images/Mii Plaza.
* Dans **Arcade**, retrouver le portrait, retourner les paires ou guider son personnage vers les bulles bleues. Les niveaux facile, normal et expert donnent respectivement 5, 10 et 15 étoiles par victoire. L’espace, le nœud et le thème or se débloquent à 5, 10 et 20 étoiles.
* Dans **Réglages**, sauvegarder la bibliothèque avant une désinstallation. Le fichier JSON contient aussi les records, les préférences et le brouillon. Une restauration remplace les données locales après confirmation. Le pack de portraits reste indépendant de la sauvegarde.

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

Pour tester aussi le chargement du pack avec la commande ci-dessus, définir la variable `PLAZA_TEST_PACK` avec le chemin absolu de l’archive ZIP du fork. Le test vérifie les maillages et la texture des yeux.

Les deux images QR de `android/src/test/resources/` sont des exemples synthétiques. Elles représentent Milo et Lina et ont été générées avec le module de référence d’Arian Kordi. Les essais sur de vraies consoles restent à faire.

## Crédits

Base de données et repères du rendu issus du projet [Godot-Mii-3.5.2 de Timiimiimii](https://github.com/Timiimiimii/Godot-Mii-3.5.2). Merci à son auteur. Le dépôt d’origine ne précise pas de licence générale et signale des éléments de WEBFISHING. La redistribution de ses ressources n’est pas présumée. Le projet mobile n’embarque pas ces éléments.

* [Godot Engine](https://godotengine.org/license/) sous licence MIT, [avis tiers](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt).
* Police Nunito de Google Fonts sous [SIL OFL 1.1](mobile/art/OFL.txt), instances statiques 670 et 850.
* [ZXing](https://github.com/zxing/zxing), [JourneyApps](https://github.com/journeyapps/zxing-android-embedded), AndroidX et Kotlin sous Apache 2.0.
* Conversion en lecture seule adaptée en Kotlin du [module QR d’Arian Kordi](https://github.com/ariankordi/nwf-mii-cemu-toy/tree/530b3633bebd25354dd152bfa99fa25cbd88e15b/assets/js/qr), [licence zlib](android/QR-LICENSE.md).
* Références de conception consultées dans les manuels [Wii U](https://www.nintendo.co.jp/support/wiiu/pdf/wiiu_emanual.pdf) et [Mii Studio](https://www.nintendo.co.jp/support/manual/wiiu/hardware/miistudio/pdf/manual_haaj.pdf). Les signes distinctifs de leurs titulaires restent leur propriété.
