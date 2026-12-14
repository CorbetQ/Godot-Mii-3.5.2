# Les animations de Mii Plaza 1.3.10

## Arrivée par QR

Dans **Partage → Recevoir**, scanne un QR Mii Plaza, Wii U, 3DS ou Switch 2. Tu peux aussi choisir son image. Après lecture, le Mii bondit et te salue. Touche le saut pour le passer. **Annuler** et **Retour** fonctionnent dès le début. Seul **Enregistrer** ajoute le personnage à ta bibliothèque. Si le Mii existe déjà, le bouton devient **Importer une copie**.

<p>
  <img src="bond.png" width="216" alt="Mii en plein saut">
  <img src="arrivee.png" width="216" alt="Confirmation après l’atterrissage">
</p>

## Face2Mii

Choisis un visage dans la galerie ou sur une photo que tu viens de prendre. Touche **Créer mon Mii**. Un bloc portant la miniature du visage tombe sur le personnage. Le Mii soulève le bloc le temps de l’analyse. Dès que le résultat est disponible, tu peux passer la fin de la séquence.

Si le portrait est prêt, le Mii projette le bloc et dévoile son visage. Si la création échoue, il laisse tomber le bloc et soupire. Le message suivant explique comment réessayer. Si une nouvelle photo a échoué, **Garder le portrait précédent** permet de reprendre les retouches.

<p>
  <img src="bloc.png" width="216" alt="Mii portant le bloc">
  <img src="reussite.png" width="216" alt="Le Mii se libère du bloc">
  <img src="essai.png" width="216" alt="Le Mii abandonne et propose une autre photo">
</p>

Les captures utilisent un portrait de démonstration et des réponses Android simulées. Sur Android, la miniature provient du visage sélectionné. Elle reste en mémoire pendant la session Face2Mii. La bibliothèque n’enregistre aucune photo. La recherche d’un visage dans l’image précède la création. Si la sélection a été annulée, le Mii ne joue pas la scène d’échec.

## Les douze nouveaux gestes

Dans **Accueil → Animations → Nouveaux**, choisis Grand bond, Effort, Soupir, Ta-da !, Défilé, Coup de cœur, Curiosité, Atchoum, Timidité, Disco, Héros ou Youpi ! Le bouton **Classiques** ramène aux douze gestes de départ. Le curseur permet de choisir l’instant à figer pour le Studio photo. Les gestes sont également disponibles dans Cinéma et Mèmes.

<p>
  <img src="galerie.png" width="216" alt="Deuxième page des gestes">
  <img src="favori.png" width="216" alt="Cœurs lors de l’ajout aux favoris">
  <img src="dressing.png" width="216" alt="Tenue surprise dans le dressing">
</p>

Dans le **Dressing**, touche **Surprise** en vue entière pour faire tourner le Mii. La place, les favoris, la collection et les jeux ont aussi de nouvelles réactions. Pour obtenir directement les résultats, choisis **Réglages → Animations auto → Non**. Le réglage des sons reste indépendant.

## Vérification

À la racine du dépôt, exécute `./android/test-apk.sh chemin/vers/MiiPlaza-1.3.10.apk` avec Godot 4.7.2 et un affichage OpenGL. La suite `arrivals` vérifie les retours du lecteur QR et de Face2Mii, les annulations, le mode sans animations automatiques, la conservation du dernier portrait et l’envoi d’une nouvelle pose au Studio photo. Les tests Android vérifient aussi la remise unique du portrait entre l’écran de sélection et l’analyse locale.
