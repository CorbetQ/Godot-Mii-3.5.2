# Utiliser un Mii dans l’éditeur officiel

Ouvre **Partage → Consoles**, choisis la console puis sélectionne ton Mii avec les flèches. L’original reste dans la bibliothèque. Le téléphone prépare une copie adaptée, avec un nom de dix caractères au maximum. La pose, l’anniversaire et la tenue de Plaza restent sur le téléphone.

## Wii et Nintendo Switch

1. Sur le téléphone, compare le portrait de départ à l’aperçu de la console. Choisis le genre puis touche **Ouvrir la fiche**. Sur la console, commence avec un Mii par défaut.
2. Sélectionne d’abord le modèle indiqué. Compte les lignes à partir du haut et les colonnes à partir de la gauche. Dans la grille, la case rouge correspond au modèle. Si la coiffure ou les yeux proposent plusieurs pages, vérifie aussi le numéro de page.
3. Applique les réglages à partir de la position initiale du modèle. Par exemple, « Monter × 2 » signifie deux pressions vers le haut. Sur Switch, « Toutes les couleurs » utilise la grande palette. Sur Wii, certaines formes et couleurs doivent être remplacées par une approximation.
4. Appuie sur **Suivant** pour passer au trait suivant. **Fiche texte** enregistre les dix étapes en une seule fois. À la fin, sauvegarde le Mii dans l’éditeur de la console.

Exemples pour Éloi · [Fiche Wii](Fiche-Mii-Wii.txt) · [Fiche Switch](Fiche-Mii-Switch.txt)

<p>
  <img src="wii.png" width="210" alt="Comparaison des portraits">
  <img src="guide0-2.png" width="210" alt="Coiffure Wii à la page deux">
  <img src="guide2-4.png" width="210" alt="Yeux Switch et réglages depuis le modèle de départ">
</p>

## Wii U et 3DS

Dans **Partage → Consoles → Wii U / 3DS**, sélectionne **Afficher le QR**, puis utilise la fonction de lecture des QR de l’éditeur officiel. Si nécessaire, choisis **QR simple** sur le téléphone pour agrandir le code. Dans l’autre sens, affiche le QR de la console, puis utilise **Lire un QR → Scanner un QR** sur le téléphone. Vérifie le portrait avant de confirmer l’importation. **QR en image** accepte aussi une capture.

## Formats et limites

L’application n’utilise aucun relais. La fiche Wii et Switch est une aide à la saisie manuelle. Android standard ne fournit pas à l’application l’interface radio requise par les échanges propriétaires Nintendo. Le Bluetooth et Wi-Fi Direct d’Android ne permettent pas de rejoindre la session Mii Maker.

**Partage → Recevoir → Ouvrir un fichier** accepte les données Wii RFL de 74 octets, ou 76 avec CRC. Sur Android, le lecteur Mii Maker accepte également un bloc CFPB de 512 octets, une trame de données PRNN de 1 464 octets ou un message UDS déjà déchiffré de 1 486 octets avec en-tête LLC. Il lit le premier Mii présent dans un bloc complet et vérifie son intégrité. Ces formats servent aux fichiers déjà disponibles. Le lecteur ne capture aucune émission et n’établit aucune session radio.

Les tests vérifient les emplacements des sélecteurs, la conversion des 132 coiffures, les deux palettes, les fichiers endommagés et la navigation. Les données Mii Maker ont été comparées à une session simulée. Les positions et les échanges restent à confirmer sur consoles physiques.

## Références techniques

- [WiiBrew, format Wii](https://wiibrew.org/wiki/Mii_data)
- Ordre des sélecteurs consulté dans [MiiJS](https://github.com/Stewared/MiiJS/blob/de10c3c5237fbf18da88ac860f5c0ac7ad1a3b4b/data.js) et [Mii to Instructions](https://github.com/sticks-stuff/mii-to-instructions/blob/18957d0bbb3c4d798a12413de6b97aa5336068ec/maps_Switch.json)
- Structure des messages de [Miidrop](https://github.com/finthetechguy/miidrop/tree/b8f2a8e515cd94be9766c37c981d1be63d24ebb0/crates/miidrop/src), [licence MIT](../../android/src/main/res/raw/miidrop_license.txt)
