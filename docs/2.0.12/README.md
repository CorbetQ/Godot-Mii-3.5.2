# Lire le JSON d’un Mii

Dans **Tous les outils → Explorateur**, sélectionne un Mii puis touche **JSON**. Tu peux aussi partir de **Réglages → Aide et infos → Documentation technique → Explorer un Mii**.

<p>
  <img src="json-code.png" width="216" alt="Code JSON indenté du Mii avec numéros de ligne">
  <img src="json-table.png" width="216" alt="Tableur avec clés, libellés, types et valeurs">
  <img src="json-light.png" width="216" alt="Tableur en thème clair">
</p>

## Retrouver un champ

1. Choisis **Code** pour lire le document dans l’ordre du fichier, ou **Tableur** pour parcourir les valeurs individuelles. Les flèches du bas changent de page.
2. Cherche un champ par son nom, sa valeur ou son libellé. Par exemple, `hat` retrouve le chapeau et ses réglages dans la tenue.
3. Touche la ligne pour voir son chemin complet, le type et la valeur. **Copier la valeur** copie sa représentation JSON, guillemets compris pour un texte.
4. **Voir les octets** ouvre le premier octet de la valeur dans la grille. Les positions commencent à zéro. Un caractère accentué peut occuper plusieurs octets UTF-8.

<p>
  <img src="json-filter.png" width="216" alt="Champs de la coiffe trouvés avec hat">
  <img src="json-detail.png" width="216" alt="Valeur de la coiffe et lien vers les octets du fichier">
  <img src="json-file.png" width="216" alt="Lecture locale d’un tableau JSON externe">
</p>

## Choisir la source

- **Fichier → JSON** conserve les octets du fichier Mii Plaza ouvert, y compris les espaces et les clés dans leur ordre d’origine. Pour un Mii de la bibliothèque, le document correspond au profil partageable. L’identifiant CharInfo d’origine est retiré.
- **QR Plaza → JSON** affiche le document du QR après décompression. Dans **QR Plaza → JSON brut**, la grille reste accessible. Un fichier importé avec une mise en forme particulière peut avoir des positions différentes dans le QR.
- **Ouvrir .json** accepte aussi les documents indépendants, même quand la bibliothèque est vide. Leur lecture et leur export sont locaux. Aucun profil n’est ajouté. Le fichier doit être en UTF-8 et tenir dans 1 Mio, 12 000 valeurs et 32 niveaux. Les clés et chemins sont limités à 512 et 1 024 caractères.
- **Exporter .json** restitue les octets du document affiché. La présentation en lignes et la recherche laissent les données intactes.

## Examiner un QR console

Choisis **Wii U/3DS** pour parcourir les 112 octets du QR et les 96 octets Ver3 en clair. **Switch 2** utilise 144 octets et ajoute une couche **Extension**. **Voir le QR** affiche l’image issue du même enregistrement. Passer d’une couche à l’autre garde le même identifiant temporaire.

<p>
  <img src="qr-2.png" width="216" alt="Wii U et 3DS, octets du QR et accès à Ver3">
  <img src="qr-3.png" width="216" alt="Switch 2, octets du QR et accès à l’extension">
</p>

Ces captures utilisent un Mii de démonstration. Les données des QR proviennent du convertisseur Kotlin de l’application, avec un rendu de l’interface dans Godot sur ordinateur.

Sous Android, le moteur Godot déclare les fonctions du module Java dans un registre distinct. L’Explorateur interroge maintenant ce registre pour accéder à la génération des QR. Si le module manque, l’écran indique la cause et permet de consulter le fichier Mii Plaza. En cas d’échec du rendu de l’image, les octets déjà convertis restent disponibles.

[Visualiseur](../../mobile/scripts/json_viewer.gd) · [Index des octets](../../mobile/scripts/byte_map.gd) · [Tests](../../mobile/tests/explorer.gd)
