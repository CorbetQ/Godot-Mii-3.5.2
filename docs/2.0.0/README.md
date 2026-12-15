# Mii Plaza 2.0.0 · Guide illustré

[Installer l’APK signé](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v2.0.0/MiiPlaza-2.0.0.apk) · [Notes de version](../releases/2.0.0.md) · [Historique](../../README.md)

Installe la mise à jour par-dessus Mii Plaza. Pour garder une copie indépendante de tes Mii, de tes tenues et de tes projets, ouvre **Réglages → Sauvegardes** avant de changer de téléphone. Les captures de ce guide utilisent des profils de démonstration.

## Un premier film en quelques minutes

1. Dans **Créer**, choisis un Mii ou utilise Face2Mii. Donne-lui un nom et enregistre-le.
2. Ouvre **Dressing → Style +**. Ajoute une veste puis touche **Armoire → Ranger** pour pouvoir la remettre plus tard. Reviens au Dressing pour appliquer les changements.
3. Dans **Ma Plaza → Création → Poses**, touche **Articuler**. Fais glisser une main, déplace le curseur de la piste puis lève la main un peu plus haut. Une nouvelle clé apparaît. Touche **Lire** pour vérifier le mouvement.
4. Enregistre le geste dans **Projets**. Dans **Cinéma**, touche le geste du premier Mii puis **Mes animations**. Pour inviter quelqu’un, choisis un autre Mii enregistré.
5. Ouvre **Pistes → Dictaphone** ou **Importer**. Choisis le Mii qui parle, reviens au montage puis touche **Lecture**. Exporte le MP4 avant de quitter le studio si tu veux conserver le son.

## 1 · Rendu des personnages

Le rendu en trois tons varie avec la lumière. Une bande de reflet suit les cheveux. Les contacts au col et sur les côtés des vêtements peuvent être assombris, et les matières se distinguent davantage en gros plan. Les manches et les pantalons suivent les articulations. Les mains et les chaussures restent rigides pendant la flexion.

Dans **Réglages → Interface et rendu → Performances et rendu**, active le lissage renforcé puis choisis la qualité **Élevé** pour utiliser le MSAA 4× sur les vues compatibles. Les scènes les plus peuplées réduisent le lissage. Les ombres de contact des tissus sont une approximation locale. La place utilise aussi des ombres projetées.

## 2 · Studio Rouge et grands écrans

Choisis **Rubis**, **Océan**, **Forêt**, **Prune** ou **Corail**. La couleur d’accent personnalisée de l’ancienne version reste réglable dans **Affichage**. Le retour haptique respecte les réglages Android. Choisis **Aucun** pour le désactiver dans l’application. Si tu actives la barre rétractable, touche la poignée au bas de l’écran pour la déployer.

La rotation automatique est facultative. En paysage, l’accueil présente un groupe et des raccourcis à gauche. Plusieurs écrans d’édition utilisent leur propre disposition large. Sur les autres écrans, la navigation et un portrait occupent le panneau latéral.

![Accueil en paysage avec les habitants et les raccourcis](paysage.png)

## 3 · Explorer Ma Plaza

<p>
  <img src="quartier.png" width="228" alt="Place en soirée avec des pétales">
  <img src="ville.png" width="228" alt="Neuf destinations et réglages de la caméra">
</p>

Touche **Ville** pour régler l’heure, changer la météo ou suivre ton Mii. La météo automatique est simulée sur place à partir de la date, de la saison et de l’heure de l’appareil. Les anniversaires enregistrés et plusieurs fêtes du calendrier déclenchent une célébration. Quand les animations sont actives, les Mii se saluent, discutent, dansent et se rapprochent des voisins qu’ils connaissent. Une rencontre spontanée peut renforcer le lien d’un duo une fois par jour.

La carte relie neuf destinations aux activités du même univers. L’hôtel de ville ouvre la bibliothèque, le café les voisins, la boutique la collection, le parc l’arcade et le musée les souvenirs. La fontaine recentre la caméra. Le studio, le cinéma et les appartements ouvrent les modes correspondants. Les lieux utilisent la place commune et les écrans de ces activités. Ils ne disposent pas chacun d’un intérieur 3D explorable.

Touche un Mii pour le voir de près, puis **Suivre**. À partir de six habitants, le nom sous la vue normale donne accès à la recherche. Dans la loupe, glisse pour te déplacer ou utilise deux doigts pour zoomer et tourner. **Retour** quitte la vue rapprochée. Les commandes à l’écran restent disponibles.

## 4 · Face2Mii sur le téléphone

<p>
  <img src="fusion.png" width="228" alt="Trois propositions et raccourcis de correction">
  <img src="indices.png" width="228" alt="Qualité des six groupes de mesures">
</p>

Essaie d’abord une photo de face, puis une seconde sous un éclairage différent. Si la première coupe ou la première monture convient, garde-la dans **Verrous** avant de toucher **+ Combiner**. Face2Mii peut croiser jusqu’à cinq observations. La détection tient compte des reflets sur les lunettes, des cheveux clairs, des zones d’ombre, du menton et de la pilosité. Compare les versions **Fidèle**, **Doux** et **Variante** puis ajuste le résultat dans l’Atelier.

**Fiabilité** indique la qualité et la cohérence des indices mesurés. Une monture brillante, une frange ou un visage à contre-jour peuvent tromper le modèle. Aucun pourcentage de ressemblance n’est déduit. Les exemples ci-dessus utilisent des mesures synthétiques. Le traitement se fait localement avec les modèles intégrés. Les photos sources ne sont pas incluses dans les sauvegardes ni dans les QR.

## 5 · Dressing et armoire personnelle

<p>
  <img src="vestiaire.png" width="228" alt="Superposition d’une veste et d’accessoires">
  <img src="matieres.png" width="228" alt="Matière, épaisseur de semelle et teintes">
  <img src="dessin.png" width="228" alt="Motif peint sur le vêtement">
</p>

- **Couches** permet de combiner une veste ouverte ou fermée, une écharpe, un bijou ou un nœud, un sac et un chapeau. Fais pivoter le Mii pour voir son dos.
- **Matières** propose coton, jean, laine et cuir. Ajuste la semelle et choisis les couleurs de la veste et du sac, des lacets et de la semelle. Les douze modèles de chaussures restent dans le Dressing.
- **Peindre** applique le trait directement sur la zone imprimable du torse. Le motif utilise 12 × 12 cases, quatre encres et une gomme. Ouvre la veste pour voir le motif. **Couture et QR → Image → motif** adapte un PNG ou un JPEG à ce format.
- **Armoire** conserve six tenues par Mii enregistré, en plus de la collection commune. Le QR de tenue contient uniquement la tenue sélectionnée. Utilise la version 2.0.0 des deux côtés pour les nouvelles couches.

## 6 · Poses, animation et son

<p>
  <img src="articulations.png" width="228" alt="Poignées des mains et des pieds">
  <img src="courbe.png" width="228" alt="Courbe de transition entre deux clés">
  <img src="montage.png" width="228" alt="Répliques, mouvements des deux Mii, caméra et son">
</p>

**Poses** conserve jusqu’à 48 clés sur une durée de 1 à 12 secondes. Le déplacement direct calcule la flexion sur le plan de face. Les curseurs permettent d’ajuster la profondeur et les angles. Utilise **Corps → Flexion** pour la précision. **Visage** contrôle notamment les deux yeux, les sourcils, le regard et la bouche. **Outils → Courbe de la clé** permet de modifier les deux points de contrôle de la transition suivante.

Dans **Cinéma**, les trois colonnes correspondent à trois plans de trois secondes. Choisis le mouvement de chaque rôle et la caméra pour chaque plan. Les gestes personnalisés sont adaptés à la durée du plan. Une animation seule garde sa durée propre. La caméra propose le plan fixe, le travelling et le zoom.

| Sortie | Contenu |
|---|---|
| MP4 | 480 × 480 à 15 images/s, vidéo H.264 et piste AAC mono facultative |
| GIF animé | 240 × 240, boucle muette et palette de 256 couleurs |
| QR d’animation | Titre, poses, durée, courbes et boucle, sans son ni données de profil |

Une seule piste audio est chargée à la fois. Le dictaphone utilise l’application d’enregistrement du téléphone si elle accepte cette demande. À défaut, importe le fichier depuis le sélecteur Android. L’ouverture de la bouche réagit au volume sur le rôle choisi. Il n’y a pas d’analyse des phonèmes. L’extrait audio reste en mémoire pendant la séance et ne fait pas partie du projet sauvegardé.

Les QR reçus s’ouvrent en aperçu avant enregistrement. **Partage → QR d’animation → Reçues** conserve les 24 dernières animations acceptées. Retirer un élément de cet historique préserve la copie de travail. Cette bibliothèque entre amis fonctionne hors ligne, sans compte ni catalogue public hébergé.

## 9 · Performances et diagnostic

<p>
  <img src="ambiance.png" width="228" alt="Choix du thème et des retours haptiques">
  <img src="moteur.png" width="228" alt="Réglages du rendu et plafond de fréquence">
</p>

**Réglages → Interface et rendu → Performances et rendu** permet de choisir un plafond de 30, 60 ou 120 images par seconde. L’économiseur Android abaisse le plafond à 30. La définition adaptative agit sur les principales vues 3D. La place charge les portraits par lots et allège certains éléments du décor à distance. Le cache sur disque est limité à 128 vignettes. **Diagnostic et moteur → Vider le cache** retire ces copies et conserve la bibliothèque.

Le diagnostic indique la cadence observée, la mémoire des textures et le moteur graphique. Le plafond choisi dépend des capacités du téléphone, de l’écran et de la température. Sur un appareil compatible, l’essai Vulkan concerne le prochain démarrage complet uniquement. L’application retourne ensuite à OpenGL.

## Vérifications et limites

Les captures ont été produites en exécutant les données exportées de l’APK dans Godot sur ordinateur. Les tests de migration utilisent une sauvegarde synthétique produite par la 1.4.0, avec 500 Mii, six animations, un brouillon, une tenue et un QR d’animation de cette version. La 2.0.0 a relu les données et le QR. Un cas de 48 clés, 36 paramètres et courbes personnalisées a aussi été encodé et décodé.

Les tests Kotlin sur JVM couvrent notamment les formats QR, l’analyse de traits et le décodage du GIF. Les [tests du projet exporté](../../android/test-apk.sh) couvrent l’interface, le dessin, les poses, la caméra, le calcul du volume de voix et les anciens formats. La compilation vérifie les 589 maillages et les 248 textures des portraits.

Le Galaxy S25 FE reste à tester sur appareil, en particulier la caméra en éclairage difficile, le dictaphone, le son et l’image du MP4, la lecture avec TalkBack, les vibrations et l’essai Vulkan. Les fréquences d’affichage et l’autonomie sur ce modèle n’ont pas été mesurées.
