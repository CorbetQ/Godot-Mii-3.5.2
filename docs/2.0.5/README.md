# Mii Plaza 2.0.5 · Salon Île

![Douze exemples dans le moteur de Mii Plaza](coiffures.png)

## Composer une coiffure

Dans **Atelier → Cheveux**, touche **Île +**. Fais glisser le doigt sur le Mii pour le tourner. Les flèches du catalogue changent de page. Les numéros des planches ci-dessous correspondent aux numéros des miniatures.

1. Pour une coiffure en un geste, ouvre **Coupes** ou **Rétro**. La dernière page de **Coupes** contient aussi l’option **Rasé**.
2. Pour assembler ta coupe, choisis d’abord une **Frange**, puis une **Nuque**. Le Mii se tourne de dos. Tu peux revenir aux franges pour le voir de face.
3. Dans **Attaches**, choisis une hauteur et une position. Les options « duo » placent une attache de chaque côté.
4. Dans **Styles**, choisis par exemple le nº 2 pour de longues couettes ou le nº 5 pour deux chignons. **Libre** retire les attaches et conserve le reste de la coupe.
5. Pour une seconde couleur ou un effet miroir, touche **Plaza** puis **Nuances** ou **Miroir**. Le changement de catalogue conserve la coiffure. Choisir une coupe, une frange ou une extension Plaza remplace la coiffure Île.

<p>
  <img src="salon.png" width="216" alt="Choix d’une coupe complète">
  <img src="retro.png" width="216" alt="Catalogue rétro">
  <img src="franges.png" width="216" alt="Sélection d’une frange">
</p>
<p>
  <img src="nuques.png" width="216" alt="Mii de dos">
  <img src="attaches.png" width="216" alt="Placement des couettes">
  <img src="styles_attaches.png" width="216" alt="Forme des couettes">
</p>

### Compatibilité des attaches

Les 25 styles ont chacun des positions définies. Quand tu choisis un style, le salon conserve le côté et adapte la hauteur si nécessaire. Une attache peut nécessiter un changement de nuque. Choisir ensuite une nuque incompatible retire les attaches. La flèche de retour en arrière annule toute la dernière opération.

Avec un chapeau, le salon emploie la variante prévue pour ce couvre-chef quand elle existe. Les attaches incompatibles sont masquées. Elles réapparaissent dès que tu retires le chapeau. Les vignettes te montrent toujours la forme choisie.

<p>
  <img src="nuque_double.png" width="216" alt="Deux chignons bas avec une couleur par côté">
  <img src="Parts.png" width="384" alt="Les vingt-cinq formes d’attaches">
</p>

### Toutes les planches

| Catalogue | Choix | Aperçu |
| --- | ---: | --- |
| Coupes | 115 | [Coupes complètes](All.png) |
| Rétro | 129 | [Coupes rétro](AllLegacy.png) |
| Franges | 83 | [Vue de face](Front.png) |
| Nuques | 58 | [Vue de dos](Back.png) |
| Styles | 25 | [Formes des attaches](Parts.png) |

### Bibliothèque et échanges

Les six champs de coiffure sont facultatifs. Les anciens profils conservent leurs réglages. Pour partager une coiffure complète, utilise le fichier ou le QR Plaza sur deux appareils à jour. Pour les formats console, **Rétro** retrouve son numéro d’origine, **Rasé** sélectionne le crâne rasé et les créations sans équivalent utilisent la coupe Plaza de base du Mii. Les éléments supplémentaires ne sont pas transmis à la console.

## Corps et visage

Retrouve **Sport** sur la deuxième page de **Dressing → Île → Tenues**. Les treize parties du corps suivent les mêmes dix articulations que les vêtements. Les mains, les coudes ou les jambes visibles sont aussi utilisés avec les autres vêtements de la collection. Les parties entièrement couvertes sont omises. Les repères des mains et des pieds restent disponibles pour les poses.

<p>
  <img src="sport.png" width="216" alt="Sélection de Sport dans le dressing">
  <img src="corps.png" width="384" alt="Exemples de silhouettes et de tenues">
</p>

Sur les 16 têtes Île, le moteur reconstruit un profil de profondeur à partir des 32 échantillons de la colonne centrale du masque de position. Ce profil ajuste la profondeur du nez et du pont des lunettes à leur hauteur. Les visages Plaza gardent leurs propres points de référence.

## Ressources et contrôles

L’archive complète fournie au projet contient les éléments de *Tomodachi Life: Living the Dream* de Nintendo, extraits par Centrixe. [Fiche des modèles](https://models.spriters-resource.com/nintendo_switch/tomodachilifelivingthedream/asset/544999/). Le projet est indépendant. La conversion ne confère aucun droit supplémentaire sur les œuvres d’origine.

Les 7 408 fichiers se répartissent entre 1 217 DAE, leurs 1 217 équivalents FBX et 4 974 PNG. Les 1 682 fichiers des [neuf archives précédentes](../2.0.4/README.md) sont identiques à ceux de cette archive. Le ZIP et les sources 3D brutes restent hors de l’application.

- Le convertisseur lit la géométrie des DAE et vérifie la présence des équivalents FBX. Les repères de position et le modèle sans cheveux ne contiennent aucun triangle. Les attaches sont déjà placées dans les coordonnées de la tête. L’image de crédit ne sert pas de texture.
- Le nouveau fichier `hair.pack` contient 1 185 maillages de coiffures et de décorations, 13 éléments du corps, 1 001 textures et un index. Le nombre de maillages inclut les variantes miroir, les versions sous un chapeau et les différentes positions des attaches.
- Les masques de teinte, de reflet et de détail sont regroupés par canaux RGBA. Les miniatures utilisent les versions allégées. Les normales restent séparées. Un index de noms en mémoire évite de parcourir toute l’archive à chaque recherche de variante.
- Le contrôle de couverture ouvre 3 389 configurations et vérifie l’accès aux 1 185 maillages de coiffures et de décorations. Les tests de visage comparent la profondeur interpolée à six points de chaque masque. Les 160 essais de morphologie et de vêtements couvrent les deux niveaux de détail.

Les captures proviennent du rendu Godot sur ordinateur avec les ressources de l’APK signé. Elles ne mesurent pas les performances sur téléphone.

### Reproduire les fichiers du projet

Depuis la racine du dépôt, avec Python 3, NumPy et Pillow, indique le chemin du ZIP complet contenant le dossier `Mii/`. Les trois fichiers générés peuvent être comparés à ceux du projet avant de les remplacer.

```bash
python3 tools/compile_hair.py "$SOURCE/Mii.zip" -o /tmp/mii-packs
for name in face island hair
do
  cmp "mobile/art/collection/$name.pack" "/tmp/mii-packs/$name.pack"
done
```

Sous Godot 4.7.2, après import du projet, exécute les contrôles suivants. Le dernier requiert un affichage OpenGL.

```bash
godot --headless --path mobile --script res://tests/assets.gd
godot --headless --path mobile --script "$PWD/tools/check_hair.gd"
godot --path mobile --audio-driver Dummy --resolution 256x320 --script "$PWD/tools/check_collection.gd"
```
