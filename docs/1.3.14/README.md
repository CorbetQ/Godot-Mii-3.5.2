# Audit ergonomique de Mii Plaza 1.3.14

[Télécharger la synthèse illustrée de quatre pages](Audit-Mii-Plaza-1.3.14.pdf)

Au premier lancement de la 1.3.13, Léo apparaissait sous **MON MII** alors que la bibliothèque était vide. **Créer** ouvrait la photo sur l’accueil et un éditeur dans la bibliothèque. Trois boutons sur cinq changeaient de fonction dans la barre du bas au premier changement de page. Ces incohérences rendaient le premier parcours difficile à deviner.

Dans la 1.3.14, Léo est identifié comme **MODÈLE**. **Créer mon Mii** mène au même écran que le bouton central de la barre. Le prénom devient un raccourci vers le profil dans l’Atelier. **Enregistrer** place le Mii en tête de la bibliothèque.

<p>
  <img src="accueil-avant.png" width="216" alt="Accueil de la 1.3.13, Léo est présenté comme mon Mii">
  <img src="bienvenue.png" width="216" alt="Accueil de la 1.3.14, Léo est identifié comme modèle">
  <img src="creer.png" width="216" alt="Choix entre modèle, photo, import et fusion">
</p>

## Ce qui risquait de faire perdre un travail

| Parcours | Problème observé en 1.3.13 | Changement et vérification |
| --- | --- | --- |
| Commencer un autre Mii | La prochaine modification pouvait remplacer le brouillon précédent sans avertissement. | La boîte de confirmation nomme le brouillon. Retour annule. Le test rouvre le brouillon, accepte ensuite un remplacement et vérifie le nouveau prénom sur disque. |
| Recevoir un Mii pendant une retouche | L’enregistrement d’un import pouvait vider le brouillon de l’Atelier. | Les imports de Mii et PlazaPass conservent le brouillon. Après import, le test reprend la modification sur le bon profil. |
| Retirer un personnage | Un seul appui sur la fiche envoyait le Mii à la corbeille. | Confirmation, annulation et restauration testées. Un brouillon lié au Mii retiré devient une création indépendante. |
| Quitter une partie | Retour quittait la manche en cours. | Pause avec score et temps restant quand le jeu est chronométré. Vérification des six jeux, dont les cartes en attente et les notes d’Écho musical. |
| Retoucher une tenue | Couture pouvait actualiser les boutons d’annulation d’un écran déjà fermé. | Au retour, le Dressing garde les retouches et permet de les annuler, de les rétablir ou de les appliquer. Le test modifie les manches et vérifie ces deux sens de l’historique. |

<p>
  <img src="protection.png" width="216" alt="Confirmation avant de remplacer le brouillon de Zora">
  <img src="ma-fiche.png" width="216" alt="Fiche, actions regroupées et accès à la corbeille">
  <img src="pause.png" width="216" alt="Choix entre reprendre et quitter la partie">
</p>

**Limites à connaître.** L’Atelier garde un seul brouillon. Pour conserver deux versions, enregistre la première et utilise **Dupliquer**. La pause garde la partie en mémoire tant que le processus reste ouvert. Elle concerne les six jeux de l’Arcade. Les duels de Mii Party ont leurs propres règles. La restauration d’une bibliothèque entière demeure une opération distincte, avec comparaison et copie locale.

## Ce qui ralentissait les tâches courantes

| Objectif | Difficulté | Accès actuel |
| --- | --- | --- |
| Retrouver un outil | Le guide était enfoui dans **Réglages → Aide et infos**. | Depuis l’accueil, **Tous les outils** ouvre le guide en un geste au lieu de trois par ce chemin. Quatre onglets et 34 destinations dans la recherche. |
| Revenir à sa liste | Plusieurs outils renvoyaient à Ma Plaza ou aux réglages. | Retour retrouve la recherche, la catégorie ou la fiche d’origine. Si un champ est actif, le premier Retour ferme le clavier. |
| Retrouver un Mii | Le bouton de tri indiquait l’ordre proposé et la recherche exigeait les accents. | Le tri actif et la plage de résultats sont visibles. « amelie » retrouve « Amélie ». En fin de liste, la flèche suivante est désactivée. Si la recherche ne donne rien, un bouton permet de l’effacer. |
| Partager le bon personnage | L’envoi proposait surtout de parcourir les profils un par un. | **Changer de Mii** ouvre la recherche, les favoris et les groupes. La sélection est indiquée. Choisir ou annuler ramène à l’envoi et préserve les filtres de la bibliothèque. |
| Changer le Mii d’accueil | Il fallait passer par une fiche et le choix pouvait se perdre au redémarrage. | Dès deux Mii enregistrés, **Changer de Mii** permet un choix direct. Un brouillon en cours garde la priorité à l’accueil. |
| Identifier une catégorie de l’Atelier | Les icônes de traits et le mot « Fixer » étaient peu explicites. | Le titre nomme la catégorie. **Verrouiller** conserve le trait lors d’un tirage aléatoire. Le crayon ouvre le profil. |
| Reconnaître la silhouette | Les cheveux volumineux pouvaient toucher ou dépasser le bord. | Le cadrage tient compte des dimensions du Mii sur l’accueil, la fiche et l’aperçu d’envoi. |

<p>
  <img src="partage-avant.png" width="216" alt="Envoi dans la version 1.3.13">
  <img src="envoyer.png" width="216" alt="Envoi dans la version 1.3.14 avec Changer de Mii">
  <img src="choisir-mii.png" width="216" alt="Sélecteur de Mii avec favoris, groupes, recherche et annulation">
</p>

## Trouver une fonction

**Tous les outils** regroupe les 27 raccourcis du guide en quatre rubriques. La place et les écrans spécialisés conservent leurs propres raccourcis. La recherche ajoute sept accès directs pour la création, les favoris et les réglages.

| Recherche à essayer | Destination utile |
| --- | --- |
| vidéo | Cinéma |
| vêtement | Dressing |
| expression | Poses |
| QR | Recevoir, QR d’animation et Partage |
| selfie | Face2Mii |
| WiFi | PlazaPass |
| Wii U | Partage |
| sauvegardes | Sauvegardes |

<p>
  <img src="outils.png" width="216" alt="Liste des outils de création">
  <img src="recherche-qr.png" width="216" alt="Résultats de la recherche QR">
  <img src="accueil-nuit.png" width="216" alt="Accueil en mode nocturne">
</p>

[Voir l’Atelier et le raccourci de profil](edition.png) · [Voir l’accueil avec plusieurs Mii](mes-mii.png)

## Méthode et portée

L’audit combine la lecture des chemins de navigation, la comparaison des captures de la [1.3.13](https://github.com/CorbetQ/Godot-Mii-3.5.2/tree/v1.3.13) et de la 1.3.14, et des scénarios exécutés dans Godot. Les priorités retenues sont la protection du travail, la prévisibilité du bouton Retour et la découverte des fonctions. Les nombres de gestes décrivent des chemins dans l’interface. Aucun temps d’utilisation ni taux de satisfaction n’a été mesuré auprès d’un panel.

- [Parcours automatisés](../../mobile/tests/journeys.gd) avec pressions simulées, vérification des données relues et des actions de la recherche. Les 34 destinations sont ouvertes à partir de leur action de menu. Des pressions simulées couvrent aussi des parcours complets comme la création et la restauration.
- Rendu vérifié en 432 × 768 et 432 × 936. Sur les nouveaux écrans capturés, les contrôles vérifiés doivent rester dans la fenêtre, les boutons mesurer au moins 40 unités Godot sur chaque axe et les libellés de test tenir dans leur cadre. Les unités Godot ne mesurent pas la taille physique sur un téléphone.
- [Tests du projet exporté](../../android/test-apk.sh) avec données isolées. Les autres suites couvrent notamment les portraits, le dressing, les poses, les exports photo, les échanges, la place, les relations, les mises à jour et les sauvegardes. Les tests Android sur JVM complètent les simulations du moteur.

### Vérifications qui restent à faire sur téléphone

Aucun Galaxy S25 FE physique ni panel d’utilisateurs n’a été utilisé pour cet audit. Les captures proviennent du moteur. Sur un téléphone, les essais les plus utiles seront les suivants.

1. Essayer de créer un premier Mii sans consigne, puis retrouver Favoris et le QR d’animation. Relever les libellés qui nécessitent une explication.
2. Saisir un nom long avec le clavier Samsung, le fermer par un geste Retour, puis vérifier l’espace disponible près du poinçon et de la barre système. Vérifier également l’ordre de lecture avec TalkBack.
3. Interrompre une manche par un changement d’application. Vérifier la reprise audio et le compteur après déverrouillage.
4. Essayer la caméra, le sélecteur de photos, le partage Android et un échange PlazaPass sur deux appareils. Les essais logiciels ne reproduisent pas les autorisations et les comportements des applications destinataires.

[Notes de version](../releases/1.3.14.md) · [Mode d’emploi](../../README.md#mode-demploi)
