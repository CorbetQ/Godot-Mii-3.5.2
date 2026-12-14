# Audit ergonomique de Mii Plaza

Le parcours qui demandait le plus de tâtonnements était la composition d’une photo. La version 1.0.1 présentait quinze commandes ensemble. Il fallait faire défiler les fonds pour les découvrir. Le nouveau studio les montre en une fois, sépare les gestes sur le personnage des effets photographiques et laisse l’export au même endroit.

<p>
<img src="avant.png" width="31%" alt="Avant, commandes sur cinq rangées et plage dessinée">
<img src="studio1.png" width="31%" alt="Après, choix du décor parmi six vignettes et plage 3D">
<img src="decors.png" width="25.4%" alt="Une tenue personnalisée sur les toits">
</p>

## Ce qui a changé

| Parcours | Friction observée en 1.0.1 | Modification et moyen de la vérifier |
|---|---|---|
| Accueil | Pour habiller un Mii il fallait entrer dans l’atelier. | Le bouton Dressing est accessible depuis la place. Vérifier également l’accès par le corps dans l’atelier. |
| Atelier | Les dix boutons de réglage fin étaient petits. En paysage, les catégories étaient serrées. | Augmenter et diminuer chaque réglage, puis pivoter. Les catégories se répartissent sur deux colonnes en paysage. |
| Dressing | Six ensembles, aucune collection de tenues personnelles. Le bouton de retour pouvait faire perdre le travail. | Feuilleter 18 ensembles, composer une tenue, la mémoriser puis l’appliquer à un autre Mii. Une confirmation protège les changements non appliqués. |
| Motifs | Un aplat ou un dessin symétrique demandait de nombreux gestes. | Essayer le remplissage de zone, le miroir et six modèles. Annuler puis rétablir un dessin. |
| Bibliothèque et partage | L’état vide guidait peu le premier usage. Changer de sujet à partager imposait de revenir à sa fiche. | Essayer un modèle de départ, enregistrer deux Mii et passer de l’un à l’autre dans Partage. |
| Photo | Fonds plats, réglages numérotés et découverte des scènes par essais. | Choisir le décor par sa vignette, déplacer un sujet, essayer les lumières puis exporter. Les flèches et les boutons restent hors de l’image. |
| Réglages | L’état de certaines commandes reposait sur leur couleur. Le morceau était imposé. | Les états sont nommés. Le sélecteur importe un morceau local. Le raccourci de la place coupe ou reprend la musique indépendamment des effets. |
| Arcade | Les trois jeux utilisent les mêmes visages que l’éditeur. Une modification du rendu peut toucher les jeux. | Les tests ouvrent et terminent chaque jeu et contrôlent les étoiles. La difficulté et la compréhension des règles restent à évaluer avec des joueurs. |

<p>
<img src="accueil.png" width="30%" alt="Raccourci Dressing sur la place">
<img src="ajustements.png" width="30%" alt="Réglage des yeux">
<img src="nouveautes.png" width="25%" alt="Catalogue de vêtements">
</p>

## Comparaison des éditeurs

Il s’agit d’une analyse de captures, d’un manuel et de guides publiés. Ces observations portent sur les parcours visibles dans ces sources. Aucun temps de tâche comparatif n’a été mesuré.

| Référence consultée | Observation | Décision pour Plaza |
|---|---|---|
| [Studio Mii Wii U, manuel Nintendo](https://support.nintendo.com/jp/manual/wiiu/hardware/miistudio/pdf/manual_haaj.pdf) | La création distingue les traits et le corps des informations personnelles. Les réglages se manipulent au toucher. | Garder l’aperçu en place pendant la modification, isoler le profil et laisser les réglages fins à portée de doigt. |
| [PocketPass, captures Piip Creator](https://pocketpass.xyz/) et [dépôt de distribution](https://github.com/Hinoaaaaaf212/pocketpass-release) | Sur les captures à deux écrans, l’aperçu est séparé des catégories, de la grille de choix et des contrôles de position. | Sur téléphone, garder le personnage au-dessus de la grille en portrait. Réserver la colonne latérale au paysage. |
| [Bitmoji, vêtements et garde-robe](https://support.bitmoji.com/hc/en-us/articles/20278438888084-Exclusive-Snapchat-Bitmoji-Fashion) | Le cintre donne accès au changement de tenue. Le placard permet de retrouver des pièces acquises. | Donner un accès direct par le cintre et mémoriser jusqu’à 12 ensembles complets, réutilisables entre Mii. |
| [Roblox, personnalisation de l’avatar](https://en.help.roblox.com/hc/en-us/articles/203313600-Browser-Customizing-Your-Avatar) | Les catégories, les éléments récents et le marquage de l’objet porté rendent l’état de l’avatar visible. | Afficher la sélection par une coche et placer la dernière tenue mémorisée en tête de liste. |

## Corps, vêtements et prise de vue

Le nouveau corps donne du volume aux épaules, aux avant-bras, aux poignets, aux mains et aux chaussures. Les vêtements utilisent des coupes et des détails en relief. Le catalogue passe de six à douze pièces par famille, soit 1 728 associations de base avant les teintures et les motifs. Ce chiffre compte les combinaisons possibles. Les 18 looks du catalogue sont des ensembles déjà coordonnés.

Le studio réunit sujets et objets dans le même espace 3D. La caméra orthographique légèrement inclinée, les ombres au sol et les différents plans donnent des repères de profondeur sans déformer les visages. Le gradin surélève le rang arrière à partir de cinq sujets. Le rendu 3D se suspend quand la composition reste immobile. Le damier du sixième choix signale la transparence et disparaît à l’export.

<p>
<img src="modeles.png" width="30%" alt="Motifs prêts à poser">
<img src="mes-tenues.png" width="30%" alt="Tenue personnelle">
<img src="musique.png" width="34%" alt="Import d’une musique dans les réglages">
</p>

<p>
<img src="ville.png" width="46%" alt="Export avec le blazer en ville">
<img src="groupe.png" width="46%" alt="Photo de huit Mii au studio">
</p>

## Mesures et limites

Comparaison du tag [v1.0.1](https://github.com/CorbetQ/Godot-Mii-3.5.2/tree/v1.0.1) et de la branche 1.1.0 sur Godot 4.7.2, en fenêtre de 360 × 640 pixels puis 640 × 360 pour les vues en paysage. Le relevé compte chaque bouton visible dont le plus petit côté est inférieur à 40 unités logiques du projet. Les occurrences d’un même bouton dans deux écrans sont comptées deux fois.

| État | 1.0.1 | 1.1.0 |
|---|---:|---:|
| Accueil de jour et de nuit | 2 | 0 |
| Ajustements | 10 | 0 |
| Atelier en paysage | 8 | 0 |
| Motif en paysage | 8 | 0 |
| Douze autres états communs | 0 | 0 |
| **Total sur 17 états communs** | **28** | **0** |

Le contrôle actuel couvre aussi les deux nouveaux onglets du studio. Il relève les boutons hors écran et compare la largeur des textes sur une ligne à l’espace alloué. Il exclut les éléments hors de la fenêtre principale et les contenus invisibles. Le test tactile simule les pressions sur les contrôles avec le chemin d’entrée souris de Godot. Les essais utilisent des données temporaires.

Pour reproduire le contrôle depuis la racine du dépôt avec un affichage OpenGL disponible, utiliser les commandes suivantes.

```bash
cd mobile
godot --headless --import
PLAZA_TEST=1 XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --resolution 360x640 --script tests/layout.gd
```

Après compilation, `android/test-apk.sh` exécute les scénarios sur les ressources extraites de l’APK avec Godot sur ordinateur. Les tests de photo vérifient les dimensions, l’opacité du centre et la transparence du coin. Les captures montrent des rendus de l’application. Les images des applications de référence ne sont pas redistribuées.

**À vérifier sur téléphone physique** — Les 40 unités logiques ne garantissent pas 48 dp Android. Tester le confort à une main, les grandes polices, TalkBack, le sélecteur audio de plusieurs fabricants et le coût mémoire d’une photo de groupe à 2160 pixels. Les tests ne couvrent pas visuellement toutes les tenues avec chaque morphologie et chaque pose.
