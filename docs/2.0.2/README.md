# Recréer un Mii avec la fiche illustrée

Dans **Partage → Consoles**, choisis **Wii** ou **Switch**. Les flèches permettent de changer de Mii. Sélectionne ensuite **Masculin** ou **Féminin** pour choisir le modèle de départ dans l’éditeur de la console.

<p>
  <img src="guide-export.png" width="216" alt="Choix de la console, du Mii et du genre">
  <img src="guide-start.png" width="216" alt="Modèle de départ féminin et réglages du profil">
  <img src="guide-eye.png" width="216" alt="Étape des yeux avec la grille du modèle et les appuis">
</p>

**Exporter en PDF** ouvre le sélecteur de fichiers Android. Le document contient toujours les dix étapes, même quand tu l’enregistres depuis le milieu de la fiche. Pour l’envoyer, utilise l’avion en papier en haut de la fiche puis choisis une application. **Fiche texte** enregistre une version légère. Si tu quittes la page pendant le calcul, l’export s’arrête.

### Deux exemples

- [Yanis sur Wii, départ masculin](Fiche-Mii-Wii-M.pdf) montre notamment une coiffure adaptée au catalogue de la Wii, une moustache et des lunettes.
- [Éloïse sur Switch, départ féminin](Fiche-Mii-Switch-F.pdf) montre une coiffure inversée, la palette étendue, les yeux et le grain de beauté.

### Comment lire la fiche

| Page | Étapes | Repère |
| --- | --- | --- |
| 1 | 01 · Profil et proportions | Pars de zéro. Compare le modèle de gauche au Mii qui apparaît sur la console. Aligne les curseurs avec les points colorés. |
| 2 | 02 · Visage et 03 · Cheveux | Ouvre la page du modèle indiquée sous le portrait. Compte depuis 1, de haut en bas puis de gauche à droite. |
| 3 | 04 · Sourcils et 05 · Yeux | Choisis la forme avant les ajustements. « Relever × 1 » tourne les coins externes d’un cran vers le haut. |
| 4 | 06 · Nez et 07 · Bouche | « Par défaut » signifie que le réglage de la forme sélectionnée convient déjà. Certaines bouches ont une couleur fixe. |
| 5 | 08 · Pilosité et 09 · Lunettes | Compare la barbe, la moustache puis la monture. Seuls les accessoires présents ont des réglages de taille et de position. |
| 6 | 10 · Grain de beauté et contrôle | Vérifie la position sur le portrait. Compare les deux versions, saisis le nom adapté et enregistre le Mii sur la console. |

Le PDF reprend la couleur d’ambiance choisie dans Plaza et garde un fond clair pour l’impression. Sa création fonctionne hors ligne. Il contient le nom affiché, les illustrations et les réglages de recréation. Le fichier ne contient ni sauvegarde de la bibliothèque, ni identifiant de l’appareil, ni photo utilisée par Face2Mii. Vérifie le prénom et les portraits avant de les partager.

### Fidélité et limites

Le genre sélectionné sert à choisir le point de départ. Le Mii de ta bibliothèque ne change pas. Les proportions sont exprimées en pourcentage de la course du curseur et sur l’échelle de 0 à 127. Sur la console, utilise le dessin si le curseur n’affiche aucun nombre. Les portraits sont calculés dans Plaza. La lumière, la tenue et certaines formes peuvent différer sur la console. Le nom de console est limité à dix caractères compatibles. Les signes absents de la police intégrée sont indiqués par leur code Unicode.

Les fiches concernent la recréation manuelle sur Wii et Switch. Le chemin [Wii U / 3DS](../1.3.8/README.md) conserve l’échange par QR. Les contrôles automatisés ne remplacent pas un essai sur console physique.

### Repères pour les contributeurs

- [Données de la fiche](../../mobile/scripts/console_recipe.gd) et [interface](../../mobile/scripts/console_link.gd). Les valeurs de départ sont vérifiées par rapport à [DefaultM](../../mods/Timimimi.Mii/Assets/Mii/Charinfo/DefaultM.charinfo) et [DefaultF](../../mods/Timimimi.Mii/Assets/Mii/Charinfo/DefaultF.charinfo). Les rotations partent de l’angle neutre propre à la forme sélectionnée.
- [Mise en page et rendu 3D](../../mobile/scripts/console_book.gd) et [écriture PDF](../../mobile/scripts/guide_pdf.gd). Un seul espace de rendu est réutilisé. Le document intègre les portraits, les grilles vectorielles et les deux graisses de [Nunito sous licence OFL](../../mobile/art/OFL.txt).
- Les sélecteurs reprennent les [références des fiches de la version 1.3.8](../1.3.8/README.md#références-techniques). Les coiffures réversibles et les bouches colorables ont été rapprochées des tables [flip](https://github.com/sticks-stuff/mii-to-instructions/blob/18957d0bbb3c4d798a12413de6b97aa5336068ec/flip.json) et [mouthColor](https://github.com/sticks-stuff/mii-to-instructions/blob/18957d0bbb3c4d798a12413de6b97aa5336068ec/mouthColor.json).
- Pour reproduire les exemples, exécuter `android/test-apk.sh chemin/vers/APK` avec Godot 4.7.2, un affichage OpenGL et un répertoire existant défini dans `PLAZA_CAPTURES`. Le [test de la fiche](../../mobile/tests/guide.gd) intercepte les données transmises au module Android pour contrôler le document sans l’envoyer à un tiers.
