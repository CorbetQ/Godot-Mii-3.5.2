# Audit de l’Atelier Mii · 2.0.6

La version 2.0.6 répond à trois difficultés sur téléphone. Il fallait retrouver le bon catalogue à chaque changement de trait, plusieurs choix de coiffure s’effaçaient mutuellement et les détails étaient trop petits dans les cases.

## Comparer les modèles sur téléphone

À gauche, le cadrage initial de la grille. À droite, la même page avec les gros plans. Le grand aperçu conserve le contexte et permet de vérifier que la coupe, les deux yeux et les autres éléments vont ensemble.

<p>
  <img src="before_focus.png" width="270" alt="Avant, six petits portraits pour comparer les yeux">
  <img src="edition.png" width="270" alt="Après, un œil agrandi dans chaque case">
</p>

Les vignettes sont rendues avec le moteur 3D de l’application. La caméra suit le centre du trait en tenant compte des réglages de taille, de position et de rotation. Pour les attaches, le cadrage suit le volume du modèle. La grille de position conserve une vue de la tête entière pour distinguer une attache haute, médiane ou basse. Les poses restent en pied.

Les lunettes, la frange, le chapeau ou la moustache peuvent cacher le détail à comparer. Le rendu des cases écarte les éléments gênants sur une copie de travail. Le Mii reste intact. Le cache sépare les catégories et les proportions de case pour éviter de réutiliser le gros plan d’une autre zone.

<p>
  <img src="detail_island_eye.png" width="214" alt="Gros plan sur l’œil malgré des lunettes opaques">
  <img src="detail_island_front.png" width="214" alt="Franges visibles même avec un chapeau">
  <img src="detail_island_mouth.png" width="214" alt="Bouches visibles malgré la moustache">
</p>

## Masquer le rouge à lèvres d’un seul Mii

1. Dans **Atelier**, touche l’icône des lèvres puis **Bouche**.
2. Choisis une forme et une teinte. Active **Masquer le rouge à lèvres** sous **Moustache**. Le résultat apparaît sur le Mii et dans chaque case.
3. Touche **Enregistrer** pour conserver ce choix ou **Retrouver ma couleur** pour rétablir la teinte exacte. Les flèches d’annulation et de rétablissement fonctionnent aussi.

<p>
  <img src="zoom_lipstick.png" width="270" alt="Bouche ouverte avec la teinte choisie">
  <img src="zoom_clear.png" width="270" alt="Même bouche avec le rouge transparent et les dents visibles">
</p>

Le masque réduit la couverture des zones de couleur supérieure et inférieure. Le teint du Mii apparaît à travers ces zones, y compris quand il change. Le dessin noir, l’ouverture et les dents restent visibles. Pour huit formes dont la texture colorée ne contient pas de trait séparé, l’application utilise le dessin sans rouge fourni dans la collection. Les 63 textures Île sont donc accessibles avec **55 formes et un interrupteur**. Un ancien Mii portant l’une de ces huit variantes conserve son rendu à l’ouverture.

Le choix suit le Mii dans la bibliothèque, le brouillon, les fichiers et les QR Mii Plaza compatibles. Il n’y a aucun réglage global. Le masque et les compositions de cheveux ne font pas partie des formats natifs des consoles.

## Choisir une coupe sans perdre sa composition

<p>
  <img src="avant.png" width="214" alt="Ancien catalogue de la version 2.0.5">
  <img src="salon.png" width="214" alt="Accès direct aux coupes Île">
  <img src="pages.png" width="214" alt="Accès direct à chaque série de modèles">
</p>

| Étape | Action et résultat |
| --- | --- |
| Coupes | Essaie une des 115 coupes modernes, le crâne rasé ou l’un des 129 modèles rétro de la collection Île. Touche le compteur pour accéder à une série de six. |
| Composer | Choisis une des 83 franges et une des 58 nuques. Ouvrir un onglet ne modifie rien. Le premier choix de pièce garde la coupe complète en mémoire. |
| Attaches | Sélectionne un des 25 modèles. Dans **Position**, choisis une hauteur et un emplacement. Les positions incompatibles sont grisées. Une nouvelle nuque conserve la frange, l’attache et sa position. |
| Finitions | Règle la nuance, la seconde couleur et le miroir indépendamment. **Face** et **Dos** permettent d’inspecter le résultat. |
| Comparaison | Touche **Ma coupe** dans **Coupes** pour revenir au modèle complet, puis **Reprendre** dans **Composer → Franges** pour retrouver la composition, y compris après un enregistrement. |

<p>
  <img src="franges.png" width="214" alt="Franges en gros plan">
  <img src="nuques.png" width="214" alt="Nuques vues de dos">
  <img src="styles_attaches.png" width="214" alt="Attaches agrandies">
</p>
<p>
  <img src="attaches.png" width="214" alt="Douze emplacements possibles">
  <img src="reprendre.png" width="214" alt="Retrouver une composition">
  <img src="nuances.png" width="214" alt="Couleur des cheveux et nuances">
</p>

Une attache peut exiger une autre hauteur. Dans ce cas, l’éditeur conserve le côté ou la paire, cherche la hauteur compatible la plus proche et signale le changement. Quand le chapeau masque l’attache, elle reste mémorisée. Les modèles disposent parfois d’une nuque spécifique pour l’attache. Sans cette variante, la nuque choisie est conservée. Certaines associations de mèches et d’attaches peuvent alors se chevaucher.

## Dressing

Dans **Atelier → Dressing**, les vignettes des pièces Île isolent chaque haut, bas et paire de chaussures. La vue de gauche montre la taille des chaussures avant le recadrage. Au centre, la même paire est agrandie. À droite, les manches se comparent sans pantalon ni tête.

<p>
  <img src="before_shoes.png" width="214" alt="Petites chaussures avant recadrage">
  <img src="essayage.png" width="214" alt="Chaussures agrandies dans chaque case">
  <img src="ile_hauts.png" width="214" alt="Coupes des hauts isolées">
</p>

**Tenues → Reprendre mes pièces** rétablit les pièces séparées après l’essai d’un costume. Les imprimés sont conçus pour la tenue classique et la sélection d’un imprimé réactive cette tenue. Choisir un bas remplace un haut long qui le recouvrirait. **Annuler** quitte l’essayage sans l’appliquer. Les tenues enregistrées, la couture et les accessoires avancés restent accessibles depuis le **Dressing** de l’accueil.

## Résultats de l’audit

| Priorité | Difficulté observée | Correction et contrôle |
| --- | --- | --- |
| Haute | Une modification de frange ou de nuque supprimait des éléments. | Séparation du modèle complet, des pièces et des finitions. Contrôle du retour à la coupe puis à la composition, de l’annulation et de l’échange de fichiers. |
| Haute | Une position incompatible pouvait substituer une autre attache. | Grille de compatibilité et adaptation annoncée de la hauteur. Vérification des 25 styles sur 12 positions et 58 nuques. |
| Haute | Les miniatures montraient tout le buste en changeant un détail. | Cadrage par catégorie et gros plans des vêtements. Vérification du maintien des lunettes et des couleurs en changeant de page. |
| Haute | Les anciens choix et les nouveaux modèles se mélangeaient dans l’éditeur. | Les huit modèles de départ et les sélecteurs de l’Atelier utilisent la collection Île. Les imports et anciens portraits gardent leurs traits jusqu’à une modification explicite. |
| Moyenne | Il fallait faire défiler de nombreuses pages et revenir à la première pour retirer une attache. | Accès direct par série, dernière page mémorisée pendant la session et bouton **Retirer** disponible au-delà de la première page. |
| Moyenne | Une expression enregistrée pouvait masquer le trait que l’on modifiait. | Aperçu neutre temporaire pour les yeux et la bouche. L’humeur reste enregistrée. |
| Moyenne | Changer la teinte des lunettes pouvait changer leur modèle. | Les teintes deviennent disponibles après le choix d’une monture. La barbe et le duvet restent indépendants. |
| Moyenne | Une réinitialisation complète risquait d’effacer le travail pour corriger un seul réglage. | **Ajuster → Par défaut** réinitialise uniquement le groupe de curseurs affiché. Le retour ferme d’abord la palette, le sélecteur de pages ou les réglages. |
| Accessibilité | Le sélecteur de couleur personnalisée ne portait pas de nom accessible. | Ajout du libellé et contrôle des noms, des dimensions et des intersections entre boutons. Le mode contraste et le texte agrandi sont intégrés au parcours de test. |

<p>
  <img src="tall.png" width="210" alt="Portrait, texte agrandi et contraste renforcé">
  <img src="wide.png" width="412" alt="Vue de la coiffure et des positions en paysage">
</p>

## Vérifications et limites

- **Disposition** — 86 états de l’Atelier par format, en 360 × 640, 432 × 924 et 768 × 432. Sur les 258 états, les 9 573 occurrences de boutons contrôlées ont un libellé accessible, au moins 40 unités logiques par côté et aucune collision détectée. Ces unités ne correspondent pas nécessairement aux dp Android.
- **Vignettes** — sur un Mii avec frange, chapeau, verres opaques et moustache, 150 images contrôlées dans 26 groupes. Aucune case vide, aucun doublon à l’intérieur d’une même grille et aucune modification du Mii en parcourant ces groupes.
- **Cheveux** — 3 389 cas de montage et de transfert, 1 185 maillages distincts de la collection et aucun absent. Le contrôle complémentaire de 17 400 transitions vérifie que la nuque ne remplace ni la frange ni l’attache.
- **Bouche** — le test de rendu compare les canaux source aux pixels rendus pour 55 formes Île et 52 bouches classiques. Les échantillons comprennent 64 590 pixels de teinte devenus transparents, 30 744 pixels de dents et 262 626 pixels de trait préservés.
- **Android** — 26 tests unitaires réussis. Les 21 suites sur les ressources de l’APK signé ont réussi sur chacune des deux éditions. La version publique porte le code Android 31.
- **Portée** — tests automatisés avec Godot 4.7.2 et OpenGL sur ordinateur, dont les parcours lancés sur le contenu exporté dans l’APK signé. Il reste à vérifier le confort tactile, la découpe de caméra, TalkBack et la fluidité sur un téléphone physique. L’audit ne comporte aucune mesure de temps auprès d’utilisateurs.

Les captures proviennent du moteur. Les deux témoins avant recadrage proviennent d’une compilation intermédiaire de 2.0.6. La capture de l’ancien catalogue provient de la version 2.0.5.

### Reproduire les contrôles complémentaires

Depuis la racine du dépôt, avec Godot 4.7.2 et un affichage OpenGL disponible pour les trois derniers contrôles.

```bash
export PLAZA_TEST=1
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path mobile --script "$PWD/tools/check_hair.gd"
godot --audio-driver Dummy --path mobile --script "$PWD/tools/check_editor.gd"
godot --audio-driver Dummy --path mobile --script "$PWD/tools/check_lips.gd"
godot --audio-driver Dummy --path mobile --script "$PWD/tools/check_previews.gd"
```
