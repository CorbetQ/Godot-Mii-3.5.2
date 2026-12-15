# Mii Plaza 1.4.0 · Audit de l’interface et du rendu 3D

[Rapport illustré de huit pages](Audit-Mii-Plaza-1.4.0.pdf) · [Notes de version](../releases/1.4.0.md) · [Mesures 1.3.14](mesures-1.3.14.json) · [Mesures 1.4.0](mesures-1.4.0.json)

Comparaison entre les éditions Android publiques 1.3.14 et 1.4.0, code de version 24. Les captures proviennent des projets extraits des APK signés et exécutés dans Godot sur ordinateur. Les personnages sont des modèles de démonstration.

## Résultats principaux

- **Lisibilité**. Les 16 vues passent de 89 à 1 libellés sous 15 unités. Les 287 commandes visibles comptées en 1.4.0 ont un nom explicite. Les essais couvrent les thèmes clair et sombre.
- **Personnages**. Sur les trois tenues de référence, la géométrie passe de 45 792 à 28 272 triangles. Les 837 ressources de portrait sont conservées.
- **Place**. Pour 500 habitants, le nombre théorique de triangles des éléments répétés diminue de 47,6 %. La mesure séparée avec déplacements actifs figure plus bas. Les performances sur le Galaxy S25 FE restent à mesurer.

<p>
<img src="accueil-avant.png" width="214" alt="Accueil de la version 1.3.14">
<img src="accueil.png" width="214" alt="Accueil en 1.4.0">
<img src="nuit.png" width="214" alt="Accueil nocturne en 1.4.0">
</p>

## 1. Design et navigation

| Priorité | Constat en 1.3.14 | Modification en 1.4.0 |
|---|---|---|
| Haute | Certains textes de la navigation utilisaient une taille de 13 unités. Le même espace était réservé aux mots courts et à Bibliothèque. | Largeur redistribuée dans la barre fixe. Augmentation des libellés selon l’espace disponible. Un trait et une pastille signalent la destination active. |
| Haute | La coiffure sélectionnée se distinguait par un contour de couleur. | Une coche et un libellé de sélection complètent le contour. Les onglets de la place et de ses activités disposent aussi d’un trait. |
| Haute | La sélection directe devenait délicate quand la caméra reculait devant une foule. | Au-delà de dix habitants, les boutons des premiers personnages projetés sous 40 unités de large cèdent le relais au toucher de la scène. Dès six habitants, le nom sous la vue normale ouvre la recherche de la bibliothèque. |
| Moyenne | La silhouette reposait sur une ombre diffuse. Les raccourcis et les écrans de portrait manquaient de repères communs. | Un socle et des anneaux situent le Mii. L’Atelier, le Dressing, la fiche et le partage suivent le même traitement. Les icônes restent monochromes. |
| Moyenne | Les couleurs des marges Android étaient codées à deux endroits. | Avant Android 15, la barre système reprend la couleur réelle du bas de l’écran. Sur Android 15 et suivants, l’application prolonge son fond derrière la zone des gestes. |

La hiérarchie Studio Rouge et les cinq destinations de navigation restent en place. Dans **Tous les outils**, « lecture » et « contraste » ouvrent une nouvelle destination parmi 35. Les filtres de la bibliothèque sont restaurés au retour du sélecteur.

## 2. Accessibilité et confort de lecture

<p>
<img src="lecture.png" width="214" alt="Aperçu de lecture en contraste renforcé">
<img src="lecture-nuit.png" width="214" alt="Options en mode nocturne">
<img src="atelier-lisible.png" width="214" alt="Atelier en contraste renforcé">
</p>

**Réglages → Accessibilité** propose deux nouvelles préférences, désactivées par défaut pour les sauvegardes antérieures. Le texte agrandi ajoute jusqu’à deux unités aux libellés courants quand la boîte le permet. L’algorithme tient compte de la hauteur puis mesure la largeur avec la police réelle. Un prénom très long peut encore être abrégé. Le contraste renforcé fonce ou éclaircit l’encre et renforce les bordures des commandes.

Le texte des boutons sur fond opaque conserve sa couleur préférée lorsqu’elle offre un rapport de luminance suffisant. Sinon le moteur choisit le noir ou le blanc. Le calcul utilise les composantes sRGB linéarisées, avec un seuil de 4,5 pour 1. Le test examine les sept accents au repos, en survol, en pression et en pression avec survol, ainsi que les textes indicatifs de saisie dans les deux thèmes. Les états désactivés et les images de fond nécessitent une observation complémentaire.

Les champs reprennent leur intitulé, les curseurs indiquent le trait réglé, les touches plus et moins nomment leur action et le retour depuis un gros plan cite le Mii. Les boutons acceptent le focus du clavier avec un contour dédié. Une vérification de bout en bout avec TalkBack reste nécessaire.

**Animations auto** et **Flou de mouvement** conservent leurs réglages existants. Couper les mouvements supprime la réduction des boutons à la pression et le flou, y compris dans la loupe. Les jeux et les animations lancées volontairement conservent leurs commandes.

### Relevé par vue

Les colonnes indiquent 1.3.14 → 1.4.0. Les vues font 432 × 900. Le comptage inclut les boutons, curseurs et champs visibles de la fenêtre principale. Il additionne les apparitions d’une même commande sur des pages différentes. La colonne « petits textes » compte les nœuds Label non vides sous 15 unités. Les textes intégrés aux boutons sont contrôlés séparément pour les débordements. Le seuil de 40 unités sur chaque axe est le seuil interne du projet. Il ne garantit pas une dimension physique de 48 dp sur Android.

| Vue | Captures | Commandes | Petits textes | Sans nom | Cibles sous 40 |
|---|---|---:|---:|---:|---:|
| Premier lancement | [Avant](bienvenue-avant.png) · [Après](bienvenue.png) | 15 → 15 | 5 → 0 | 0 → 0 | 0 → 0 |
| Accueil | [Avant](accueil-avant.png) · [Après](accueil.png) | 16 → 16 | 5 → 0 | 0 → 0 | 0 → 0 |
| Accueil de nuit | [Avant](nuit-avant.png) · [Après](nuit.png) | 16 → 16 | 5 → 0 | 0 → 0 | 0 → 0 |
| Création | [Avant](creer-avant.png) · [Après](creer.png) | 18 → 18 | 8 → 0 | 0 → 0 | 0 → 0 |
| Bibliothèque | [Avant](bibliotheque-avant.png) · [Après](bibliotheque.png) | 21 → 21 | 5 → 0 | 1 → 0 | 0 → 0 |
| Fiche | [Avant](fiche-avant.png) · [Après](fiche.png) | 10 → 10 | 1 → 0 | 1 → 0 | 0 → 0 |
| Partage | [Avant](partage-avant.png) · [Après](partage.png) | 19 → 19 | 5 → 0 | 0 → 0 | 0 → 0 |
| Outils | [Avant](outils-avant.png) · [Après](outils.png) | 14 → 14 | 7 → 0 | 0 → 0 | 0 → 0 |
| Réglages | [Avant](reglages-avant.png) · [Après](reglages.png) | 15 → 16 | 10 → 0 | 0 → 0 | 0 → 0 |
| Arcade | [Avant](arcade-avant.png) · [Après](arcade.png) | 13 → 13 | 11 → 0 | 0 → 0 | 0 → 0 |
| Studio photo | [Avant](studio-avant.png) · [Après](studio.png) | 16 → 16 | 7 → 1 | 1 → 0 | 0 → 0 |
| Place à cinq | [Avant](place-avant.png) · [Après](place.png) | 20 → 20 | 4 → 0 | 0 → 0 | 0 → 0 |
| Gros plan | [Avant](zoom-avant.png) · [Après](zoom.png) | 15 → 15 | 4 → 0 | 1 → 0 | 0 → 0 |
| Atelier | [Avant](atelier-avant.png) · [Après](atelier.png) | 38 → 38 | 1 → 0 | 0 → 0 | 0 → 0 |
| Dressing | [Avant](dressing-avant.png) · [Après](dressing.png) | 24 → 24 | 7 → 0 | 0 → 0 | 0 → 0 |
| Place à 500 | [Avant](foule-avant.png) · [Après](foule.png) | 20 → 16 | 4 → 0 | 0 → 0 | 5 → 0 |
| **Total** | 16 vues | 290 → 287 | 89 → 1 | 4 → 0 | 5 → 0 |

Le dernier libellé sous 15 unités est la coche de sélection du décor dans le Studio photo. Le nom du décor est affiché séparément. Sur la vue à 500, la différence de nombre de commandes vient du passage à la sélection spatiale et de l’ajout de la recherche. Les avatars éloignés restent petits. Pour chercher une personne précise, utiliser son nom depuis la vue normale.

## 3. Mii, modèles et matériaux

| Avant | Après |
|---|---|
| ![Trois tenues en 1.3.14](modeles-avant.png) | ![Trois tenues en 1.4.0](modeles.png) |

**Géométrie**. Les profils de l’ourlet, des manches, du col et du bout des chaussures reçoivent des sections supplémentaires. Les petits volumes arrondis utilisent moins de facettes. Les modèles et les textures de visage d’origine restent dans le paquet. Les contrôles de proportions couvrent les combinaisons de tailles et de corpulences, la portée des bras, les mains, les chaussures et la pose de repos après animation.

[Comparer les proportions de face et de trois quarts](proportions.png)

**Cel-shading**. Le shader partagé sépare l’ombre, le ton intermédiaire et la lumière. La largeur des transitions dépend des variations à l’écran pour adoucir les marches sur les contours. La peau reçoit une ombre chaude et une légère lumière réfléchie. Les cheveux ont un reflet directionnel. La maille des vêtements est calculée dans l’espace local, ce qui la maintient sur la manche pendant le mouvement. Son contraste diminue à distance. Le dessus de la chaussure porte un reflet distinct de la semelle.

**Textures et mémoire**. Les masques de visage gardent les coordonnées originales en 512 × 512. La texture produite reste à cette taille pour les portraits principaux. Elle passe à 256 × 256 pour les vignettes et 128 × 128 lors de la préparation des habitants éloignés. Cela représente respectivement 75 % et 93,75 % de pixels de moins par masque temporaire. Ces proportions ne mesurent pas la mémoire totale de l’application. Le gros plan recrée un personnage détaillé. Les matériaux de couleur identiques sont mutualisés dans un cache limité à 256 entrées. Les casquettes texturées restent séparées.

## 4. Décors et Studio photo

<p>
<img src="place-avant.png" width="214" alt="Place en 1.3.14">
<img src="place.png" width="214" alt="Place en 1.4.0">
<img src="zoom.png" width="214" alt="Gros plan du Mii central">
</p>

- Les pavés varient légèrement en teinte. Les joints et le grain s’atténuent avec la distance. La fontaine et les vitrines reçoivent des reflets adaptés à leur matière.
- Les petits volumes répétitifs, les anneaux et les cylindres emploient des géométries allégées. Les petites fleurs projettent moins d’ombres. Des ombres de contact progressives ancrent les pieds des Mii.
- Le studio applique un éclairage en paliers aux accessoires et une texture procédurale aux sols. Les images d’arrière-plan restent celles du projet. Les sujets et les accessoires sont rendus en 3D.

![Exports des cinq scènes et du portrait transparent](exports.png)

Le test relit six PNG. La plage mesure 2 160 × 2 160 pixels. Le parc, la ville, le studio, l’espace et le portrait transparent mesurent 1 080 × 1 080 pixels. La suite vérifie les dimensions et échantillonne l’alpha au centre et dans un coin. La planche montre aussi trois Mii en mouvement dans le parc et huit sur deux rangées. Le fond gris de présentation de la dernière vignette ne fait pas partie du PNG transparent.

## 5. Coût du rendu

| Indicateur | 1.3.14 | 1.4.0 | Évolution |
|---|---:|---:|---:|
| Triangles des instances, place à cinq | 388 632 | 193 356 | −50,2 % |
| Triangles des instances, place à 500 | 1 713 492 | 897 024 | −47,6 % |
| Triangles des maillages individuels de la place à cinq | 43 149 | 34 879 | −19,2 % |
| Triangles de la planche de trois Mii | 45 792 | 28 272 | −38,3 % |
| Références de matériaux de la planche | 69 | 29 | −58,0 % |
| Références de matériaux de la place à cinq, hors instances | 114 | 54 | −52,6 % |

Le nombre d’emplacements d’instances reste à 4 082 et 13 305 pour les deux places. Le script multiplie les triangles de la première surface de chaque MultiMesh par sa capacité allouée, y compris les emplacements inoccupés. Les autres maillages sont comptés surface par surface. Ces nombres décrivent le budget géométrique théorique. Le cadrage, les objets masqués et les passes d’ombres modifient le travail réel du GPU. Les références de matériaux sont les valeurs distinctes de material_override sur les maillages individuels. Elles ne donnent pas le nombre d’appels de dessin. Les compteurs de dessin du JSON peuvent conserver la valeur de la dernière image calculée lorsque la vue est figée.

### Durée entre deux fins de rendu, en millisecondes

| Scène | Médiane 1.3.14 | P95 1.3.14 | Médiane 1.4.0 | P95 1.4.0 |
|---|---:|---:|---:|---:|
| Accueil au repos | 27,3 | 36,0 | 19,3 | 24,9 |
| Accueil animé | 41,1 | 50,2 | 36,9 | 52,9 |
| Place fixe à 5 | 652,1 | 723,3 | 14,0 | 20,3 |
| Place fixe à 500 | 365,9 | 535,1 | 15,1 | 21,6 |
| Place animée à 500 | 338,8 | 420,3 | 231,9 | 325,3 |
| Planche de trois Mii | 114,4 | 137,7 | 112,3 | 161,2 |

Les durées les plus faibles correspondent à des images plus rapprochées. Le P95 indique une durée rarement dépassée sur cet échantillon court. Sur la place animée à 500, la variation de la médiane est de **−31,6 %**. La mesure combine la géométrie, le coût des shaders et le changement de définition. Les coûts individuels ne sont pas isolés.

Sur l’accueil animé, la médiane diminue de 41,1 à 36,9 ms tandis que le P95 passe de 50,2 à 52,9 ms. Sur la planche fixe de trois Mii rendue en continu, la médiane varie peu et le P95 passe de 137,7 à 161,2 ms. Ces mesures courtes ne permettent donc pas de conclure à une réduction des saccades dans ces deux cas.

- En mode Normal, au-delà de 45 habitants, la résolution interne de la place passe de 1,65 à 1,35 fois la taille de l’écran logique de la scène, soit 712 × 630 puis 583 × 515 pour ce test. Les modes Éco et Élevé conservent leurs facteurs de 1 et 2,2. Pour privilégier la netteté de la foule, choisir **Réglages → Affichage → Élevé**.
- Sans animations automatiques, les aperçus de l’accueil, de la fiche, du partage et des réglages suspendent le rendu 3D après deux images. La place se réveille lors du chargement d’habitants, du zoom et des mouvements de la loupe. Les durées au repos incluent ce mécanisme. Elles ne mesurent pas le rendu continu de la scène.
- Les mesures sont indicatives sur cette machine. Le moteur utilise le rendu logiciel Mesa llvmpipe 25.0.7, OpenGL 4.5 en mode compatibilité, avec Godot 4.7.2 sous Linux. Il n’y a pas de mesure de la consommation, de la chauffe ou du nombre d’images par seconde sur téléphone.

## 6. Méthode et contrôles de publication

Le [scénario de comparaison](../../mobile/tests/visual_audit.gd) fixe la graine à 101, coupe la musique et commence sans mouvement. La scène à cinq utilise les profils de démonstration. La grande place répète huit apparences sur 500 entrées et attend leur apparition avant le chronométrage. La scène animée est reconstruite séparément. La planche compare les mêmes trois modèles dans les mêmes poses. La lumière horaire et la saison peuvent faire varier le décor. Les essais ont été réalisés de jour dans le même environnement.

Après stabilisation, le script ignore quatre images de chauffe et relève 24 durées. Il trie les valeurs et retient les 13ᵉ et 23ᵉ pour la médiane haute et le P95. Les mesures n’incluent ni un lancement à froid ni 500 portraits uniques. Pour reproduire la comparaison depuis la racine du dépôt, garder le script 1.4.0 et exécuter cette commande pour chaque APK public, avec Godot 4.7.2 et un affichage OpenGL.

```bash
mesurer_version() {
    local dossier
    dossier="$(mktemp -d)"
    mkdir -p "$dossier/captures"
    unzip -qo "$1" 'assets/*' -d "$dossier"
    (cd "$dossier/assets" && zip -qr ../projet.zip .)
    PLAZA_TEST=1 PLAZA_CAPTURES="$dossier/captures" XDG_DATA_HOME="$dossier/donnees" \
        godot --audio-driver Dummy --resolution 432x900 \
        --main-pack "$dossier/projet.zip" --script "$PWD/mobile/tests/visual_audit.gd"
    printf '%s\n' "$dossier/captures"
}
mesurer_version MiiPlaza-1.3.14.apk
mesurer_version MiiPlaza-1.4.0.apk
```

**Validation automatisée**. Les 16 suites de [test de l’APK](../../android/test-apk.sh) passent en 432 × 768 avec les données exportées. La [suite de lecture](../../mobile/tests/vision.gd) passe aussi en 432 × 936. Elle vérifie les anciennes préférences, la persistance, le contraste, le clavier, les libellés, les commandes de la place au repos et la reprise des animations. Les autres suites couvrent notamment les six exports, les proportions sur 24 animations, les raccords de barbe et sourcils clairs, les collections, les tenues, l’édition de poses et la navigation. Les 25 tests Android sur JVM passent. La compilation contrôle 39 exemples CharInfo, 589 modèles et 248 textures de portrait. Le paquet contient les 837 fichiers attendus.

**APK public**. MiiPlaza-1.4.0.apk, identifiant fr.corbetq.plaza, code de version 24, signatures v2 et v3. Empreinte SHA-256 du fichier signé `ff9deaf90dd864d1e2cfa43e11e83d1151df63660ab25eb424d1dea5d2af2f41`.

### Vérifications prioritaires sur appareil physique

| Priorité | Essai sur Galaxy S25 FE | Résultat à rechercher |
|---|---|---|
| Haute | Accueil, bibliothèque, Atelier et sélection avec TalkBack | Ordre de lecture cohérent, action annoncée une seule fois, retour au bon contrôle |
| Haute | Clavier Samsung, perforation caméra, navigation par gestes et trois boutons | Champs et actions accessibles dans les deux orientations, aucune commande recouverte |
| Haute | 500 profils différents, loupe et allers-retours en gros plan | Mesurer temps de chargement, mémoire maximale, médiane et P95 sur plusieurs minutes |
| Moyenne | Texte agrandi, reflets en plein soleil et faible luminosité | Contrôler les caractères accentués, les noms longs, les symboles et les états désactivés |
| Moyenne | Comparer les trois niveaux de qualité sur une session longue | Surveiller la chauffe, l’autonomie et le scintillement des textures avec le pilote du téléphone |

Ces essais restent ouverts. Le relevé du moteur permet de vérifier les régressions dans les vues étudiées. Il ne vaut pas certification d’accessibilité ni test matériel.
