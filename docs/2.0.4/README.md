# Collection Île · Mii Plaza 2.0.4

## Personnaliser le visage

1. Ouvre un Mii dans **Atelier**. Dans **Visage**, touche **Île +** puis **Formes** pour essayer les 16 têtes. Touche **Plaza** dans la barre des catégories pour revenir au catalogue d’origine. La première vignette du catalogue Île reprend le trait de base.
2. Dans **Yeux → Île +**, essaie un modèle, puis **Cils**, **Plis** ou **Reflets**. **Ajuster** permet de déplacer ou d’agrandir les yeux. Les expressions peuvent temporairement remplacer les yeux ou la bouche. Le retour au repos rétablit le choix du portrait.
3. Dans **Détails → Île +**, choisis une monture puis touche **Verres**. Essaie les reflets en tournant le portrait. **Barbe +** propose les barbes en relief et **Duvet** les barbes courtes. La moustache de la collection est dans **Bouche → Île +**.
4. Dans **Cheveux**, choisis une coupe de base, une frange et une extension arrière. **Nuances** règle la deuxième couleur. Ces éléments s’ajoutent aux coupes de Plaza. Les coiffures d’origine de la fiche 544999 ne font pas partie de cette version.

<p>
  <img src="formes.png" width="216" alt="Choix de la forme du visage">
  <img src="regard.png" width="216" alt="Réglages du regard">
  <img src="verres.png" width="216" alt="Quatre opacités de verres">
</p>

[Exemples de visages](visages.png) · [Barbes et oreilles](barbes.png) · [Montures](montures.png) · [Coiffures Plaza](hair.png)

## Composer une tenue

Dans **Dressing → Île**, essaie les hauts, les bas et les chaussures. Les robes et les combinaisons occupent le haut et le bas. Choisir un pantalon ou une jupe rétablit alors le haut classique. Les costumes complets occupent les trois emplacements. Les 17 imprimés utilisent la coupe du haut classique, du pantalon droit et des chaussures de base. Pour revenir aux pièces personnalisées de Plaza, touche **Tenue Plaza**. Touche **Dressing**, **Appliquer la tenue**, puis **Enregistrer** dans l’Atelier.

<p>
  <img src="ile.png" width="216" alt="Choix de la coupe">
  <img src="imprimes.png" width="216" alt="Imprimés coordonnés">
  <img src="costumes.png" width="216" alt="Costumes complets">
</p>

[Voir douze assemblages en mouvement et au repos](tenues.png)

Dans **Style + → Couches**, touche **Tête**, **Cou** ou **Dos**. Les trois couleurs sont indépendantes. La couleur des détails est partagée. Les 17 nouveautés complètent les 8 accessoires existants. Les six looks de la dernière page du dressing combinent plusieurs pièces.

<p>
  <img src="coiffes.png" width="216" alt="Coiffes de la collection Plaza">
  <img src="ailes.png" width="216" alt="Accessoires de dos">
  <img src="import.png" width="216" alt="Position d’un objet GLB personnel">
</p>

[Voir douze combinaisons d’accessoires](board.png)

## Formats et échanges

- **Fichier et QR Plaza** conservent les numéros des pièces intégrées et les couleurs. Utilise la même version ou une version plus récente pour la réception. La sauvegarde inclut les réglages de la bibliothèque.
- **QR et PDF console** utilisent les traits de la console. Les modèles sans équivalent reprennent un réglage compatible ou le trait de base. Les extensions de cheveux, les finitions de verres, les vêtements et les objets personnels restent propres à Plaza.
- **Importer un GLB** ajoute un accessoire statique à la tête, au torse ou au dos. Utilise un fichier GLB 2.0 autonome de 5 Mo maximum, avec au plus 20 000 triangles, sans squelette ni animation. Les textures doivent être des PNG intégrés de 1 024 pixels de côté maximum. Les scènes externes et les extensions de compression ne sont pas prises en charge. La réserve locale est limitée à 32 Mio. Garde tes fichiers d’origine pour les réimporter après un changement de téléphone. Les QR et sauvegardes ne contiennent pas le modèle personnel.

## Origine et conversion

Les neuf archives de cette étape proviennent de la [fiche Mii sur The Models Resource](https://models.spriters-resource.com/nintendo_switch/tomodachilifelivingthedream/asset/544999/), fournies au projet par son propriétaire. Modèles et textures de *Tomodachi Life: Living the Dream* de Nintendo. Extraction créditée à Centrixe. Projet indépendant. La conversion ne confère aucun droit supplémentaire sur les œuvres d’origine.

| Archive | DAE | FBX | PNG | Utilisation |
| --- | ---: | ---: | ---: | --- |
| MiiHead | 32 | 32 | 32 | 16 formes, masques du visage et coordonnées UV de relief |
| MiiNose | 31 | 31 | 206 | Nez, contours et cartes de matière |
| MiiParts | 0 | 0 | 866 | Traits, maquillage, plis, reflets et pilosité |
| MiiEar | 4 | 4 | 0 | Oreilles symétriques |
| MiiBeard | 13 | 13 | 62 | Barbes en volume |
| MiiGlass | 19 | 19 | 38 | Montures et surfaces de verres |
| Cloth | 47 | 47 | 0 | 24 hauts, 5 bas, 11 paires de chaussures et 7 costumes |
| ClothTexDefault | 0 | 0 | 168 | Imprimés et textures des quatre parties de la tenue |
| BodyBaseDefault_Lo | 0 | 0 | 18 | Textures allégées pour les sous-couches |
| **Total** | **146** | **146** | **1 390** | **1 682 fichiers fournis** |

Les DAE contiennent les maillages et les influences des articulations. Les variantes FBX sont redondantes. Les 16 variantes UVSplit des têtes séparent les coordonnées UV déjà présentes sur le modèle principal. Les 600 images de canaux isolés de MiiParts sont comparées aux canaux des PNG couleur à la compilation. L’application charge à la demande 790 textures et 170 maillages après séparation des masques et des contours. Le squelette des vêtements ramène les influences aux dix articulations du corps de Plaza. Les cages de simulation sont exclues.

Pour reproduire la conversion avec Python 3, NumPy et Pillow, place les neuf archives dans le dossier indiqué par `SOURCE`, puis exécute depuis la racine du dépôt sous Bash.

```bash
python3 tools/compile_collection.py -o mobile/art/collection/island.pack \
  "$SOURCE"/{BodyBaseDefault_Lo,Cloth,ClothTexDefault,MiiEar,MiiBeard,MiiGlass}.zip
python3 tools/compile_collection.py -o mobile/art/collection/face.pack \
  "$SOURCE"/{MiiHead,MiiNose,MiiParts}.zip
```

Godot lit chaque entrée compressée indépendamment. Android conserve les deux archives sans deuxième couche de compression afin de permettre l’accès direct aux textures. Les tests de ressources ouvrent les maillages et les textures. Les tests de paquet comparent les deux archives intégrées aux fichiers de référence. Les captures sont produites avec le projet Godot extrait de l’APK sur ordinateur.

### Vérifier les assemblages

Le test suivant combine les 80 paires d’yeux avec deux résolutions de masque, plusieurs angles, les tailles et corpulences extrêmes, et les 47 modèles de vêtements. Il vérifie la transformation des articulations, les cils pendant le clignement et l’aller-retour des données de partage après compression. Le contrôle visuel reste nécessaire pour repérer les chevauchements entre accessoires, sourcils et franges.

```bash
godot --path mobile --audio-driver Dummy --script "$PWD/tools/check_collection.gd"
```
