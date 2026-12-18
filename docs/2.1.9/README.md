# A Little More Like You

**[Écouter le Profil](Profil.ogg) · [Écouter les changements et les deux jingles](Atelier.ogg)**

Dans l’Atelier, choisis les **Yeux**, puis les **Cheveux**. La basse et le claquement sur les temps 2 et 4 gardent le rythme. Les petites bulles soutenues par un marimba passent la main à une ligne funk plus grave. Reviens aux Yeux et tu entendras la suite de la phrase.

La nouvelle musique est activée par défaut. Dans **Réglages → Son et musique**, désactive **Musique adaptative** pour conserver ta musique de fond pendant la création. Le réglage **Musique** coupe l’ensemble du morceau. **Effets sonores** règle les clics et le jingle. Les confirmations musicales exigent que musique, adaptation et effets soient actifs.

<img src="audio.png" width="240" alt="Réglages de la musique adaptative, sous les deux volumes"> <img src="musique-nuit.png" width="240" alt="Le même écran en mode nuit">

## Repères d’écoute

La démonstration provient du mélangeur Godot, avec des changements programmés. Le volume de sortie et les clics d’interface sont exclus de la prise. Les deux confirmations sont présentées séparément à la fin.

| Temps | Écoute |
|---|---|
| 0 s | Yeux, bulles à gauche et à droite et marimba |
| 12 s | Cheveux, transition de 12,045 à 12,500 s sur la grille musicale |
| 20 s | Visage, pizzicatos et réponses du violoncelle |
| 27 s | Nez, cuivres étouffés et petites percussions creuses |
| 32 s | Détails, xylophone et clochette |
| 38 s | Bouche, souffle du sifflement dans le pont |
| 50 s | Dressing, extensions au piano et shaker |
| 59 s | Corps, cordes graves et glissés |
| 66 s | Profil, relais entre instruments |
| 73 s | Trois demandes rapprochées, retour aux Yeux |
| 87,27 s | Retour à la première mesure pendant le passage au Visage |
| 94 puis 97,5 s | Confirmation en fa, puis en la bémol |

## Écriture

Le motif part de la, monte à do puis reste sur le sol, neuvième de l’accord de fa. Après une respiration, fa, ré et do se resserrent. Cette cellule change de registre, d’articulation et de note d’arrivée selon la phrase. Le piano laisse libres les notes hautes que reprend la piste Vêtements. La basse commune est la seule à occuper le grave en continu.

La boucle dure 48 mesures à 132 à la noire en 4/4. Les quatre premières mesures esquissent le motif. Le thème arrive à la mesure 5, sa variation à la 13. Le pont commence à la 21. Le passage au fa mineur prépare le la bémol majeur de la mesure 29. Les fragments se répondent dès la 37, avant le retour au fa de la 45. La suspension de la 48 reste ouverte sur la première mesure.

Le [synthétiseur](../../audio/like-you/instruments.py) construit les sons à partir d’oscillateurs, de bruit filtré et de résonances. La [partition](../../audio/like-you/score.py) contient les accords, leurs renversements, la mélodie et les réponses. La prise Profil organise ses propres relais entre solistes. Les délais et la réverbération de chaque instrument sont imprimés dans sa piste. Le calcul circulaire reprend la fin du tour précédent pour alimenter la réverbération au début du suivant.

## Dans l’application

[Le mélangeur](../../mobile/scripts/adaptive_score.gd) charge les dix pistes au premier besoin. Un seul AudioStreamSynchronized les décode ensemble dans le moteur audio. Ce choix permet de changer de timbre sans repositionner un décodeur en cours de phrase. Il demande de décoder les dix flux pendant la création. L’ensemble s’arrête à la sortie, après l’éventuel jingle. Les morceaux personnels restent sur l’appareil.

[La grille](../../mobile/scripts/score_grid.gd) calcule la prochaine croche à partir de la position de lecture et du nombre de tours. Le fondu dure une noire, environ 455 ms. Les gains sont mis à jour à chaque image à partir de cette horloge. Une image lente peut donc retarder la première mise à jour audible. Une nouvelle demande remplace la demande en attente. En plein fondu, l’interpolation repart de la combinaison déjà audible. Six paires aux attaques très proches ont une correction de niveau progressive, appliquée uniquement aux solistes.

La confirmation suit la réussite de l’écriture de la bibliothèque. La musique s’atténue en 90 ms pour laisser place au jingle de 2,78 s. Les mesures 29 à 42 utilisent la bémol, les autres fa. Si l’Atelier reste ouvert, le volume revient sur 280 ms et la lecture a continué. Une ébauche, un abandon ou une erreur d’écriture ne valident rien.

## Mesures

Niveaux intégrés et crêtes estimées par suréchantillonnage ×4, avant le curseur de sortie. Chaque ligne associe la base commune à une seule piste. Le WAV de préécoute est la somme exacte des échantillons de 00 et 09.

| Piste | Usage | WAV en LUFS | WAV en dBTP | Ogg décodé en LUFS | Ogg en dBTP |
|---|---|---:|---:|---:|---:|
| 01 | Visage et sourcils | −21,02 | −4,77 | −21,00 | −4,68 |
| 02 | Cheveux | −21,00 | −4,82 | −20,97 | −4,72 |
| 03 | Yeux | −21,02 | −4,89 | −20,99 | −4,80 |
| 04 | Nez | −21,00 | −5,48 | −20,97 | −5,37 |
| 05 | Bouche | −21,01 | −5,76 | −20,98 | −5,91 |
| 06 | Détails et accessoires | −20,98 | −4,72 | −20,95 | −4,61 |
| 07 | Dressing et couture | −21,00 | −5,37 | −20,97 | −5,31 |
| 08 | Corps | −20,99 | −3,63 | −20,96 | −3,60 |
| 09 | Profil | −20,99 | −3,44 | −20,96 | −3,44 |

- Les neuf mix perdent au plus 0,12 LU en mono. Les deux jingles mesurent −21,80 LUFS en WAV.
- Pour chaque paire, le test maintient les gains du milieu du fondu sur toute la boucle. Sur les 36 paires après correction, la crête maximale estimée est de −3,15 dBTP. Corps et Profil passent de −2,27 à −3,21 dBTP. Sur la démonstration Godot avant ajout des jingles, FFmpeg mesure −20,9 LUFS et −4,7 dBTP.
- Godot 4.7.2 à 48 kHz a parcouru dix tours sans dérive entre retours successifs. Les dix pistes ont aussi été décodées séparément. Chaque boucle dure 4 189 091 échantillons par canal. Le transport des onglets, les échecs de sauvegarde, les deux tonalités, les préférences et la suspension sont couverts par [les tests du lecteur](../../mobile/tests/music.gd).
- Ces contrôles utilisent le moteur sur ordinateur, avec sortie audio simulée et écoute d’extraits en mono. Le rendu acoustique au casque et sur le haut-parleur du téléphone, la latence tactile et la consommation sur appareil réel restent à vérifier.

[Reproduire les masters et les contrôles](../../audio/like-you/README.md) · [Résultats détaillés](mesures.txt)
