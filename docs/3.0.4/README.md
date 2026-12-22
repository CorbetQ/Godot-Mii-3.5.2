# Cinq thèmes pour Mii Plaza 3.0.4

Choisis **Réglages → Graphismes → Style visuel**. Le style sélectionné règle à la fois le rendu des Mii, les commandes et les arrangements musicaux. Le réglage **Définition rétro** agit sur la 3D. Sur les menus, les pixels suivent la taille du texte et des icônes pour préserver la lecture sur téléphone.

| NES · Accueil | SNES · Musique | Game Boy · Partage | Virtual Boy · Réglages | N64 · Accueil |
|---|---|---|---|---|
| ![Accueil NES](accueil-nes.png) | ![Musique SNES](musique-snes.png) | ![Partage Game Boy](partage-gb.png) | ![Réglages Virtual Boy](reglages-vb.png) | ![Accueil N64](accueil-n64.png) |
| Deux impulsions, triangle et bruit | Huit voix et écho court | Quatre voix et table de 4 bits | Cinq tables et bruit | Douze voix échantillonnées |

Ces aperçus locaux utilisent les vues Android sous Robolectric, API 35, en 720 × 1480. Les vues reçoivent le contenu produit par Rust. Pour l’accueil, le portrait du thème est calculé séparément sur Mesa puis placé dans la vue de test. L’apparence dépend de la densité et de la taille des caractères du téléphone.

## Ce qui change au toucher

Les cadres, les onglets, les boutons de navigation, les interrupteurs et les curseurs mettent la sélection en évidence par leur relief et leurs marqueurs. Le même dessin sur grille sert aux listes, aux fenêtres de confirmation, aux contrôles de Face2Mii et au cadre du scanner. Le clavier, le sélecteur de fichiers et les autres fenêtres système gardent l’apparence Android. Les QR, les aperçus caméra et les échantillons de couleur conservent leurs données d’origine.

Les 53 motifs sont dessinés dans [PixelIcons.kt](../../android/src/main/java/fr/corbetq/plaza/PixelIcons.kt). Chaque profil choisit ses encres. Les [cinq alphabets](polices/README.md) ont une graisse courante et un gras. Les deux thèmes monochromes utilisent chacun quatre tons pour le décor.

![Les icônes selon la console](icones.png)

## Ce qui change à l’écoute

Avec la musique d’origine, ouvre **Partage**. La basse et le rythme ouvrent le choix du canal. Le réglage ajoute la mélodie. La lecture du QR allège l’harmonie et retire la batterie. Dans l’Atelier, passe du visage aux cheveux pour changer d’instrument. Si une piste personnelle joue à l’accueil, **Réglages → Musique et sons → Reprendre la musique d’origine** permet d’entendre l’arrangement intégré.

Les [partitions, voix, mesures et commandes pour écouter les extraits](musique.md) décrivent les 95 rendus. Les voix et les timbres reprennent les contraintes des consoles avec des approximations adaptées au téléphone. Sur N64, le choix de douze voix correspond au mixage de Mii Plaza.

## Contrôles

Les tests JVM couvrent les palettes, les motifs et les banques de notes. Le [parcours sur émulateur](../../android/smoke.py) démarre l’APK dans chacun des cinq styles, vérifie la couleur d’en-tête et le démarrage du lecteur audio et recueille des captures. Les données de test sont réservées à l’émulateur éphémère. Ces contrôles ne mesurent ni le confort de lecture en plein soleil ni le rendu des haut-parleurs d’un téléphone physique.

Pour l’APK signé 3.0.4, la vérification locale retrouve les 3 376 ressources de la scène et du contenu. L’APK pèse 89 996 747 octets, soit 1,33 Mio de plus que la version 3.0.3. Les 55 tests JVM et 80 tests Rust passent. Un test Rust de mesure reste exclu de la suite courante.
