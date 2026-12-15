# Mii Plaza 2.0.7 · Guides illustrés

[Lire le manuel de 77 pages](Manuel-Mii-Plaza.pdf)

Ouvre **Réglages → Aide et infos → Guides illustrés**. Choisis un thème ou écris quelques mots dans le champ de recherche. Par exemple, « levres » retrouve **Nez, bouche et rouge à lèvres**. Touche la loupe sur une illustration pour lire les commandes. Avec **Retour**, tu retrouves la fiche puis la liste à la même page.

<p>
  <img src="guides.png" width="216" alt="Accueil des guides et recherche">
  <img src="guides-atelier.png" width="216" alt="Première page des fiches de l’Atelier">
  <img src="guides-bouche.png" width="216" alt="La fiche Bouche en deux étapes avec loupes et export PDF">
</p>

Pour accéder directement à un outil, **Aide et infos → Guide des outils** conserve les raccourcis.

## Choisir ce qu’on emporte

Sur une fiche, **Exporter la fiche en PDF** produit une page A4. Dans un thème, **Exporter ce thème en PDF** rassemble toutes ses fiches, y compris les pages suivantes. Sur l’accueil des guides, **Manuel complet en PDF** inclut les huit thèmes. Le sommaire renvoie à la première page de chaque thème.

| Thème | Pages du manuel | Exemples |
| --- | --- | --- |
| Premiers pas | 2 à 10 | Créer, reprendre un brouillon, Face2Mii, fusion, groupes et corbeille |
| Atelier | 11 à 19 | Composer une coupe, placer une attache, masquer le rouge à lèvres |
| Dressing | 20 à 25 | Pièces Île, tenues, motifs, accessoires 3D et couture |
| Studio | 26 à 35 | Photos de groupe, expressions, images clés et films |
| Vie | 36 à 42 | Place, maison, caractère, voisins, journal et défis |
| Jeux | 43 à 57 | Arcade, mèmes, enquête et les cinq jeux de Mii Party |
| Échanges | 58 à 67 | Mii, animations, PlazaPass, QR de consoles et fiches de recréation |
| Réglages | 68 à 77 | Accessibilité, rendu, musique, sauvegardes et mises à jour |

Les captures montrent des Mii de démonstration. La lecture et la génération des PDF utilisent les illustrations fournies avec l’application. Elles ne demandent ni photo personnelle, ni connexion. Les captures conservent leur thème d’origine en mode nuit.

## Revenir sur un brouillon

<p>
  <img src="sortie.png" width="216" alt="Choix avant de sortir de l’Atelier">
  <img src="guides-brouillon.png" width="216" alt="Guide des brouillons en contraste renforcé et texte agrandi">
</p>

Quand la flèche ou le retour Android va fermer l’Atelier, une fenêtre te laisse choisir.

- **Enregistrer le brouillon** permet de le reprendre depuis l’accueil ou depuis **Créer**.
- **Supprimer le brouillon** abandonne cet essai. Si tu modifiais un Mii existant, la dernière version de la bibliothèque reste intacte.
- **Continuer à modifier** ou un deuxième **Retour** ferme la fenêtre et te laisse dans l’éditeur.

Si tu as ouvert le clavier, un nuancier, la liste des pages ou les ajustements, le premier retour ferme d’abord ce panneau. Pour enregistrer une création terminée dans la bibliothèque, utilise **Enregistrer** dans l’Atelier.

## Mise à jour des illustrations

Les textes et les identifiants des captures se trouvent dans [help_topics.gd](../../mobile/scripts/help_topics.gd). Le lecteur et le PDF partagent les mêmes fiches. Le bandeau, les numéros et le pied de page sont communs avec les fiches de recréation sur console.

Pour renouveler les 134 captures distinctes, regroupe les PNG de démonstration de 432 × 768 pixels et lance la commande suivante à la racine du dépôt.

```sh
python3 tools/pack_help.py chemin/des/captures chemin/des/autres/captures
```

Le premier dossier qui contient chaque nom est prioritaire. Le script vérifie les dimensions et la présence de chaque image avant de remplacer le paquet. Les tests de l’APK couvrent le sommaire, les recherches, la navigation, le zoom, le texte agrandi, les trois exports et l’annulation de la génération. Les parcours de l’Atelier vérifient les trois choix et la conservation du Mii d’origine.
