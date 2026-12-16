# Ton Mii en 3D et dans l’explorateur

| Ce que tu veux faire | Format à choisir |
|---|---|
| Placer un Mii dans une scène 3D | **.glb** contient les formes et les textures du personnage dans la pose choisie. |
| Reprendre le Mii dans l’Atelier ou étudier ses paramètres | **.miiplaza** contient les réglages portables du Mii au format JSON. |

## Enregistrer le modèle 3D

1. Dans **Partage → Envoyer**, touche le portrait pour choisir un Mii, puis touche **Modèle 3D (.glb)**.
2. Fais glisser le doigt sur le personnage ou utilise les flèches pour examiner son dos et ses accessoires. **Face** réinitialise la vue. La rotation de l’aperçu ne change pas l’orientation du modèle enregistré.
3. Sélectionne **Pose du Mii** pour garder son geste ou **Bras baissés** pour une posture neutre. Ce choix laisse le Mii de la bibliothèque intact.
4. Touche **Enregistrer** pour choisir un dossier ou **Partager** pour envoyer le fichier à une application Android. Les textures sont déjà incluses.

<p>
  <img src="model-share.png" width="216" alt="Choix du format dans Partage">
  <img src="model-preview.png" width="216" alt="Zoé porte une tenue Île à motifs avec le bras levé">
  <img src="model-night.png" width="216" alt="Aperçu d’une tenue classique en mode nuit">
</p>

### Ouvrir le résultat

Dans Blender, choisis **Fichier → Importer → glTF 2.0**, sélectionne le GLB et passe en aperçu des matériaux. Dans Godot, glisse le GLB dans le dossier du projet et ajoute-le à une scène éclairée.

![Deux GLB exportés dans Mii Plaza puis importés ensemble dans Blender](export-blender.png)

Le modèle comprend les éléments visibles, y compris les accessoires 3D personnels. Vérifie leur présence avant de partager. Le nom du Mii sert à proposer le nom du fichier. Le modèle ne contient ni la fiche du Mii ni les autres habitants de ta bibliothèque.

L’application applique la pose aux sommets des vêtements et intègre les traits du visage aux textures. Le fichier est statique, sans squelette ni piste d’animation. Les matériaux glTF utilisent la lumière du logiciel de destination. Les reflets des cheveux et les ombres peuvent donc différer de l’aperçu sur le téléphone.

## Explorer un fichier Mii Plaza

Ouvre **Réglages → Aide et infos → Documentation technique → Explorer un Mii**, puis **Fichier**. Tu peux aussi rechercher **Explorateur** dans **Tous les outils**.

- Pour examiner un Mii de la bibliothèque, touche son portrait et sélectionne le personnage.
- Pour lire un fichier reçu, touche **Ouvrir .miiplaza** et sélectionne-le dans les fichiers du téléphone. Si ta bibliothèque est vide, le bouton d’ouverture apparaît directement.
- Pour ajouter ce Mii à la bibliothèque, utilise **Partage → Recevoir**. L’explorateur fonctionne en lecture seule.

<img src="plaza-file.png" width="260" alt="La case 636 ouvre la valeur avatar.name et son lien vers CharInfo">

### Exemple avec Zoé

Touche **Nom**. Dans la capture, la valeur commence à l’octet 636. Les six octets `22 5A 6F C3 A9 22` représentent `"Zoé"`. Les guillemets prennent chacun un octet et le **é** en prend deux en UTF-8. La position du nom varie d’un fichier à l’autre.

Touche **Coupe → Voir dans CharInfo** pour retrouver la coupe de base à l’octet 49. Pour explorer une tenue, touche **Fichier → Tenue → Voir dans QR Plaza**. La tenue est un réglage propre à Mii Plaza. Le QR Plaza transporte le JSON de partage sous forme compressée.

### Ce que conserve l’export

**Exporter** enregistre les octets de l’onglet actif. Pour un Mii de la bibliothèque, l’onglet **Fichier** correspond au fichier portable de **Partage → Envoyer → Fichier Mii Plaza**. Les références aux accessoires personnels locaux sont retirées lors de sa création. Pour un fichier externe, l’explorateur restitue les octets d’origine, y compris les espaces et les sauts de ligne. Les autres onglets présentent les conversions du personnage lu.

L’explorateur lit les fichiers individuels Mii Plaza de version 1 en UTF-8 jusqu’à 16 Kio. Si le fichier est invalide ou trop volumineux, la vue précédente reste disponible.

[Export glTF](../../mobile/scripts/model_glb.gd) · [Matériaux](../../mobile/scripts/model_materials.gd) · [Lecture des octets](../../mobile/scripts/byte_map.gd) · [Tests](../../mobile/tests/model.gd)
