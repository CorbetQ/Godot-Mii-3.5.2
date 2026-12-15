# Comment fonctionne Mii Plaza ?

[Ouvrir la documentation technique de 47 pages](Documentation-technique.pdf) · [Consulter le manuel pratique](../2.0.7/Manuel-Mii-Plaza.pdf)

Dans **Réglages → Aide et infos → Documentation technique**, cherche « octets », « cheveux », « MP1 » ou le nom d’un fichier source. Touche l’illustration d’une fiche pour lire ses légendes. Les flèches permettent de parcourir les résultats de la recherche. Le bouton PDF enregistre une fiche, un thème ou les 46 fiches avec un sommaire cliquable, selon l’écran ouvert.

<p>
  <img src="tech-aide.png" width="216" alt="Les trois entrées de l’aide">
  <img src="tech-index.png" width="216" alt="Les huit thèmes de la documentation technique">
  <img src="tech-charinfo.png" width="216" alt="Repérer les octets du profil CharInfo">
</p>

## Sommaire et code associé

Les pages indiquées correspondent au PDF complet. Dans une fiche, la ligne sous le titre donne les fichiers qui mettent en œuvre le mécanisme décrit.

| Pages | Thème | Pour retrouver le code |
| --- | --- | --- |
| 2 à 5 | Architecture et exemple de Zoé | [Données d’un profil](../../mobile/scripts/avatar_data.gd), [Atelier](../../mobile/scripts/main.gd) |
| 6 à 13 | Construction du modèle 3D | [Corps](../../mobile/scripts/body.gd), [articulations](../../mobile/scripts/puppet.gd), [visage](../../mobile/scripts/portrait.gd), [reflets](../../mobile/scripts/hair.gdshader) |
| 14 à 19 | Fichiers et stockage | [Sauvegardes et récupération](../../mobile/scripts/store.gd), [pièces personnelles](../../mobile/scripts/local_piece.gd) |
| 20 à 25 | Conversion, CharInfo et grilles | [Palettes](../../mobile/scripts/console_mii.gd), [Wii](../../mobile/scripts/wii_mii.gd), [grilles](../../mobile/scripts/console_recipe.gd) |
| 26 à 31 | QR de Mii Plaza | [Pont Android](../../android/src/main/java/fr/corbetq/plaza/Plaza.kt), [animations](../../mobile/scripts/animation_code.gd), [tenues](../../mobile/scripts/couture.gd) |
| 32 à 36 | QR de consoles et import Mii Maker | [Blocs Ver3 et Switch 2](../../android/src/main/java/fr/corbetq/plaza/Legacy.kt), [lecture des fichiers](../../android/src/main/java/fr/corbetq/plaza/MiiMakerData.kt) |
| 37 à 41 | Scènes, place et cinéma | [Images clés](../../mobile/scripts/pose_track.gd), [foule](../../mobile/scripts/crowd.gd), [film](../../mobile/scripts/cinema.gd) |
| 42 à 47 | Analyse photo, réseau et documents | [Face2Mii](../../android/src/main/java/fr/corbetq/plaza/Face2Mii.kt), [PlazaPass](../../android/src/main/java/fr/corbetq/plaza/PlazaPass.kt), [export PDF](../../mobile/scripts/help_book.gd) |

## Suivre Zoé du profil au QR

<p>
  <img src="tech-zoe.png" width="216" alt="Deux transformations du profil au code de Zoé">
  <img src="tech-code.png" width="216" alt="Code MP1 de démonstration de Zoé, à scanner depuis Partage">
</p>

Zoé est le modèle de démonstration produit par `AvatarData.fresh(1)`. Son QR est intégré à la fiche **QR Plaza → Du profil au QR de Zoé** et à la page 26 du manuel. Tu peux scanner l’illustration agrandie avec un autre téléphone ou importer une capture dans **Partage → Recevoir → QR en image**. L’aperçu attend ton accord avant d’ajouter le Mii.

| Étape | Mesure pour cet exemple |
| --- | --- |
| Profil portable sérialisé par `Store.encode` | 955 octets UTF-8 |
| Compression DEFLATE de Godot | 436 octets |
| Représentation Base64 | 584 caractères |
| Ajout du préfixe `MP1:` | 588 caractères |
| Matrice ZXing en mode octet | Version 17, correction L, 85 × 85 modules avant marge |

Les quatre grands formats de partage de Plaza n’emportent pas les mêmes informations. Un profil MP1 peut inclure le surnom et la date d’anniversaire renseignés. LOOK1 ne transporte que la tenue portable. ANIM1 contient les clés d’une animation. PASS1 contient une invitation temporaire au réseau local, à garder privée.

## Mettre à jour la documentation

Le [catalogue](../../mobile/scripts/technical_topics.gd) contient les textes et les légendes. Les 45 captures partagées avec le manuel pratique proviennent de `help.pack`. Les identifiants commençant par `@` désignent les 43 schémas de `technical.pack`. Pour régénérer les schémas, utilise Godot 4.7.2 avec un affichage disponible depuis la racine du dépôt.

```sh
godot --audio-driver Dummy --path mobile --resolution 432x768 --script ../tools/render_plates.gd
```

Le [QR de démonstration](../../tools/zoe-qr.png) est une matrice ZXing de 93 × 93 pixels, marge de quatre modules incluse. Si le format portable évolue, recalcule les mesures, régénère ce QR et vérifie sa lecture dans le PDF et l’illustration agrandie. Les [tests techniques](../../mobile/tests/technical.gd) vérifient les exemples binaires, les illustrations, les recherches, la navigation et les trois niveaux d’export.
