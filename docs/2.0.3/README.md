# Recréer un Mii sur sa console

Dans **Partage → Consoles**, choisis la console, le Mii avec les flèches et le modèle de départ masculin ou féminin. Compare l’original à la version adaptée. Tu peux ensuite enregistrer le PDF, ouvrir le guide pas à pas ou envoyer les six pages avec l’avion en papier. L’export se fait hors ligne et laisse la bibliothèque intacte.

<p>
  <img src="export-Wii-U.png" width="216" alt="Wii U avec les boutons de fiche et de QR">
  <img src="export-3DS.png" width="216" alt="Aperçu de la conversion pour Nintendo 3DS">
  <img src="export-Switch-2.png" width="216" alt="Monture et couleur des lèvres conservées sur Switch 2">
</p>

## Cinq exemples à télécharger

| Console | Fiche | Comment retrouver la coiffure et sa couleur |
| --- | --- | --- |
| Wii | [Yanis](Fiche-Mii-Wii-M.pdf) | 6 pages de 3 colonnes, teintes sur 4 colonnes |
| Wii U | [Éloïse](Fiche-Mii-Wii-U-F.pdf) | 11 pages de 3 colonnes, teintes sur 2 colonnes |
| Nintendo 3DS | [Éloïse](Fiche-Mii-3DS-F.pdf) | 11 pages de 3 colonnes, teintes de haut en bas |
| Nintendo Switch | [Éloïse](Fiche-Mii-Switch-F.pdf) | 5 pages de 6 colonnes, palette de 100 couleurs |
| Nintendo Switch 2 | [Éloïse](Fiche-Mii-Switch-2-F.pdf) | Même grille que sur Switch, bouton Y pour inverser une coupe compatible |

1. Crée un Mii à partir de zéro sur la console. Choisis le modèle de départ de la première page et règle les deux curseurs du corps.
2. À chaque étape, cherche la page du modèle et la case au point blanc. Compte depuis le haut à gauche, en commençant par 1. Le cadre foncé indique la teinte.
3. Choisis la forme avant de modifier sa position ou son angle. « Monter × 2 » signifie deux appuis depuis la position initiale de cette forme. Pour un élément marqué **À conserver**, passe à la suite.
4. Compare les portraits de la dernière page, puis vérifie la couleur favorite et le nom avant d’enregistrer le Mii sur la console.

Sur Wii U et 3DS, la coupe d’Éloïse se trouve page 9, ligne 3, colonne 2. Sa teinte se trouve ligne 2, colonne 2 sur Wii U et en quatrième position sur 3DS. Sur Switch 2, la même coupe se trouve page 4, ligne 3, colonne 2. Sa teinte se trouve ligne 9, colonne 2 de la palette étendue.

La version Wii U ou 3DS adapte les montures et les teintes qui dépassent les possibilités de la console. Les vêtements de Plaza restent sur le téléphone. Les portraits donnent un aperçu du résultat dans le moteur de Plaza. Les boutons QR restent disponibles pour Wii U, 3DS et Switch 2.

## Ma Plaza avant et après

<p>
  <img src="avant.png" width="260" alt="Version 2.0.2, lunettes et cheveux pixellisés au centre">
  <img src="apres.png" width="260" alt="Version 2.0.3, même cadrage avec les Mii proches en 3D">
</p>

La loupe visait ici le sixième habitant. En 2.0.2, seuls les cinq premiers conservaient leur modèle en 3D pendant la promenade. Les autres utilisaient une image de 96 × 96 pixels, même juste devant la caméra.

En 2.0.3, la caméra estime la hauteur de chaque habitant en pixels logiques. À partir de 72 pixels, les Mii proches deviennent prioritaires pour le rendu en 3D. Une fois chargés, ils le restent jusqu’à 56 pixels si le cadrage et la place disponible le permettent. Cet écart évite les changements répétés près du seuil. Le suivi réserve la priorité au Mii choisi.

Le réglage de qualité autorise 6, 9 ou 12 modèles supplémentaires, chargés par deux au maximum par image. Au loin, les portraits légers restent groupés par 32. Seul le portrait remplacé est masqué, ce qui conserve son ombre, sa position et sa zone de sélection. Le mode sans animations peut se remettre en veille après le chargement des visages.

### Essai avec 500 habitants

<p>
  <img src="grand500.png" width="216" alt="Cadre automatique à 500 Mii">
  <img src="follow500.png" width="216" alt="Suivi du dernier habitant avec la loupe">
</p>

Pendant cet essai, la caméra a cadré les 500 habitants, puis a suivi le dernier arrivé. Au moment de la seconde capture, cinq modèles supplémentaires étaient actifs. Ce nombre varie avec le cadrage, la qualité et les déplacements.

## Vérifications et références

- Les [tests de conversion](../../mobile/tests/check.gd) couvrent les deux profils de départ, les 132 coiffures, la page incomplète des nez, les couleurs et les montures. Les [tests d’export](../../mobile/tests/guide.gd) contrôlent les cinq PDF et l’annulation pendant le rendu.
- Les scénarios de [loupe et de suivi](../../mobile/tests/plaza_lod.gd) et de [foule de 500 Mii](../../mobile/tests/crowd.gd) vérifient le rendu de près, la sélection et le retour à la vue d’ensemble.
- Les positions sont établies à partir des [tables de MiiJS](https://github.com/Stewared/MiiJS/blob/de10c3c5237fbf18da88ac860f5c0ac7ad1a3b4b/data.js), des [instructions par console](https://github.com/Stewared/MiiJS/blob/main/miiInstructions.js) et de [Mii to Instructions](https://github.com/sticks-stuff/mii-to-instructions/blob/18957d0bbb3c4d798a12413de6b97aa5336068ec/maps_Switch.json). La grille Switch 2 reprend les emplacements communs aux deux générations de Switch. Les tables Switch servent notamment à distinguer les bouches 18 et 19, dont la position diffère de celle des éditeurs Wii U et 3DS.
- Les essais utilisent Godot et les ressources des APK. Les parcours restent à confirmer sur les consoles physiques et sur un téléphone Android.
