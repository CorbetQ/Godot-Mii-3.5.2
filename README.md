# Mii Plaza pour Android et Windows ARM64

Crée des Mii en 3D, organise tes collections et échange des portraits entre amis. L’application fonctionne en français, hors connexion et sans compte. Projet indépendant et non affilié à Nintendo.

**[Télécharger Mii Plaza 3.0.8 pour Android](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.8/MiiPlaza-3.0.8.apk)** · Android 8 ou plus récent · ARM64, ARMv7 et x86-64 · OpenGL ES 3

**[Télécharger Mii Plaza 3.0.8 pour Windows ARM64](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.8/MiiPlaza-3.0.8-Windows-ARM64.zip)** · Windows 11 sur processeur ARM64 · [Installation et fonctionnalités](windows/README.md) · [SHA-256 du ZIP](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.8/MiiPlaza-3.0.8-Windows-ARM64.zip.sha256)

[Publication GitHub](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/tag/v3.0.8) · [Empreinte SHA-256](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.8/SHA256SUMS) · [Notes de version](docs/releases/3.0.8.md) · [Musiques et outils audio](tools/audio/README.md)

## Découvrir la version 3

Dans la **3.0.8**, ouvre **Réglages → Graphismes → Style visuel → RTX**. Le nouveau profil affine les visages et les tenues, adoucit les ombres et fait apparaître les reflets des voisins sur les dalles mouillées. Il utilise le moteur OpenGL ES de Mii Plaza et fonctionne sans matériel NVIDIA. Le mode Éco reste disponible.

Le moteur 3D et la logique des écrans passent en Rust. Les commandes utilisent les vues Android. L’aperçu reste en place quand tu changes un trait. En paysage, les réglages s’installent à côté du personnage. **Réglages → Graphismes** donne accès aux qualités Éco, Normal et Élevé et aux ambiances de lumière. L’image se redessine sur demande. Les animations déclenchent leur propre lecture.

Dans la **3.0.7**, [Le Bal des voisins](tools/audio/bal/README.md) accompagne **Ma Plaza → Place**. En HD, huit orchestrations suivent la population du quartier, du sifflet de la place vide à la fanfare des 500 voisins. [Écouter la démo](tools/audio/bal/ecoutes/Bal-des-voisins.mp3).

Dans la **3.0.6**, [Chassé-croisé](tools/audio/chasse/README.md) accompagne l’accueil et la bibliothèque. Ouvre les réglages pour entendre la basse, les percussions et les accords seuls. Les solistes reprennent la phrase en cours à ton retour. Pour écouter les trois thèmes et leurs 14 versions, ouvre **Réglages → Musique et sons → Musiques de Mii Plaza**.

La [version 3.0.5](docs/3.0.5/README.md) corrige le chargement des couleurs rétro sur les pilotes qui affichaient un portrait noir ou magenta.

Avec la [version 3.0.4](docs/3.0.4/README.md), **Réglages → Graphismes → Style visuel** change aussi les menus et la musique. Essaie le même passage sur Game Boy puis sur Super NES pour entendre comment la mélodie se partage entre quatre et huit voix. Les morceaux personnels restent prioritaires à l’accueil.

La [version 3.0.3](docs/3.0.3/README.md) agrandit les pixels sur NES, SNES, Game Boy, Virtual Boy et Nintendo 64. Dans **Réglages → Graphismes**, choisis le style puis **Définition rétro**. Essaie **Mini** pour les plus gros pixels, **Sprite** pour le rendu par défaut ou **Écran** pour plus de détails.

La [version 3.0.2](docs/3.0.2/README.md) ajoute des couleurs plus vives, un trait réglable en cel-shading et des rendus distincts pour [neuf consoles](docs/3.0.2/consoles.md). Retrouve ces options dans **Réglages → Graphismes**. Dans **Partage**, touche un [QR](docs/3.0.2/qr.md) pour le montrer en plein écran.

La version 3.0.1 rétablit les promenades et les rencontres pour **500 Mii par place**. Touche un Mii pour le suivre et ouvre **Ville** pour régler le nombre de visiteurs ou mettre la place en pause. Le Cinéma retrouve la voix et l’export MP4 avec son. Dans **Réglages → Graphismes**, désactive **Suivre l’économiseur de batterie** pour conserver ton profil pendant l’économie d’énergie. La protection thermique reste active.

[![Grande place avec 500 Mii dans le moteur Rust](docs/3.0.1/crowd-unique.png)](docs/3.0.1/README.md)

La collection Île, les anciens portraits, les tenues, Face2Mii et les trois musiques adaptatives sont embarqués. La version publique ne contient aucune musique personnelle. [Voir les changements depuis la première version Rust](docs/3.0.0/README.md).

## Installation

**Fais une sauvegarde dans Réglages → Sauvegardes avant de mettre à jour.** Conserve tes photos, tes exports et ta musique séparément. La version 3 reprend le paquet Android et la clé des versions 2.1.3 à 2.1.11 et de la 3.0.0 ainsi que des versions antérieures à la 2.1.0. Installe l’APK par-dessus cette application puis vérifie la bibliothèque. N’efface pas ses données.

Les versions **2.1.0 à 2.1.2** utilisent un autre identifiant. Exporte la sauvegarde JSON dans Téléchargements depuis l’ancienne application. Installe la 3.0.8 et ouvre-la depuis le bouton Android de fin d’installation. Dans **Réglages → Sauvegardes → Restaurer un fichier**, sélectionne le JSON et vérifie les compteurs avant de remplacer la bibliothèque. Conserve l’ancienne installation jusqu’à vérification.

## Développement

Le code actif se trouve dans [native](native) et [android](android). La construction ne requiert aucun outil Godot. Le projet historique de [Timiimiimii](docs/GodotMii-original.md) et les scripts de la 2.x restent archivés comme références. Les ressources graphiques et sonores de `mobile/` sont sélectionnées par [stage.py](native/stage.py).

Sous Linux, prévoir JDK 17, Android SDK 36, Build Tools 35.0.0 et 36.1.0, NDK 27.3.13750724, Rust 1.91.1, Python 3, CairoSVG 2.8.2, Mesa EGL, binutils, curl et unzip. Définir `JAVA_HOME` et `ANDROID_HOME`. Les versions et commandes de CI se trouvent dans [android.yml](.github/workflows/android.yml).

```bash
rustup toolchain install 1.91.1 --profile minimal --target aarch64-linux-android,armv7-linux-androideabi,x86_64-linux-android
export RUSTUP_TOOLCHAIN=1.91.1
./android/build.sh
./android/test-apk.sh
cargo run --locked --release --manifest-path native/Cargo.toml --example cost
```

Le premier build télécharge les dépendances, dont LiteRT, vérifie les modèles, prépare les ressources, compile les trois bibliothèques et exécute les tests Rust et JVM. L’APK non signé est dans `android/build/outputs/apk/release/`. Pour signer, fournir à la compilation `PLAZA_KEYSTORE` et `PLAZA_PASSWORD_FILE` par chemins absolus hors du dépôt. L’alias est `plaza`. N’utiliser la clé de publication que pour une version officielle. Après modification des dépendances Rust, régénérer les notices via `python3 native/notices.py`.

## Archives des versions 1 et 2

Ces guides décrivent le fonctionnement et les écrans de leurs versions respectives.

[Documentation technique](docs/2.1.0/Documentation-technique.pdf) · [Manuel illustré](docs/2.1.0/Manuel-Mii-Plaza.pdf) · [Audit de l’Atelier](docs/2.0.6/README.md) · [Guide des fiches PDF](docs/2.0.3/README.md)

<details>
<summary>Historique et anciens modes d’emploi</summary>

## [2.1.11 · Une bossa pour le partage](docs/releases/2.1.11.md)

La guitare nylon, le piano et un sifflet doux se répondent sur une basse aux doigts. La nouvelle partition de **De main en main** retire les violons, corrige les décalages et accompagne la lecture d’un QR à tempo réduit. [Écouter le mix dans Godot et comparer avant et après](docs/2.1.11/README.md).

## [2.1.10 · De main en main](docs/releases/2.1.10.md)

**Partage** a son propre thème. La basse ouvre le dialogue, la guitare lui répond pendant la préparation, puis le tempo ralentit à la lecture du QR. [Écouter le parcours de 45 secondes, les trois arrangements et la navigation rapide](docs/2.1.10/README.md) ou [ouvrir les sources musicales](tools/audio/README.md).

## [2.1.9 · Musique adaptative de l’Atelier](docs/releases/2.1.9.md)

**A Little More Like You** accompagne les gestes de création. Passe des **Yeux** aux **Cheveux** pour entendre les bulles et le marimba céder la phrase à la basse funk. **Profil** fait jouer les instruments à tour de rôle. [Écouter les deux extraits et explorer la partition](docs/2.1.9/README.md).

## [2.1.8 · Nouveau Studio photo](docs/releases/2.1.8.md)

Choisis **Scène**, **Portrait** ou **Tête**. Isole la tête avec ses accessoires, incline le visage, puis exporte un PNG sur fond transparent. Les réglages restent accessibles en portrait comme en paysage. [Voir le guide illustré](docs/2.1.8/README.md).

## [2.1.7 · Partage en Wi-Fi local](docs/releases/2.1.7.md)

Dans **Partage**, envoie jusqu’à 30 Mii en une fois, une tenue ou une animation à un autre téléphone Android sur le même Wi-Fi. Choisis le nom temporaire ou scanne le QR de connexion. Comparez les six chiffres avant de confirmer l’envoi. [Voir les étapes et les captures](docs/2.1.7/README.md).

## [2.1.6 · Fard transparent, stockage et styles console](docs/releases/2.1.6.md)

Dans **Atelier → Yeux → Fard**, compare les deux aperçus et choisis **Transparent** ou une couleur. Dans **Réglages → Sauvegardes → Stockage**, la mesure distingue le disque et la mémoire vive. [Comparer les neuf styles avant et après](docs/2.1.6/README.md).

## [2.1.5 · Virtual Boy, Nintendo Switch et capacité mesurée](docs/releases/2.1.5.md)

La bibliothèque s’adapte à ton téléphone au-delà de 2 000 Mii. Ouvre **Réglages → Sauvegardes → Stockage** pour voir la capacité estimée. Dans **Réglages → Affichage → Styles graphiques**, essaie le rouge tramé de Virtual Boy ou les tuiles colorées de Nintendo Switch. [Comparer les captures](docs/2.1.5/README.md).

## [2.1.4 · Thèmes et relief N64](docs/releases/2.1.4.md)

Le style sélectionné dans **Réglages → Affichage → Styles graphiques** accompagne les menus, la bibliothèque, le dressing et les outils de création. Le mode **N64** simplifie les volumes du visage, des cheveux, des vêtements et des décors. [Voir le même Mii avant et après](docs/2.1.4/README.md).

## [2.1.3 · Sept styles graphiques](docs/releases/2.1.3.md)

Dans **Réglages → Affichage → Styles graphiques**, essaie NES, SNES, Game Boy, N64, Mii Channel, Mii 3DS ou Mii Wii U. Le choix Studio Rouge rétablit le rendu habituel. [Comparer les rendus et les Ateliers](docs/2.1.3/README.md).

## [2.1.2 · Cou et proportions](docs/releases/2.1.2.md)

La tête pivote dans le cou. Le buste garde ses proportions quand le Mii se penche. Les jambes amortissent les réceptions de saut.

## [2.1.0 · Des gestes plus souples](docs/releases/2.1.0.md)

Dans **Animations**, essaie **Coucou** au ralenti, puis **Marche** de profil. Les 24 gestes et les poses personnalisées utilisent le même squelette de 15 os. Le manuel illustré compte 77 pages et la documentation technique en compte 48. [Voir les exemples et les manuels](docs/2.1.0/README.md).

## 2.0.15 · Capacité de stockage

Ouvre **Réglages → Sauvegardes → Stockage** ou **Benchmark → Capacité de stockage** pour estimer combien de Mii tu peux encore créer. Le calcul lit l’espace libre sur le volume des sauvegardes et mesure les fiches en mémoire, sans modifier la bibliothèque.

Le téléphone garde en mémoire la marge choisie de 1, 2, 5 ou 10 Gio. La valeur initiale est de 2 Gio. Le calcul tient compte du poids des fiches, des sauvegardes, du cache des portraits et de la mémoire vive. La capacité totale est arrondie à la centaine inférieure, corbeille comprise. La mesure ne réserve aucun espace et ne modifie aucun Mii. L’île affiche jusqu’à 500 Mii indépendamment de la capacité de la bibliothèque.

## 2.0.14 · Trois profils de rendu

Dans **Réglages → Affichage → Qualité 3D**, compare les trois finitions sur ton Mii. **Éco** utilise des aplats de couleur, **Normal** conserve des ombres douces et un reflet satiné, **Élevé** ajoute les reflets des matières, le relief des tissus et le micro-grain. Le profil suit aussi les portraits, les photos et les habitants éloignés de l’île.

## 2.0.13 · Lumières de scène

L’accueil et la bibliothèque partagent la lumière douce **Verrière**. Dans **Studio photo → Effets**, touche **Jour**, **Soleil** ou **Soir** pour faire varier la direction et la teinte des reflets selon le décor. Sur l’île, utilise **Ville** pour changer l’heure et la météo ou suivre l’heure locale.

## 2.0.12 · Explorateur JSON et QR console

Dans **Tous les outils → Explorateur → JSON**, choisis **Code** ou **Tableur**. Cherche une valeur et touche sa ligne pour revenir aux octets du fichier ou du QR Plaza. Les onglets Wii U/3DS et Switch 2 retrouvent la génération de QR sur Android.

<p>
  <img src="docs/2.0.12/json-code.png" width="216" alt="JSON en vue Code">
  <img src="docs/2.0.12/json-table.png" width="216" alt="Champs en vue Tableur">
  <img src="docs/2.0.12/json-detail.png" width="216" alt="Accès aux octets du champ">
</p>

[Guide illustré de l’Explorateur](docs/2.0.12/README.md)

## 2.0.11 · Retour des accessoires de tête

Ouvre **Dressing → Tête** depuis l’Atelier ou l’accueil. Les 16 accessoires remodelés s’adaptent à ta coiffure. Le casque audio est plus compact. Utilise **Ajuster** pour affiner la taille, la hauteur et la profondeur. Touche **Retirer** pour retrouver tes cheveux.

<p>
  <img src="docs/2.0.11/head-beret.png" width="216" alt="Sélection du béret">
  <img src="docs/2.0.11/head-fit.png" width="216" alt="Ajustement d’une casquette">
  <img src="docs/2.0.11/head-legacy.png" width="216" alt="Casque audio en mode nuit">
</p>

[Voir les modèles et les conseils d’ajustement](docs/2.0.11/README.md)

## 2.0.10 · Export 3D et fichiers Mii Plaza

Dans **Partage → Envoyer → Modèle 3D (.glb)**, choisis une pose et enregistre ton Mii avec sa tenue, ses accessoires visibles et ses textures. Le fichier s’ouvre directement dans Blender ou Godot. Le personnage conserve une pose fixe.

Dans **Réglages → Aide et infos → Documentation technique → Explorer un Mii → Fichier**, ouvre un `.miiplaza` du téléphone ou examine celui d’un Mii de ta bibliothèque. Touche **Coupe** pour retrouver la même information dans CharInfo.

<p>
  <img src="docs/2.0.10/model-preview.png" width="216" alt="Zoé dans l’aperçu du modèle 3D">
  <img src="docs/2.0.10/plaza-file.png" width="216" alt="Octets du prénom de Zoé dans le fichier Mii Plaza">
</p>

[Guide des deux formats et rendu dans Blender](docs/2.0.10/README.md)

## 2.0.9 · Explorateur d’octets et benchmark de la Plaza

Dans **Réglages → Aide et infos → Documentation technique → Explorer un Mii**, touche une case du fichier CharInfo ou d’un QR. Essaie l’octet 49 pour passer de la coupe de cheveux à sa valeur dans le JSON du QR Plaza.

Dans **Réglages → Interface et rendu → Performances et rendu → Benchmark**, teste une foule de 5 à 500 Mii. Le téléphone te propose un profil graphique et un nombre maximal de Mii à afficher, sans modifier la taille de ta bibliothèque.

<p>
  <img src="docs/2.0.9/lab-charinfo.png" width="216" alt="Octet 49 du fichier de Zoé">
  <img src="docs/2.0.9/ver2.png" width="216" alt="Répartition des bits du visage dans Ver3">
  <img src="docs/2.0.9/lab-benchmark.png" width="216" alt="Lancer le benchmark depuis les réglages">
</p>

[Explorer les exemples et comprendre les mesures](docs/2.0.9/README.md)

## 2.0.8 · Documentation technique illustrée

Comment un Mii passe-t-il de quelques paramètres à un portrait animé ? Où sont les données dans un QR ? Ouvre **Réglages → Aide et infos → Documentation technique** pour parcourir 46 fiches illustrées et scanner le QR de démonstration de Zoé. Le manuel de 47 pages se génère hors ligne.

<p>
  <img src="docs/2.0.8/tech-index.png" width="216" alt="Recherche et thèmes du manuel technique">
  <img src="docs/2.0.8/tech-zoe.png" width="216" alt="Encodage du profil de Zoé">
  <img src="docs/2.0.8/tech-charinfo.png" width="216" alt="Les octets de CharInfo en mode nuit">
</p>

[Voir les exemples et les liens vers le code](docs/2.0.8/README.md)

## 2.0.7 · Aide illustrée et brouillons

Dans **Réglages → Aide et infos → Guides illustrés**, retrouve 76 fiches réparties en huit thèmes. Recherche un mot, agrandis les captures et exporte une fiche, un thème ou tout le manuel en PDF. À la sortie de l’Atelier, choisis de garder le brouillon, de le supprimer ou de poursuivre tes modifications.

<p>
  <img src="docs/2.0.7/guides.png" width="216" alt="Huit thèmes dans les guides illustrés">
  <img src="docs/2.0.7/guides-bouche.png" width="216" alt="Modifier la bouche en deux étapes">
  <img src="docs/2.0.7/sortie.png" width="216" alt="Quitter l’Atelier et gérer le brouillon">
</p>

[Consulter le sommaire et les conseils sur les brouillons](docs/2.0.7/README.md)

## 2.0.6 · Atelier Île et aperçus en gros plan

Dans **Atelier → Bouche**, active **Masquer le rouge à lèvres**. Le choix reste associé à ton Mii. Touche **Retrouver ma couleur** pour rétablir sa teinte.

Dans **Atelier → Cheveux**, sélectionne une coiffure dans **Coupes** ou crée la tienne dans **Composer**. Choisis d’abord le modèle d’attache, puis sa position. **Ma coupe** et **Reprendre** permettent de comparer les deux versions sans perdre tes réglages. Touche le numéro de page pour aller directement à une série.

<p>
  <img src="docs/2.0.6/edition.png" width="216" alt="Gros plan sur chaque œil dans la grille">
  <img src="docs/2.0.6/zoom_clear.png" width="216" alt="Masquer le rouge à lèvres dans la catégorie Bouche">
  <img src="docs/2.0.6/attaches.png" width="216" alt="Grille des positions de l’attache">
</p>

[Voir les changements avant et après et le détail des tests](docs/2.0.6/README.md)

## 2.0.5 · Salon Île et tenue Sport

Dans cette ancienne version, ouvre **Atelier → Cheveux → Île +**. Choisis une coupe complète ou assemble une frange et une nuque. Dans **Attaches**, place une queue de cheval ou des couettes, puis choisis leur forme dans **Styles**. Le Mii pivote pour te montrer sa nuque. Dans **Dressing → Île → Tenues**, essaie la tenue Sport.

<p>
  <img src="docs/2.0.5/salon.png" width="216" alt="Coupes du salon Île">
  <img src="docs/2.0.5/styles_attaches.png" width="216" alt="Choix des chignons et des couettes">
  <img src="docs/2.0.5/sport.png" width="216" alt="Tenue Sport du dressing">
</p>

[Voir les 115 coupes, 129 modèles rétro, 83 franges, 58 nuques et 25 styles d’attache](docs/2.0.5/README.md)

## 2.0.4 · Collection Île

Dans la version 2.0.4, depuis **Atelier → Visage → Île +**, choisis une nouvelle forme de tête. Retrouve les options Île dans les catégories du visage pour personnaliser le regard, le nez, la bouche, la barbe et les lunettes. Dans **Dressing → Île**, compose une tenue parmi 47 pièces et costumes. Les accessoires de **Style +** se portent avec les deux collections.

<p>
  <img src="docs/2.0.4/formes.png" width="216" alt="Formes de tête">
  <img src="docs/2.0.4/verres.png" width="216" alt="Teinte des lunettes">
  <img src="docs/2.0.4/imprimes.png" width="216" alt="Imprimés de la collection Île">
</p>

[Exemples, guide des échanges et inventaire des neuf archives](docs/2.0.4/README.md)

## 2.0.3 · Cinq consoles et une loupe plus nette

Dans **Partage → Consoles**, exporte un guide illustré pour **Wii**, **Wii U**, **3DS**, **Switch** ou **Switch 2**. À chaque étape, le point blanc marque le modèle et le cadre foncé indique sa teinte. Les fiches partent du modèle masculin ou féminin choisi.

[Exemple Wii U](docs/2.0.3/Fiche-Mii-Wii-U-F.pdf) · [Exemple 3DS](docs/2.0.3/Fiche-Mii-3DS-F.pdf) · [Exemple Switch 2](docs/2.0.3/Fiche-Mii-Switch-2-F.pdf)

Dans **Ma Plaza**, approche la loupe pour voir les habitants proches en 3D. Le Mii suivi reste prioritaire, même quand la place accueille 500 habitants.

<p>
  <img src="docs/2.0.3/export-Switch-2.png" width="216" alt="Fiche et QR pour Switch 2">
  <img src="docs/2.0.3/avant.png" width="216" alt="Avant, sixième Mii pixellisé">
  <img src="docs/2.0.3/apres.png" width="216" alt="Après, même Mii en 3D">
</p>

## 2.0.2 · Fiches PDF illustrées

Dans **Partage → Consoles**, choisis **Wii** ou **Switch**, ton Mii et son genre puis touche **Exporter en PDF**. Suis les dix étapes à partir du modèle masculin ou féminin par défaut. Les portraits évoluent au fil des pages. La fiche indique où appuyer et quels réglages garder. L’avion en papier dans la fiche permet de partager les six pages.

[Exemple Wii · Yanis](docs/2.0.2/Fiche-Mii-Wii-M.pdf) · [Exemple Switch · Éloïse](docs/2.0.2/Fiche-Mii-Switch-F.pdf)

<p>
  <img src="docs/2.0.2/guide-export.png" width="216" alt="Choix du modèle et export PDF">
  <img src="docs/2.0.2/guide-start.png" width="216" alt="Point de départ féminin">
  <img src="docs/2.0.2/guide-eye.png" width="216" alt="Réglages des yeux et portrait intermédiaire">
</p>

## 2.0.1 · Reflets doux et textiles

[Comparaisons avant / après](docs/2.0.1/README.md)

Le reflet suit l’orientation des cheveux. Son grain s’atténue à distance. Les vêtements ont chacun un relief propre, jusque sur les manches et les motifs. Les Mii déjà enregistrés profitent du nouveau rendu dès la mise à jour. La barre rétractable reste dans la zone sûre au-dessus des gestes Android.

<p>
  <img src="docs/2.0.1/frange.png" width="216" alt="Mii à frange châtain de face">
  <img src="docs/2.0.1/inclinaison.png" width="216" alt="Déplacement du reflet sur la même coupe, tête inclinée">
  <img src="docs/2.0.1/laine.png" width="216" alt="Maille en V sur le pull bleu et ses manches">
</p>

## 2.0.0 · Une place vivante et un studio d’animation

<p>
  <img src="docs/2.0.0/quartier.png" width="216" alt="Ma Plaza au coucher du soleil, avec des pétales">
  <img src="docs/2.0.0/vestiaire.png" width="216" alt="Chapeau, nœud et veste en jean dans Style +">
  <img src="docs/2.0.0/articulations.png" width="216" alt="Manipulation directe des quatre membres dans Poses">
  <img src="docs/2.0.0/montage.png" width="216" alt="Deux rôles, une caméra et un enregistrement dans Cinéma">
</p>

Dans **Ma Plaza → Ville**, lance une visite guidée ou choisis un lieu. **Dressing → Style +** permet de superposer des pièces, de choisir les matières et de dessiner directement sur le torse. Pour ajuster la ressemblance dans **Face2Mii**, combine jusqu’à cinq photos et compare trois propositions.

Ouvre **Poses → Articuler** pour animer les mains et les pieds. Les projets se partagent par QR. Dans **Cinéma**, fais jouer deux Mii, synchronise la bouche de l’un d’eux avec un enregistrement et exporte en MP4 ou en GIF. L’audio est temporaire, pense à exporter avant de quitter le studio.

Les thèmes, la rotation, les retours haptiques, le cache et le diagnostic se trouvent dans **Réglages → Interface et rendu**. [Découvrir les sept volets et les limites de cette version](docs/2.0.0/README.md).

## 1.4.0 · Studio Rouge et rendu 3D

Dans **Réglages → Accessibilité**, essaie le texte agrandi et le contraste renforcé. Les deux options fonctionnent en mode clair et en mode nocturne. Désactive **Animations auto** pour limiter les mouvements et figer les aperçus au repos. Le moteur de recherche couvre désormais 35 destinations, dont cet écran avec les mots « texte » ou « contraste ».

L’Atelier, le Dressing et la fiche partagent un nouveau fond de portrait. Le rendu en trois tons distingue le tissu, la peau, les chaussures et les cheveux. Sur une place de six Mii ou plus, touche le nom sous la scène en vue normale pour ouvrir la recherche.

<p>
  <img src="docs/1.4.0/accueil.png" width="216" alt="Accueil de Studio Rouge avec le Mii sur son socle">
  <img src="docs/1.4.0/atelier.png" width="216" alt="Atelier avec coche sur la coiffure et teintes rapides">
  <img src="docs/1.4.0/place.png" width="216" alt="Cinq Mii autour de la fontaine et accès aux activités">
</p>

[Consulter le rapport détaillé en PDF](docs/1.4.0/Audit-Mii-Plaza-1.4.0.pdf) · [Voir les captures et les mesures](docs/1.4.0/README.md)

## 1.3.14 · Se repérer dans Mii Plaza

Pour ton premier Mii, touche **Créer**, puis choisis un modèle, une photo avec **Face2Mii**, un import ou une fusion. Dans l’Atelier, touche le prénom pour le modifier, puis **Enregistrer**. Tu retrouveras ton Mii dans la bibliothèque.

L’accueil donne accès à **Tous les outils**. La recherche couvre 34 destinations. Essaie « vidéo » pour le Cinéma, « vêtement » pour le Dressing ou « QR » pour les échanges. Le bouton Retour retrouve ta recherche.

<p>
  <img src="docs/1.3.14/mes-mii.png" width="216" alt="Accueil avec plusieurs Mii et sélection du personnage">
  <img src="docs/1.3.14/creer.png" width="216" alt="Huit modèles et trois autres façons de créer un Mii">
  <img src="docs/1.3.14/recherche-qr.png" width="216" alt="Recherche des fonctions de partage par QR">
</p>

[Lire l’audit et voir les parcours testés](docs/1.3.14/README.md) · [Consulter le premier audit](docs/ergonomie/README.md)

## 1.3.13 · Réglages et restauration de la bibliothèque

Dans **Réglages**, ajuste séparément la musique et les effets, vérifie le rendu de ton Mii en 3D et choisis les options du Studio photo. **Sauvegardes** compare les données avant import et conserve une copie locale pour revenir en arrière. Dans **Aide et infos**, le guide réunit 27 raccourcis.

<p>
  <img src="docs/1.3.13/reglages.png" width="216" alt="Réglages de Mii Plaza">
  <img src="docs/1.3.13/musique-nuit.png" width="216" alt="Musique et effets en mode nuit">
  <img src="docs/1.3.13/restauration.png" width="216" alt="Vérification avant restauration">
</p>

[Guide des réglages et des sauvegardes](docs/1.3.13/README.md)

## 1.3.12 · Des animations à créer et à partager

Ouvre **Ma Plaza → Création → Poses**. Choisis un modèle ou crée un mouvement avec 48 images clés au maximum. Règle les yeux, les sourcils et la bouche, puis essaie le résultat dans le Studio photo ou le Cinéma. Dans **Partage**, envoie et reçois des animations par QR.

<p>
  <img src="docs/1.3.12/visage.png" width="216" alt="Clin d’œil et piste d’animation">
  <img src="docs/1.3.12/yeux.png" width="216" alt="Galerie des yeux">
  <img src="docs/1.3.12/reception.png" width="216" alt="Essai d’une animation reçue">
</p>

[Guide de l’éditeur et QR à essayer](docs/1.3.12/README.md)

## 1.3.11 · Entre amis et cinéma en duo

Dans **Ma Plaza**, touche un voisin puis **À deux** pour l’inviter chez toi. Dansez ensemble, préparez une photo, tournez un film ou lancez un duel. Le **Journal** met en scène vos rencontres. Retrouve les cinq défis quotidiens dans **Collection**.

<p>
  <img src="docs/1.3.11/duo_night.png" width="216" alt="Fou rire à la maison">
  <img src="docs/1.3.11/duofilm.png" width="216" alt="Montage d’un film en duo">
  <img src="docs/1.3.11/news_duo.png" width="216" alt="Souvenir dans Plaza TV">
</p>

[Guide des visites, des projets de cinéma et du recadrage dans Console2Mii](docs/1.3.11/README.md)

## 1.3.10 · Un Mii bondit du QR

Dans **Partage → Recevoir**, scanne un QR ou ouvre son image. Touche le Mii pour passer son saut, puis choisis **Enregistrer** ou **Annuler**. Dans **Face2Mii**, le Mii tente de soulever le bloc qui porte la photo sélectionnée. S’il réussit, il découvre son nouveau visage. Si la création échoue, tu peux garder le portrait précédent.

<p>
  <img src="docs/1.3.10/bond.png" width="216" alt="Mii en plein saut après la lecture du QR">
  <img src="docs/1.3.10/bloc.png" width="216" alt="Mii soulevant le bloc de Face2Mii">
  <img src="docs/1.3.10/reussite.png" width="216" alt="Le Mii lance le bloc et révèle son visage">
</p>

Depuis l’accueil, ouvre **Animations → Nouveaux**. Choisis un geste, mets la lecture en pause et touche **Figer pour la photo**. Les nouveaux gestes sont aussi disponibles dans Cinéma et Mèmes. Les séquences automatiques se désactivent dans les réglages.

[Les deux fins de Face2Mii, la galerie et les réactions](docs/1.3.10/README.md)

## 1.3.9 · Ma Plaza

Ouvre **Ma Plaza** pour retrouver les habitants de ta bibliothèque dans le quartier en 3D. La caméra recule avec les arrivées, jusqu’à 500 Mii. Touche un voisin pour le saluer ou utilise la loupe pour explorer les rues. Les quatre onglets regroupent la vie du quartier, les ateliers de création, les jeux et les échanges.

[Guide des 15 nouveautés et des commandes](docs/1.3.9/README.md)

<p>
  <img src="docs/1.3.9/square.png" width="220" alt="La grande place et les commerces">
  <img src="docs/1.3.9/lens.png" width="220" alt="Exploration avec la loupe">
  <img src="docs/1.3.9/grand500.png" width="220" alt="Vue d’ensemble avec 500 habitants">
</p>

## 1.3.8 · Fiches Wii et Switch et échanges QR Wii U / 3DS

Dans **Partage → Consoles**, sélectionne ton Mii et compare les deux portraits.

* **Wii ou Switch**. Ouvre la fiche de recréation manuelle. Les dix étapes présentent la grille de chaque modèle, les couleurs et les réglages à appliquer dans l’éditeur de la console. Tu peux enregistrer la fiche au format texte.
* **Wii U / 3DS**. Affiche ou lis le QR d’un Mii directement depuis le téléphone.

Aucun ordinateur ni logiciel supplémentaire sur la console n’est nécessaire. Le transfert radio propriétaire n’est pas disponible. [Guide des consoles, exemples et limites](docs/1.3.8/README.md)

<p>
  <img src="docs/1.3.8/guide0-2.png" width="220" alt="Fiche de coiffure sur Wii">
  <img src="docs/1.3.8/3ds.png" width="220" alt="Échange QR Wii U et 3DS">
  <img src="docs/1.3.8/guide2-4.png" width="220" alt="Réglages des yeux sur Switch">
</p>

## 1.3.7 · QR Mii pour Nintendo Switch 2

Dans **Partage → Recevoir**, utilise **Scanner un QR** ou **QR en image**. Le format est reconnu automatiquement. Vérifie le nom et le portrait avant de confirmer l’importation.

Dans **Partage → Envoyer**, choisis un Mii puis **QR Nintendo Switch 2**. Vérifie l’aperçu, choisis le genre sur la console et touche **Générer le QR**. Tu peux enregistrer ou partager la [carte horizontale](docs/1.3.7/carte.png) ou le **QR simple** agrandi. Les deux images contiennent les mêmes données.

La conversion conserve les 10 teintes de peau, la palette étendue de 100 couleurs et les 20 choix de lunettes, absence de lunettes comprise. Les couleurs libres et les traits hors palette sont adaptés. Le nom est limité à dix caractères. La tenue, la pose et l’anniversaire restent dans Plaza. L’original est conservé. Le traitement se fait hors ligne. La compatibilité sur console physique reste à confirmer.

<p>
  <img src="docs/1.3.7/convertir.png" width="220" alt="Comparaison avant conversion pour Switch 2">
  <img src="docs/1.3.7/qr.png" width="220" alt="Carte horizontale à partager ou enregistrer">
  <img src="docs/1.3.7/importer.png" width="220" alt="Portrait reconnu et confirmation de l’importation">
</p>

## 1.3.6 · QR Mii pour Wii U et 3DS

Dans **Partage → Envoyer**, choisis ton Mii puis touche **Convertir vers Wii U / 3DS**. Compare les deux portraits, choisis le genre du Mii sur la console et touche **Générer le QR**. Le calcul se fait sur ton téléphone. L’original reste dans ta bibliothèque.

- **Carte Mii** affiche le portrait et le nom avec un QR marqué « Mii ». [Télécharger la carte d’exemple](docs/1.3.6/carte.png).
- **QR simple** agrandit le code et retire le marquage. Utilise cette vue si ta console a du mal à lire la carte.
- **Enregistrer** et **Partager** utilisent le PNG du format affiché. Les deux vues contiennent le même Mii.

<p>
  <img src="docs/1.3.6/convertir.png" width="220" alt="Comparaison du Mii original et de la conversion">
  <img src="docs/1.3.6/qr.png" width="220" alt="Carte Mii avec portrait et code QR">
  <img src="docs/1.3.6/simple.png" width="220" alt="QR agrandi sans marquage">
</p>

Le format commun aux deux consoles limite le nom à dix caractères. Les caractères incompatibles sont retirés. Les couleurs, les formes et les réglages qui dépassent les possibilités de la console sont adaptés. La tenue, la pose, l’anniversaire et les identifiants d’origine sont exclus. L’aperçu utilise le moteur de Plaza et le rendu sur console peut varier. Les essais sur Wii U et 3DS physiques restent à faire.

## 1.3.5 · Icônes monochromes

Les six raccourcis de la place passent du rouge au blanc en mode nuit. Dans l’Atelier, le pictogramme de la catégorie sélectionnée se détache sur fond rouge. La nouvelle bulle souriante de Mii Plaza sert aussi d’icône sur l’écran d’accueil Android.

<p>
  <img src="docs/1.3.5/place.png" width="220" alt="Accueil de Mii Plaza en thème clair">
  <img src="docs/1.3.5/nuit.png" width="220" alt="Accueil en thème nocturne">
  <img src="docs/1.3.5/atelier.png" width="220" alt="Catégories de l’Atelier avec les yeux sélectionnés">
</p>

## 1.3.4 · Teint, montures et pilosité dans Face2Mii

La sélection du teint compare les deux côtés du visage. Face2Mii cherche les contours des lunettes autour de chaque œil et analyse séparément les cheveux, la barbe et la moustache. Les reflets et les détails peu visibles peuvent encore tromper le moteur.

Avant d’ouvrir l’Atelier, touche **Teint** pour choisir une nuance et **Couleur** pour harmoniser cheveux, sourcils et barbe. Les quatre autres boutons font défiler les coupes, montures, barbes et moustaches. **Rétablir le portrait** retrouve la proposition initiale. Ces retouches concernent l’aperçu en cours. Les portraits de ta bibliothèque sont conservés.

## 1.3.3 · Appareil photo et photos de groupe

Ouvre **Créer → Face2Mii** ou **Bibliothèque → Face2Mii**. Choisis **Prendre une photo** pour utiliser le viseur et passer de la caméra avant à la caméra arrière. **Choisir une photo** ouvre les images locales sans demander l’accès à la caméra.

Sur une photo de groupe, touche le visage souhaité. Si le cadre manque, touche le nez pour chercher à cet endroit. Vérifie la sélection en vert puis appuie sur **Créer mon Mii**. Tu peux corriger les lunettes et la coiffure sur l’aperçu avant de terminer dans l’Atelier.

Face2Mii compense les inclinaisons et le manque de lumière, mesure les traits sur un maillage de 478 points et sépare les cheveux de l’arrière-plan. La coupe, la couleur et les lunettes restent approximatives. Pour un meilleur résultat, garde les deux yeux visibles. Le traitement se fait sur ton appareil. La miniature affichée pour la comparaison reste en mémoire pendant la session Face2Mii. La bibliothèque conserve uniquement les réglages du Mii.

<img src="docs/1.3.3/photo.png" width="32%" alt="Prendre un selfie ou choisir une photo dans Face2Mii">
<img src="docs/1.3.3/ai.png" width="32%" alt="Changer de coupe ou ajouter des lunettes avant de passer dans l’Atelier">

## 1.3.2 · Collection Mèmes et nouveaux décors

Dans **Arcade → Guess the Meme**, chaque réponse juste débloque le Mii de la scène. Tu le retrouves immédiatement dans **Bibliothèque → Groupes → Mèmes**. Tu peux le personnaliser dans l’Atelier ou le photographier. Les étoiles restent liées au résultat de la partie. Le compteur de collection suit les 40 personnages, même si tu les renommes ou les ranges dans un autre groupe.

Une nouvelle bonne réponse ne crée aucun doublon. Si tu as mis le Mii dans la corbeille, tu le récupères avec tes modifications. Les scores des versions précédentes ne permettent pas de déterminer quelles scènes tu avais reconnues. Les récompenses commencent donc à la première partie jouée avec cette mise à jour.

[Question](docs/1.3.2/meme2.png) · [Mii gagné](docs/1.3.2/reponse.png) · [Collection](docs/1.3.2/collectibles.png) · [Paysage](docs/1.3.2/wide-answer.png)

Le jeu utilise 40 illustrations d’arrière-plan générées pour les mèmes et cinq panoramas pour le Studio photo. Les images sont intégrées à l’APK. Godot affiche les personnages et les accessoires devant les décors, y compris sans connexion.

[Nico débloqué](docs/1.3.2/nico.png) · [Après retouche](docs/1.3.2/groupe.png) · [Trio dans le Studio](docs/1.3.2/trio.png) · [Photo exportée](docs/1.3.2/trio-photo.png)

[Parc](docs/1.3.2/photo1.png) · [Ville](docs/1.3.2/photo2.png) · [Espace](docs/1.3.2/photo4.png)

## 1.3.1 · Import Android

La 1.3.1 corrige le redimensionnement à l’ouverture des portraits et des images QR. Si Face2Mii affiche « Photo illisible » avec une image valide en 1.3.0, installe la mise à jour et sélectionne à nouveau la photo.

## 1.3.0 · Face2Mii et trois nouveaux jeux

**Créer → Face2Mii → Choisir une photo** ou **Bibliothèque → Face2Mii** permet de partir d’un portrait sur ton téléphone. Un portrait de face, bien éclairé, facilite la détection. Les modèles embarqués repèrent le visage et ses points de référence. L’application estime les proportions, le sourire, la coiffure et les couleurs pour proposer un Mii. Ouvre **Retoucher dans l’Atelier** pour ajuster les traits et enregistrer le résultat. Tu peux aussi choisir **Créer sans photo**.

L’analyse fonctionne dès la première utilisation en mode avion. Le traitement se fait en mémoire, sans téléverser la photo ni en garder une copie. Les couleurs dépendent de la lumière et la coupe proposée reste approximative.

Dans **Guess the Meme**, choisis le titre qui correspond à la scène parmi quatre propositions. Les parties de 5, 10 ou 40 scènes ne comportent aucun doublon. Il faut au moins 60 % de bonnes réponses pour gagner des étoiles. **Écho musical** fait travailler ta mémoire avec des notes colorées et **Pile au centre** teste tes réflexes.

La barre du bas suit la zone utilisable de l’écran. La marge supérieure tient compte de la barre d’état et de la découpe de la caméra avant.

[Accueil avec découpe simulée](docs/1.3.0/home.png) · [Portrait obtenu](docs/1.3.0/ai.png) · [Arcade](docs/1.3.0/arcade.png) · [Guess the Meme](docs/1.3.0/meme2.png) · [Écho musical](docs/1.3.0/echo.png) · [Pile au centre](docs/1.3.0/precision.png)

## 1.2.2 · Cadrage de la bibliothèque

La bibliothèque montre chaque Mii en entier, des chaussures jusqu’au sommet du bonnet. Une fiche seule apparaît en grand au centre de la liste quand la recherche est vide. En mode sombre, un éclairage doux aide à distinguer les tenues foncées.

[Un favori en mode sombre](docs/1.2.2/favori-nuit.png) · [Bibliothèque sur petit écran](docs/1.2.2/bibliotheque-pleine.png)

Depuis la 1.2.1, ouvrir **Réglages → Mises à jour → Vérifier maintenant**. Pour une édition avec une piste intégrée personnalisée, importer le morceau dans **Réglages** avant d’installer une version publique pour le conserver.

## 1.2.1 · bibliothèque et mises à jour

La 1.2.1 corrige un défaut de la 1.2.0 qui masquait les Mii enregistrés quand la recherche était vide. Dans la 1.2.0, saisir une partie du prénom permet de retrouver un profil. Conserver l’application installée et sauvegarder ses données dans **Réglages** avant la mise à niveau.

Dans la 1.2.1, **Bibliothèque → Tous** réaffiche les profils actifs. Effacer la recherche ou changer d’onglet réinitialise le filtre. **Importer** ouvre directement l’onglet **Recevoir**. Les profils placés dans la corbeille restent accessibles pour restauration.

![La même sauvegarde ouverte dans la 1.2.0 à gauche et la 1.2.1 à droite](docs/1.2.1/bibliotheque.png)

### Mises à jour sur Android

Ouvrir **Réglages → Mises à jour → Vérifier maintenant**. La vérification automatique est désactivée par défaut. Une fois activée, elle interroge GitHub au lancement au maximum une fois par jour. Le réglage est propre à l’appareil.

La consultation de GitHub nécessite Internet. Aucun profil ni fichier personnel n’est envoyé. Les fonctions de création et la bibliothèque restent utilisables hors connexion.

Si tu utilises la 2.0.15 ou une version antérieure, suis les [étapes de transfert](#installation). À partir de la 2.1.0, utilise la procédure ci-dessous.

1. Toucher **Télécharger** quand une version stable plus récente est disponible. L’application contrôle la taille, l’empreinte SHA-256 fournie par GitHub, le paquet Android, le numéro de version et la signature.
2. Toucher **Installer**. Si Android demande l’autorisation d’installer des applications depuis Mii Plaza, l’accorder pour cette installation et revenir sur **Installer**.
3. Confirmer la mise à jour dans Android. Il est possible de retirer ensuite cette autorisation dans les réglages du téléphone.

Le bouton **Versions sur GitHub** ouvre les publications du dépôt. Les versions publiques contiennent la mélodie Plaza. Une mise à jour publique remplace une éventuelle piste intégrée à un APK personnalisé. Une musique importée depuis les réglages reste enregistrée dans les données locales de l’application.

[Voir l’écran de mise à jour](docs/1.2.1/mises-a-jour.png)

### Proportions et rendu des visages

La taille agit séparément sur les jambes et le buste. Les mains et les chaussures gardent des dimensions plus stables et les épaules des profils grands et minces sont moins étroites. Les valeurs de taille et de corpulence dans les sauvegardes et les fichiers CharInfo restent inchangées.

![Taille moyenne, grande, mince, grande et mince, petite et forte](docs/1.2.1/proportions.png)

Les épaules et les hanches pivotent indépendamment de la mise à l’échelle du buste. Les bras gardent leur longueur quand ils se lèvent, les mains restent rondes et les manches courtes rejoignent les avant-bras. Les applaudissements s’adaptent à la largeur des épaules.

La barbe, les sourcils et la moustache utilisent désormais une seule fois la transparence de leurs contours. Sur les teintes claires, cela supprime le liseré sombre. Voici le même profil grand et mince avant la correction à gauche et après à droite.

![Comparaison du visage et des bras levés](docs/1.2.1/gestes.png)

## Studio Rouge · 1.2.0

La place affiche le Mii sélectionné ou le brouillon en cours. **Modifier** ouvre sa fiche dans l’atelier. **Créer** commence un nouveau Mii. Depuis la 1.3.14, les favoris se trouvent dans **Bibliothèque**. Le dressing et la musique restent accessibles sur l’accueil. Le thème nocturne se trouve dans **Réglages**.

<p>
<img src="docs/rouge/accueil.png" width="31%" alt="La place Studio Rouge">
<img src="docs/rouge/edition.png" width="31%" alt="Six modèles d’yeux et le sélecteur de couleur">
<img src="docs/rouge/modeles-mii.png" width="31%" alt="Les huit modèles de départ">
</p>

### Animer son Mii

Sur la place, toucher le Mii pour déclencher un geste ou ouvrir **Animations** pour choisir parmi douze séquences. Depuis l’atelier, passer par **Corps → Animer**. Utiliser **Pause** puis déplacer le curseur pour choisir un instant. Le bouton **× 0,5** ralentit la lecture et **Tourner** change l’angle par pas de 45°.

**Figer pour la photo** applique l’instant affiché au sujet actif du studio. Pour animer un autre personnage, le sélectionner dans **Personnages → Suivant**, puis toucher **Animer**. **Rétablir** revient à la pose et à l’expression du profil. Le PNG garde l’instant choisi. Les gestes restent propres à la scène, sans modifier la bibliothèque, le fichier Plaza ou les données CharInfo. Ouvrir la galerie depuis la place puis figer un geste remplace le sujet actif du studio par le Mii de la place.

<p>
<img src="docs/rouge/animations.png" width="31%" alt="Lecture du geste Coucou">
<img src="docs/rouge/clin-oeil.png" width="31%" alt="Clin d’œil en pause">
<img src="docs/rouge/victoire.png" width="31%" alt="Saut de victoire figé sur la plage">
</p>

[Les douze gestes](docs/rouge/gestes.png) · [Photo de groupe avec trois gestes différents](docs/rouge/photo1.png)

Pour garder les Mii immobiles, désactiver **Réglages → Animations auto**. La galerie s’ouvre alors en pause. Les vignettes et la vue de précision du visage restent fixes.

Le corps 3D de Plaza a des épaules plus étroites, une taille plus haute et des mains arrondies. Les proportions ont été comparées à celles des modèles de [PocketPass](https://github.com/Hinoaaaaaf212/pocketpass-release). Les maillages du corps restent générés par Plaza. Les mouvements sont calculés dans Godot à partir des articulations du personnage. Les yeux, les sourcils et la bouche utilisent les textures du dépôt d’origine.

![De face, de profil et en tenue](docs/rouge/silhouettes.png)

## Dressing

Depuis la place ou l’atelier, ouvrir **Dressing**. Choisir l’un des 18 ensembles de **Looks** ou associer 12 hauts, 12 bas et 12 paires de chaussures. Faire tourner le personnage du doigt et toucher **Zoom** pour vérifier les détails. Les pastilles des onglets de pièces permettent de teindre le tissu et les finitions. Pour lier de nouveau le haut à la couleur du profil, choisir **Hauts → Suivre la couleur préférée**.

Dans **Motif**, partir d’un des six modèles ou dessiner sur la grille de 12 × 12 cases. Choisir une des quatre encres, activer **Miroir** pour un dessin symétrique ou **Remplir** pour colorier une zone. Les flèches permettent d’annuler ou de rétablir les modifications.

**Looks → Mémoriser** conserve la tenue avec ses couleurs et son motif dans **Mes tenues**. Les 12 emplacements sont communs à tous les Mii de la bibliothèque. **Appliquer la tenue** revient à l’atelier. Toucher **Enregistrer** pour conserver le Mii habillé.

<p>
<img src="docs/rouge/nouveautes.png" width="31%" alt="Deuxième page du dressing">
<img src="docs/rouge/etoile.png" width="31%" alt="Éditeur de motif">
<img src="docs/rouge/mes-tenues.png" width="31%" alt="Tenues conservées">
</p>

[Voir les 18 tenues sur le nouveau corps](docs/rouge/tenues.png)

## Studio photo

Choisis **Scène** pour composer une photo de groupe avec un à huit Mii, **Portrait** pour le visage et le buste ou **Tête** pour la tête seule avec ses accessoires. Dans **Personnages**, touche le prénom pour changer de Mii, ou **+ Ajouter** pour choisir un autre portrait. Glisse et pince dans l’aperçu pour ajuster le cadrage.

Dans **Décors**, choisis un lieu ou le fond **Transparent**. **Effets** regroupe la lumière, les filtres et le cadre. **Texte** permet de légender la photo et d’ajouter des étoiles. En bas se trouvent le retardateur, la résolution, **Photo PNG** et le partage. [Guide du studio](docs/2.1.8/README.md).

<img src="docs/2.1.8/fiche-trio.png" width="30%" alt="Scène avec trois Mii"> <img src="docs/2.1.8/fiche-buste.png" width="30%" alt="Portrait en ville"> <img src="docs/2.1.8/fiche-tete.png" width="30%" alt="Tête isolée sur fond transparent">

## Musique

Dans **Réglages → Son et musique**, **Musique du partage** suit les écrans d’envoi et de réception. Désactive-la pour y conserver ton morceau habituel. Le bouton général de musique reste prioritaire. Les confirmations suivent le volume des effets.

Dans **Réglages → Son et musique**, laisse **Musique adaptative** activée pour entendre les neuf arrangements de l’Atelier et du dressing. Le morceau habituel reprend à la sortie. Désactive cette option pour le garder pendant la création. Le jingle de validation nécessite la musique adaptative et les effets sonores. [Instruments, contrôles et exemple de transition](docs/2.1.9/README.md).

Dans **Réglages → Son et musique → Importer une musique**, choisir un fichier MP3 ou Ogg Vorbis de 32 Mio maximum. Le morceau joue en boucle. Utiliser la note de musique en haut de l’accueil pour mettre en pause ou reprendre, ou **Revenir à la musique par défaut** dans cette rubrique pour retirer la copie importée et revenir au morceau intégré. Le fichier d’origine reste intact. La musique personnelle reste sur cet appareil et ne figure ni dans les QR ni dans la sauvegarde de la bibliothèque.

En dehors de la musique adaptative, la version publique joue la mélodie Plaza quand aucun morceau n’est fourni. Pour une compilation locale avec un morceau par défaut, placer le MP3 dans `mobile/art/default.mp3` avant l’import Godot. Le MP3 et son fichier d’import sont ignorés par Git. Une première installation active la musique et une mise à jour conserve le réglage de l’utilisateur.

## Mode d’emploi

* **Accueil**, **Bibliothèque**, **Créer**, **Partage** et **Réglages** gardent leur place en bas des écrans principaux. La note de musique est à côté des étoiles.
* Quand un brouillon existe, **Reprendre** le rouvre. Avant de le remplacer par une nouvelle création, enregistre-le dans l’Atelier pour le garder. Les imports de Mii par QR, fichier ou PlazaPass sont indépendants du brouillon.
* Dans **Atelier**, glisser sur le visage pour tourner, pincer pour zoomer ou utiliser les boutons + et −. Les flèches près du numéro de page parcourent les modèles par groupes de six. **Ajuster** regroupe les curseurs disponibles pour le trait choisi. Les boutons + et − de chaque ligne modifient la valeur d’un cran. En paysage, les catégories passent à gauche. **Verrouiller** exclut une catégorie de la création aléatoire. Le profil contient le prénom, le surnom, la personnalité et l’anniversaire facultatif.
* Ouvrir **Plus** pour voir toutes les teintes ou toucher la couleur en haut à droite du nuancier pour en créer une. Les yeux, les cheveux, les sourcils, les lèvres, les lunettes et la pilosité proposent chacun 100 teintes. Les indices sont conservés dans le fichier CharInfo. Les palettes suivent les indices du script Godot d’origine.
* Dans l’onglet du corps, choisir **Tenue** pour ouvrir le dressing ou **Access.** pour essayer une casquette ou un bonnet. Le couvre-chef reprend la couleur du haut.
* Dans **Bibliothèque**, ouvrir **Modèles** pour créer un nouveau Mii. La fiche de chaque avatar enregistré permet de modifier, dupliquer, nommer une collection, ajouter aux favoris, partager ou mettre à la corbeille. Sélectionner **Corbeille** pour restaurer.
* Dans **Partage → Envoyer**, toucher **Changer de Mii** pour rechercher un avatar ou parcourir les Mii avec les flèches. **Recevoir** donne accès au scanner, aux images QR et aux fichiers. Le format `.miiplaza` et le QR Plaza conservent les réglages personnalisés, y compris les informations de profil. Vérifier ces informations avant l’envoi. Le fichier `.charinfo` de 88 octets conserve les traits compatibles et un nom de 10 unités UTF-16. Les tenues et couleurs libres sont propres à Plaza. Le QR Plaza est lisible dans cette application. Pour une console, utiliser **QR Nintendo Switch 2** ou **Convertir vers Wii U / 3DS**. Les QR Mii standards sont pris en charge en lecture et en écriture. La caméra est facultative.
* Dans **Studio photo**, changer de sujet avec son nom et changer d’avatar avec les flèches. Faire glisser le sujet actif sur la scène. Composer une photo avec un à huit personnages, des poses, cinq décors, un fond transparent, du texte, des cadres et des étoiles. Les PNG mesurent 1080 ou 2160 pixels de côté. Android 8 et 9 utilisent le sélecteur de fichiers, les versions plus récentes enregistrent dans Images/Mii Plaza.
* Dans **Arcade**, utiliser **Pause** ou **Retour** pendant une manche pour la suspendre. Les six jeux proposent de reconnaître les mèmes, rejouer les notes, viser le centre, retrouver le portrait, retourner les paires ou guider son personnage vers les bulles bleues. Les niveaux facile, normal et expert donnent respectivement 5, 10 et 15 étoiles par victoire. L’espace, le nœud et le thème or se débloquent à 5, 10 et 20 étoiles.
* Dans **Réglages → Sauvegardes**, exporter la bibliothèque avant une désinstallation. Le fichier JSON contient aussi les tenues mémorisées, les records, les préférences et le brouillon. Une restauration remplace les données locales après confirmation.

La disposition en paysage et l’accès aux réglages s’inspirent du [Piip Maker de PocketPass](https://github.com/Hinoaaaaaf212/pocketpass-release) et du [Studio Mii de la Wii U](https://www.nintendo.co.jp/support/manual/wiiu/hardware/miistudio/pdf/manual_haaj.pdf). Le code de cet atelier et les nouveaux accessoires ont été créés pour Plaza.

## Vérification des portraits

[Audit des modèles et textures](docs/audit/README.md) · [Comparatif avant et après correction](docs/audit/comparaison.png) · [Inventaire des 837 fichiers](docs/audit/inventaire.csv)

</details>

## Crédits

Les prises de guitare, basse, percussions et cordes de **De main en main** proviennent des banques CC0 de FreePats et de Versilian Studios. [Auteurs, éditions et empreintes](tools/audio/manifest.json) · [Notices archivées](tools/audio/proofs)

Les maillages et les textures de visage proviennent des deux dossiers AFLResHigh_2_3 du projet [Godot-Mii-3.5.2 de Timiimiimii](https://github.com/Timiimiimii/Godot-Mii-3.5.2). Merci à son auteur. Le dépôt d’origine ne précise pas de licence générale. Vérifier les droits applicables avant de redistribuer les ressources.

* [Bibliothèques Rust et licences](android/src/main/res/raw/rust_licenses.txt).
* Versions historiques avec [Godot Engine](https://godotengine.org/license/) sous licence MIT, [avis tiers](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt).
* Police Nunito de Google Fonts sous [SIL OFL 1.1](mobile/art/OFL.txt), instances statiques 670 et 850.
* [ZXing](https://github.com/zxing/zxing), [JourneyApps](https://github.com/journeyapps/zxing-android-embedded), AndroidX et Kotlin sous Apache 2.0.
* Lecture et génération adaptées en Kotlin du [module QR d’Arian Kordi](https://github.com/ariankordi/nwf-mii-cemu-toy/tree/530b3633bebd25354dd152bfa99fa25cbd88e15b/assets/js/qr), [licence zlib](android/QR-LICENSE.md).
* Références de conception consultées dans les manuels [Wii U](https://www.nintendo.co.jp/support/wiiu/pdf/wiiu_emanual.pdf) et [Mii Studio](https://www.nintendo.co.jp/support/manual/wiiu/hardware/miistudio/pdf/manual_haaj.pdf). Les signes distinctifs de leurs titulaires restent leur propriété.
