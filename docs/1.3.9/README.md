# Guide de Ma Plaza

Depuis l’accueil classique, touche **Ma Plaza** en bas à droite. Les réglages restent dans la barre du bas. Si la bibliothèque est vide, quelques Mii illustrent les activités sans y être enregistrés.

## Vie du quartier

1. **Place animée**. Touche **Agrandir** pour ouvrir la vue verticale. **Au démarrage** bascule entre la place et l’accueil classique au prochain lancement. La loupe ouvre quatre flèches directionnelles. Touche une flèche pour un pas ou maintiens-la pour continuer. Les boutons + et − règlent la distance. Touche un voisin pour le saluer. **Retour** quitte successivement le gros plan, la loupe et la grande vue. Désactiver les animations supprime les déplacements et le flou. La place accueille le Mii sélectionné et les premiers voisins actifs de la bibliothèque, dans la limite de 500 personnes. Les autres restent accessibles depuis la bibliothèque.
2. **Maison**. Sélectionne un habitant enregistré avec les flèches. Touche les boutons pour faire défiler murs, sols, fauteuils et objets. Les trophées apparaissent sur l’étagère.
3. **Journal**. Trois sujets fictifs par jour mettent en scène les habitants. Les textes sont construits sur le téléphone à partir de phrases écrites en français.
4. **Caractère**. Règle énergie, sociabilité et malice. L’entente dépend des différences entre profils et des salutations. Les liens sont locaux. Les homonymes partagent le même compteur de salutations.

<p>
  <img src="square.png" width="210" alt="Place en 3D">
  <img src="lens.png" width="210" alt="Commandes de la loupe">
  <img src="grand500.png" width="210" alt="500 habitants sur la place">
</p>

## Création

5. **Face2Mii**, dans Échanges. Après la première photo, compare les profils Fidèle, Doux et Variante. **Verrous** permet de figer des groupes de traits. **Combiner une photo** ajoute une autre vue du même visage, jusqu’à cinq. Utilise des prises de vue de face ou légèrement décalées. La dernière miniature sert à la comparaison pendant la session. Le moteur de détection est celui de la version précédente. Les mesures sont combinées localement, sans entraînement ni transfert.
6. **Fusion**. Fais défiler les deux parents, règle la part d’héritage du second, puis choisis **Autre mélange** ou **Retoucher**. Le résultat devient un nouveau Mii.
7. **Couture**. Change le col et les manches. **Image → motif** adapte le centre de l’image à une grille de 12 × 12 en quatre couleurs. La grille du dressing permet ensuite de peindre les détails. Le QR transporte une tenue Plaza sans joindre le visage. Lis-le depuis Partage, puis confirme son ajout à Mes tenues.
8. **Poses**. Règle les bras, jambes, tête, paupières, sourcils et bouche. Chaque emplacement conserve une pose. **Studio photo** ouvre une nouvelle composition avec la pose affichée.
9. **Cinéma**. Choisis un acteur et un décor. Sélectionne chacun des trois plans pour changer son geste, son mouvement de caméra et son dialogue. La lecture dure neuf secondes. L’export Android utilise l’encodeur H.264 du téléphone, à 480 × 480 et 15 images par seconde, sans piste audio. Les plans restent dans la session en cours.

<p>
  <img src="mix.png" width="210" alt="Fusion de deux Mii">
  <img src="cinema.png" width="210" alt="Montage de trois plans">
  <img src="room.png" width="210" alt="Appartement personnalisé">
</p>

## Jeux et récompenses

10. **Mii Party**. De un à quatre joueurs se passent le même téléphone. Chacun a cinq essais dans la course, le bowling, le calcul express, les réflexes ou la danse. La séquence des défis est la même pour tous.
11. **Qui est-ce ?**. Les réponses aux questions éliminent les portraits incompatibles. Touche le Mii que tu soupçonnes. Des exemples complètent les petites bibliothèques.
12. **Mèmes**. Choisis un Mii, un décor parmi quarante et une pose. Saisis la bonne réponse en premier, puis trois propositions différentes. Le jeu mélange les choix. Partage ou importe un fichier de 30 scènes au maximum. Le pack contient les noms et apparences, sans anniversaire ni identifiant interne.
13. **Collection**, dans Vie. Les étoiles gagnées permettent d’acheter des tenues dont une proposition saisonnière. Les anciens déblocages restent acquis. Remporte une partie de Mii Party ou une enquête, puis réclame le bonus quotidien. Les trophées de bronze, d’argent et d’or sont liés aux paliers de 5, 15 et 30 étoiles cumulées.

## Échanges

14. **PlazaPass**. Sur le même réseau Wi-Fi local, choisis le Mii à partager. Les deux personnes envoient le nom, l’apparence, la tenue et le total d’étoiles, avec leurs mèmes si elles activent l’option. L’une touche **Inviter un ami**, l’autre **Scanner son invitation** puis confirme. Le QR temporaire donne accès à l’échange pendant 90 secondes. Ne le montre qu’à la personne voulue. L’import en bibliothèque exige une confirmation distincte. Un réseau isolant les appareils peut empêcher la connexion. Il n’y a ni serveur central, ni découverte en arrière-plan.
15. **Console2Mii**. Choisis Wii ou Switch puis importe un portrait recadré pour estimer les couleurs et les lunettes. Pour chaque trait, sélectionne la catégorie et la page, puis importe une capture recadrée sur la grille. Vérifie la case détectée grâce à la bordure de sélection et touche la bonne case si nécessaire. Les réglages fins se font dans l’Atelier. Il ne s’agit pas d’un transfert radio.

## Vérification technique

Les commandes suivantes s’exécutent à la racine du dépôt avec Godot 4.7.2 et un affichage OpenGL. Les tests utilisent une bibliothèque temporaire. Le test de charge est distinct des dix suites de l’APK.

```bash
./android/test-apk.sh chemin/vers/MiiPlaza-1.3.9.apk
PLAZA_TEST=1 XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --resolution 432x768 --path mobile --script res://tests/crowd.gd
```

Le test de charge crée 510 entrées, vérifie la limite à 500, le recul de la caméra, le cadrage et la sélection du dernier habitant. Cinq Mii au premier plan emploient leurs modèles animés. Les autres utilisent des vues calculées depuis les modèles 3D et regroupées en lots. Le modèle complet est chargé pour le gros plan. Le temps de première arrivée dépend du nombre d’apparences différentes et de la puissance du téléphone.
