# Créer et échanger une animation

## Un premier geste

1. Dans **Ma Plaza → Création → Poses**, sélectionne le Mii avec les flèches du portrait. Glisse sur le personnage pour le faire pivoter et touche-le deux fois pour le remettre de face.
2. Ouvre **Modèles → Animations → Coucou**. Les losanges représentent les sept poses clés de ce salut. Les neuf modèles animés remplacent la piste en cours. Tu peux annuler avec ↶ ou conserver d’abord une copie dans **Projets**.
3. Mets en pause et touche le troisième losange. Dans **Visage**, essaie un autre œil ou une autre bouche. Le bouton **Origine** rétablit la forme du Mii. Ses traits en bibliothèque restent intacts.
4. Appuie sur **Lire**. Utilise **Projets**, donne un titre à ta création et touche **Enregistrer ici**.

<p>
  <img src="modeles.png" width="216" alt="Modèles animés et clés du salut">
  <img src="visage.png" width="216" alt="Réglages indépendants des paupières">
  <img src="yeux.png" width="216" alt="Galerie des yeux">
</p>

## Créer à partir d’une pose

**Outils → Nouvelle animation** commence avec une clé de repos. Modifie cette pose, puis déplace le curseur sur la piste et change un réglage. Une clé se crée à cet instant. **＋ Clé** duplique la pose sélectionnée un peu plus loin ou entre deux clés. **Copier**, puis **Coller**, permet de reproduire une pose ailleurs. Les deux flèches autour de **Lire** vont directement à la clé précédente ou suivante.

- **Corps** permet de lever chaque bras et de l’avancer séparément, de régler l’écart et le pas des jambes, d’orienter la tête et le buste sur trois axes et de faire sauter le Mii.
- **Visage** donne accès aux 80 yeux, aux 28 sourcils et aux 52 bouches. Choisis les deux yeux ensemble ou séparément. Règle la fermeture de chaque œil, l’angle et l’asymétrie des sourcils, l’ouverture et la largeur de la bouche. Touche **Hauteur** pour passer de son angle à sa position verticale. **Détails** règle la taille, l’inclinaison, la hauteur et l’écart des yeux.
- **Modèles** contient neuf expressions, neuf postures et neuf animations. Une posture ou une expression modifie la pose courante. Une animation propose une piste complète.
- **Animation → Déplacer** permet de glisser sur la piste pour décaler la clé sélectionnée entre ses voisines. La première clé reste à zéro. **Retirer** supprime une clé. La durée va de 1 à 12 secondes. Le réglage × modifie seulement la vitesse de prévisualisation.
- Chaque clé commande la transition qui suit. Touche le nom de la transition pour parcourir **Douce**, **Linéaire**, **Accélération**, **Freinage** et **Palier**. Les dessins des yeux, des sourcils et de la bouche changent à la clé. Les angles et les tailles évoluent selon la transition.
- **Outils** permet d’inverser gauche et droite, de réinitialiser une partie de la pose ou d’inverser la chronologie. **Fermer la boucle** copie la première pose à la fin et active la répétition. Les deux flèches du bandeau rouge permettent d’annuler et de rétablir les modifications de la session.

<p>
  <img src="corps.png" width="216" alt="Réglages des épaules">
  <img src="bouches.png" width="216" alt="Choix de la bouche">
  <img src="piste.png" width="216" alt="Réglages de durée et de transition">
</p>

## Envoyer et recevoir un QR

Depuis **Partage → Envoyer → QR d’animation**, choisis le brouillon ou un des six projets. Vérifie le mouvement, touche **Afficher le QR**, puis **Enregistrer** ou **Partager**. Le raccourci **Poses → Utiliser → Partager un QR d’animation** envoie directement le montage courant. Le QR contient le titre, la durée, la boucle, les clés et les transitions. Les coordonnées du Mii, son apparence de base, ses vêtements et les autres projets restent sur le téléphone. Évite d’inclure une information privée dans le titre.

Sur le deuxième téléphone, ouvre **Partage → Recevoir → Scanner un QR** ou **QR en image**. Essaie le mouvement sur plusieurs Mii avec les flèches. **Refuser** quitte l’aperçu. **Enregistrer dans mes projets** demande un emplacement et confirme tout remplacement. Dans **Poses → Projets**, touche **Ouvrir** pour modifier l’animation reçue.

<p>
  <img src="partage_anim.png" width="216" alt="Envoyer un QR d’animation">
  <img src="reception.png" width="216" alt="Aperçu de l’animation reçue">
  <img src="destination.png" width="216" alt="Choix de l’emplacement de sauvegarde">
</p>

### Essaie le salut Coucou

Scanne ce code depuis un autre écran ou [télécharge son PNG](coucou-qr.png) pour le lire sur le même téléphone. Les deux appareils doivent utiliser Mii Plaza 1.3.12 ou plus récent. Les consoles ne lisent pas ce format Plaza.

<img src="coucou-qr.png" width="300" alt="QR du modèle Coucou">

## Studio photo et Cinéma

Dans **Utiliser**, fige l’instant affiché au Studio photo ou choisis **Tourner un film**. La vidéo autonome joue la piste une fois à vitesse normale sur le décor choisi. L’export Android produit un MP4 H.264 sans son, en 480 × 480 à 15 images par seconde.

Dans **Création → Cinéma**, sélectionne un plan et touche le nom du geste de l’acteur, puis **Mes animations**. Le plan adapte la piste à trois secondes. Chaque rôle utilise sa propre copie, même si tu modifies ensuite l’original. Enregistre le film dans **Projets** pour conserver le montage.

<p>
  <img src="projets.png" width="216" alt="Les six emplacements de sauvegarde">
  <img src="video.png" width="216" alt="Prévisualisation de l’export vidéo">
</p>

Les captures utilisent des Mii de démonstration et les ressources de l’APK dans Godot. Les essais du QR utilisent le générateur Android et le lecteur ZXing. La lecture par caméra et l’encodeur matériel restent à vérifier sur téléphone.
