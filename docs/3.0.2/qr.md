# Partage par QR · 3.0.2

## Ce qui change

Le générateur Android attendait un champ `target` absent des requêtes Mii, tenue, animation et Wi-Fi. Une exception pouvait donc laisser « Création du code… » à l’écran. Ces quatre parcours utilisent maintenant le texte reçu. PlazaPass conserve sa cible explicite. Le résultat reprend l’identifiant de la demande, y compris si le contenu dépasse la capacité du QR.

Le bouton **Agrandir le code QR** présente le symbole en plein écran. Le premier retour ferme le zoom, le suivant revient au partage. Un changement ou une expiration de l’invitation ferme aussi la vue agrandie. Seule la grille du code visible est gardée en mémoire entre deux actualisations.

## Lisibilité et compatibilité

- `QrSymbol.kt` réserve quatre modules blancs sur chaque bord. Le PNG monochrome à 1 bit par pixel est produit ligne par ligne sans tampon ARGB de pleine taille. `QrView.kt` affiche des modules entiers sans lissage et empêche le mode sombre de les inverser.
- Pour les textes, le calcul tient compte du mode de codage, de la taille et de l’indicateur UTF-8 éventuel. Le niveau H est retenu jusqu’à la capacité de la version 10-H, Q jusqu’à 20-Q, M jusqu’à 40-M et L pour les charges les plus longues. Cette règle évite de trop densifier les symboles. Les versions sont celles du standard QR.
- Le masque choisi par ZXing est relu à taille d’export et à trois pixels par module. En cas d’échec, les autres masques standard sont essayés. Le repli privilégie une lecture réussie à pleine taille, puis une grille vérifiée directement pour l’import de fichier. Ce dernier cas ne garantit pas la détection par caméra.
- Les QR des consoles gardent leur générateur binaire, leurs protections et leurs versions. Seul l’emballage PNG est commun aux autres formats. Les 112 ou 144 octets se retrouvent dans un segment binaire unique.

## Vérifications reproductibles

Depuis le dossier `android`, ces commandes lancent les tests JVM et écrivent les huit PNG synthétiques dans un répertoire temporaire. Les dépendances Gradle doivent être disponibles localement.

```sh
export PLAZA_QR_PROOFS="$(mktemp -d)"
gradle --offline testDebugUnitTest --rerun-tasks
```

`QrSymbolTest.kt` décompresse le PNG avec PNGJ 2.1.0, contrôle ses quatre marges puis compare le résultat du lecteur ZXing 3.5.4 avec chaque texte ou séquence d’octets. La deuxième lecture cumule un quart de tour, une réduction à trois pixels par module, un contraste abaissé à 55 et 208 sur 255 et l’effacement d’une zone de 3 × 3 modules. Les huit cas passent les deux lectures. ZXing-C++ 3.2.2 a aussi décodé les huit originaux, avec contrôle des octets des deux formats console.

| Témoin synthétique | Charge (octets) | Version et correction | Côté (px) | PNG (octets) |
|---|---:|---|---:|---:|
| Wi-Fi local | 33 | 4-H | 984 | 862 |
| PlazaPass | 78 | 8-H | 969 | 1 732 |
| Tenue | 198 | 12-Q | 1 022 | 2 247 |
| Mii Plaza | 696 | 21-M | 981 | 4 130 |
| Animation à la limite du format | 2 706 | 39-L | 905 | 8 204 |
| Texte UTF-8 | 29 | 4-H | 984 | 853 |
| Wii U et 3DS | 112 | 7-M | 848 | 985 |
| Switch 2 | 144 | 8-M | 798 | 1 362 |

Ces charges artificielles vérifient le transport. Elles ne constituent ni des Mii importables ni des invitations valides. Le poids compressé varie suivant les données et le compresseur. Les tests existants de `LegacyTest.kt` couvrent aussi les exemples console du dépôt.

Le parcours d’émulateur `android/smoke.py` enregistre les captures `partage-qr` et `partage-qr-agrandi`. Il vérifie les actions dans l’arbre Android, les deux repères supérieurs et les marges latérales sur la capture agrandie, puis les deux retours. Les essais JVM et les contrôles de fichiers ne mesurent pas la lisibilité d’un écran réel au soleil, en mouvement ou par une console physique.
