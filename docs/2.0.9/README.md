# Suivre un octet et mesurer la fluidité de la Plaza

Les deux outils fonctionnent hors ligne. Pour les retrouver rapidement, cherche **Explorateur** ou **Benchmark** dans **Tous les outils**.

## Quel numéro correspond à ma coupe ?

1. Ouvre **Réglages → Aide et infos → Documentation technique → Explorer un Mii**. Touche le portrait pour choisir un personnage de la bibliothèque. Cette sélection reste propre à l’explorateur.
2. Choisis **CharInfo** et saisis **49** dans le champ **N°**, puis touche **Aller**. Le premier octet porte le numéro 0. Le fichier en contient 88.
3. Lis les trois écritures du même nombre. Dans cet exemple, la coupe de Zoé a pour indice **78**, soit **0x4E** en hexadécimal et **01001110** en binaire. L’octet suivant donne sa couleur de cheveux dans la palette CharInfo.
4. Reviens à l’octet 49 et touche **Voir dans JSON**. Dans le QR Plaza, le nombre 78 s’écrit avec les deux caractères « 7 » et « 8 ». Ici, leurs codes UTF-8 sont **0x37** et **0x38**, aux positions 322 et 323. Ces positions changent selon le profil.

<p>
  <img src="lab-charinfo.png" width="216" alt="Indice de la coupe à l’octet 49">
  <img src="palette.png" width="216" alt="Couleur des cheveux à l’octet 50">
  <img src="json-qr.png" width="216" alt="Les deux chiffres de la valeur avatar.hair dans le JSON du QR">
</p>

La case soulignée est l’octet courant. Les cases de même teinte appartiennent au même groupe. Les flèches du haut changent de page de 32 octets. Celles du bas avancent d’un octet. **Exporter** enregistre le CharInfo affiché. Les éléments propres à l’Atelier Île, les vêtements et les couleurs personnalisées peuvent modifier l’apparence du Mii sans changer son modèle CharInfo de base.

## Que contient mon QR ?

La grille décrit les données transportées par le QR. Les pixels du PNG, les motifs de repérage et les blocs de correction d’erreurs du symbole relèvent d’une autre couche. Sur Android, **Voir le QR** ouvre le symbole correspondant aux octets de la session et permet d’enregistrer son image.

| Onglet | Que regarder ? |
| --- | --- |
| **QR Plaza → Code MP1** | Les quatre premiers octets forment la signature `MP1:`. Chaque caractère Base64 utile représente jusqu’à six bits du flux compressé. Touche une case pour voir quels bits sont concernés. |
| **Compressé** | Deux octets d’en-tête zlib précèdent le flux DEFLATE. Les quatre derniers servent au contrôle Adler-32. Un même fragment de flux peut contribuer à plusieurs valeurs. |
| **JSON** | Chaque octet est rattaché à une clé, une valeur ou un signe de structure. Les chemins comme `avatar.outfit.top` désignent les champs du profil partagé. Les caractères accentués peuvent occuper plusieurs octets. |
| **Wii U / 3DS** | Sur les 112 octets, les 8 premiers fournissent le nonce, les 88 suivants sont chiffrés et les 16 derniers authentifient le bloc. **Ver3** montre l’enregistrement de 96 octets reconstitué en clair. |
| **Switch 2** | Les 144 octets reprennent le bloc précédent et ajoutent une marque à la position 112, 15 octets chiffrés et une seconde balise de 16 octets. **Extension** indique les couleurs et la monture supplémentaires. |

<p>
  <img src="fil1.png" width="216" alt="Bits du flux compressé couverts par un caractère Base64">
  <img src="fil2.png" width="216" alt="Correspondance entre une position chiffrée et le bloc Ver3">
  <img src="ver2.png" width="216" alt="Les trois parties de l’octet 48 de Ver3">
  <img src="ext.png" width="216" alt="Teinte des sourcils dans l’extension Switch 2">
</p>

**Exemple pour la 3DS.** Dans **QR brut**, va au numéro 48 et touche **Voir dans Ver3**. L’octet en clair de cet exemple vaut **0x12**. Le bit 0 est réservé, les bits 1 à 4 donnent la forme du visage (9) et les bits 5 à 7 le teint (0). Le bit 0 se lit à droite du nombre binaire.

Le QR console est généré après conversion du Mii. Certains modèles et certaines teintes sont remplacés par des équivalents disponibles sur la console. L’explorateur garde la même génération pendant la consultation du personnage. Une nouvelle génération peut changer les identifiants, le chiffrement et les contrôles. Un fichier CharInfo importé conserve son identifiant, tandis que le QR Plaza retire le champ source avant partage. Le nom et le profil restent lisibles par le destinataire.

## Quel profil choisir pour mon téléphone ?

Ouvre **Réglages → Interface et rendu → Performances et rendu → Benchmark**, puis touche **Lancer le benchmark**. Garde l’application au premier plan. La chaleur et l’économiseur d’énergie peuvent influencer le résultat.

<p>
  <img src="lab-benchmark.png" width="216" alt="Profil actuel et démarrage du test">
  <img src="lab-run.png" width="216" alt="Mesure en cours sur une scène de cinq Mii de démonstration">
</p>

- Le premier palier affiche 5 Mii en Éco. Les suivants passent à 45, 120, 250 et 500 Mii, d’abord en Normal. Si Normal ralentit trop, le même palier est retesté en Éco. Si 500 Mii passent en Normal, un dernier essai mesure le profil Élevé.
- Le test utilise huit modèles de démonstration répétés. Le rendu partage les modèles, les décors, les déplacements et les niveaux de détail de la Plaza. La préparation des portraits et 650 ms de stabilisation sont exclues de chaque mesure.
- Sur au moins deux secondes par palier, le test relève le temps entre les images. Il vise 30 images par seconde, avec une tolérance jusqu’à 28 en moyenne. Le **P90** doit rester inférieur ou égal à 45 ms. Autrement dit, au moins 90 % des images doivent respecter ce délai. Un bon débit moyen peut masquer des saccades.
- L’application propose le dernier couple profil et population validé. Si le premier palier échoue, elle signale que l’objectif est hors d’atteinte et propose le minimum de 5 Mii en Éco. Les chiffres de la capture proviennent du rendu logiciel de développement. Chaque téléphone produit ses propres mesures.

**Appliquer ce profil et cette limite** modifie la qualité 3D et le plafond d’affichage de la Plaza. Le Mii sélectionné garde sa place et toute la bibliothèque reste accessible. Le plafond de fréquence choisi avant le test est restauré. **Rétablir mes réglages** annule l’application depuis l’écran de résultat. Plus tard, l’écran de démarrage du benchmark permet de rétablir le plafond de 500 Mii. Une sauvegarde de la bibliothèque inclut ces préférences. Relance le test si tu changes de téléphone.

[Manuel technique](../2.0.8/Documentation-technique.pdf) · [Lecture des octets](../../mobile/scripts/byte_map.gd) · [Code des QR console](../../android/src/main/java/fr/corbetq/plaza/Legacy.kt) · [Mesures et seuils](../../mobile/scripts/benchmark.gd) · [Tests](../../mobile/tests/lab.gd)
