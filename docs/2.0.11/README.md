# Les accessoires de tête

Le bouton **Tête** se trouve dans le Dressing, que tu viennes de l’accueil ou de l’Atelier. Il ouvre la page de l’accessoire que porte ton Mii. Touche les flèches pour parcourir les quatre pages.

<p>
  <img src="head-entry.png" width="216" alt="Bouton Tête dans le dressing Île">
  <img src="head-beret.png" width="216" alt="Le béret sélectionné avec aperçu rapproché">
  <img src="head-legacy.png" width="216" alt="Sélection du casque en mode nuit">
</p>

| Page | Modèles disponibles |
|---|---|
| 1 | Canotier, béret, ourson, casquette |
| 2 | Félin, aviateur, bob, ruban |
| 3 | Couronne, fleurs, lapin, magicien |
| 4 | Boucles d’oreilles, casque, barrette, bonnet |

## Ajuster la coiffe à une coupe

Le Dressing tient compte de la largeur aux tempes, du volume des cheveux et de la distance entre le front et la nuque. Chaque coiffe a sa propre forme. Quand tu changes de coupe, le Dressing recalcule la position et conserve tes ajustements.

1. Touche une miniature, puis fais glisser le doigt sur le portrait pour voir le profil. Le bouton **Dos** montre la nuque.
2. Ouvre **Ajuster**. Si les cheveux traversent le bord, augmente légèrement la **Taille**. Si la visière cache les sourcils, augmente la **Hauteur**. La **Profondeur** rapproche la coiffe du front ou la décale vers l’arrière.
3. **Réinitialiser** rétablit les dimensions et la position calculées pour cette coupe. Avec **Terminé**, tu reviens aux modèles. Choisir un autre modèle remet ses trois réglages de position et de taille à zéro ou à 100 %.
4. Sélectionne **Couleur** ou **Détails**, puis une pastille. **Auto** rend au canal choisi sa couleur automatique.
5. Pour garder le résultat, touche **Dressing → Appliquer la tenue → Enregistrer**. Si tu as seulement besoin de retirer la coiffe, utilise **Retirer**, puis valide de la même façon.

<p>
  <img src="head-fit.png" width="216" alt="Réglages de taille, hauteur et profondeur d’une casquette">
  <img src="coiffes.png" width="216" alt="Bonnet félin avec vue rapprochée">
  <img src="couronne.png" width="216" alt="Choix de la couleur des pierres de la couronne">
</p>

Les chapeaux couvrants peuvent cacher une attache haute. Le choix de la frange, de la nuque et de l’attache reste mémorisé. **Retirer** permet de retrouver la coiffure. Pour un fichier 3D personnel, ouvre **Perso** et utilise les réglages de cet objet.

## Comparer les modèles

Les deux vues utilisent la même coupe et la même caméra. Les cinq dernières pièces utilisaient auparavant la couleur du haut. Elles peuvent désormais recevoir leurs propres teintes.

| Avant | Version 2.0.11 |
|---|---|
| ![Les anciens accessoires de face](avant.png) | ![Les seize modèles remodelés](coiffes-3d.png) |

[Vue de profil](profile.png) · [Vue de dos](rear.png) · [Autres coiffures de trois quarts](profils.png)

### Casque audio

Les coussinets ont perdu environ un tiers de leur hauteur et de leur profondeur par rapport au premier essai de cette version. L’arceau est plus fin et suit la courbe des tempes. Les deux rangées ci-dessous utilisent la même caméra. Le premier essai est en haut et le casque retenu en bas.

<img src="casque.png" width="720" alt="Comparaison du casque de face, de trois quarts et de profil">

## Compatibilité

Le sélecteur réunit les 11 coiffes de tenue et les cinq accessoires historiques. Il conserve les identifiants d’origine pour relire les anciens Mii. Si les deux champs sont remplis, le chapeau de la tenue reste prioritaire. Choisir une pièce ou la retirer met à jour les deux champs ensemble. **Annuler** revient à l’état précédent.

Les paramètres d’ajustement voyagent dans les fichiers et les QR Mii Plaza. Utilise la 2.0.11 ou une version plus récente pour les ouvrir. Les formats de console gardent leurs propres limites. Dans un GLB, la pièce fait partie du modèle exporté et sa pose est fixe.

Les seize modèles sont construits dans Godot par le [générateur de coiffes](../../mobile/scripts/headwear.gd). Les surfaces courbes, les coutures et les petites pièces de même matière et de même teinte partagent un maillage. Le portrait, les miniatures et la scène utilisent la même géométrie.

Pour les chapeaux couvrants, le [calcul de la pose](../../mobile/scripts/head_fit.gd) place le bord plus bas vers la nuque. La [doublure](../../mobile/scripts/hat_lining.gdshaderinc) rabat le haut des mèches sous le tissu et assombrit la zone de contact. L’[export GLB](../../mobile/scripts/model_glb.gd) reproduit cette déformation des sommets. Une longue mèche peut masquer une boucle d’oreille. Sur une coiffure très asymétrique, vérifie aussi le profil et le dos.

[Sélecteur](../../mobile/scripts/style_room.gd) · [Données de tenue](../../mobile/scripts/outfit.gd) · [Tests](../../mobile/tests/accessories.gd)
