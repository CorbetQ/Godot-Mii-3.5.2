# Studio photo · Guide de prise de vue

[Télécharger les trois fiches illustrées en PDF](Studio-photo.pdf)

## Choisir un cadrage

| Scène | Portrait | Tête |
| --- | --- | --- |
| <img src="fiche-trio.png" width="240" alt="Groupe dans le parc"> | <img src="fiche-buste.png" width="240" alt="Buste du Mii devant la ville"> | <img src="fiche-tete.png" width="240" alt="Tête du Mii sur fond transparent"> |
| De un à huit Mii en pied. | Visage et haut du corps du Mii actif. | Tête seule avec cheveux, lunettes et coiffe. |

**Pour créer un autocollant**, choisis **Tête**, puis **Décors → Transparent**. Dans **Personnages**, incline le visage, choisis son humeur et règle l’angle. Touche **Photo PNG**. Le damier sert à repérer les zones transparentes et disparaît à l’export.

Tu peux revenir à **Scène** après un gros plan. La disposition du groupe reste en mémoire. Le cadrage automatique laisse une marge autour de la coiffure et des accessoires. Un zoom ou un déplacement manuel peut recadrer le sujet. Pour retrouver le cadrage de départ, touche la cible entre **Zoom** et **Angle**.

## Composer un groupe

1. Dans **Personnages**, touche **+ Ajouter**. Cherche un prénom ou choisis un portrait. L’ajout réorganise le groupe pour faire de la place au nouvel arrivant.
2. Sur la scène, touche un Mii ou utilise les flèches autour du prénom. Glisse le Mii pour le déplacer. Pince ou utilise les boutons de zoom pour régler sa taille.
3. Choisis une **Pose** ou une **Humeur**. Pour un instant précis, touche **Animer**, choisis un mouvement puis **Figer pour la photo**.
4. Touche le prénom pour remplacer le Mii actif. La corbeille le retire uniquement de la scène. Dans ce mode, la cible replace tout le groupe.

<img src="fiche-ajouter.png" width="260" alt="Recherche et sélection par portrait"> <img src="fiche-scene.png" width="260" alt="Vignettes des six décors du studio"> <img src="fiche-legende.png" width="260" alt="Position et taille de la légende">

## Finaliser la photo

- **Décors** propose cinq lieux et un fond transparent. L’espace se débloque à cinq étoiles.
- **Effets** permet de choisir la lumière, le filtre et le cadre. Le filtre coloré reste suspendu sur le fond transparent.
- **Texte** place une légende en haut ou en bas, dans deux tailles, avec ou sans étoiles.
- En bas, le chronomètre active le compte à rebours de trois secondes. **Annuler la prise** ou le bouton Retour l’interrompt.
- Le bouton de résolution alterne entre **1 080 × 1 080** et **2 160 × 2 160**. **Photo PNG** enregistre la photo et l’avion ouvre le partage Android. Le retardateur et la résolution sont mémorisés dans les préférences.

Le bouton en haut à droite fait pivoter l’interface. La photo reste carrée.

<img src="nuit-paysage.png" width="800" alt="Studio en paysage avec aperçu à gauche et outils à droite">

## Rendu et vérifications

Chaque gros plan utilise le modèle 3D du Mii actif. Le cadrage tient compte des volumes visibles de sa tête après application de la pose figée. Le corps est masqué dans la vue Tête. Le décor occupe une couche distincte pour éviter que le sol ou les ombres de pieds traversent le portrait. Les commandes et le damier restent hors du rendu PNG.

Les tests Godot couvrent les six fonds et cinq prises supplémentaires, dont une couronne en 2 160 px, un chapeau avec une animation figée, un buste et une tête inclinée. Ils comparent le rendu et l’aperçu ramenés à 128 × 128 px, contrôlent les marges transparentes et vérifient le retour au groupe. Les interactions de déplacement et de pincement utilisent des événements simulés. Les captures proviennent du rendu Godot sur ordinateur. Le confort tactile et la mémoire lors d’un export haute définition restent à confirmer sur téléphone.
