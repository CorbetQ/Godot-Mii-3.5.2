# Chassé-croisé · Partition

[Écouter ou modifier le MIDI multipiste](score.mid) · [Grille et événements](score.json) · [Phrases éditables](compose.py)

Le mouvement est un 4/4 à 115,2 noires par minute, en mi bémol majeur. Le piano rond entre sur le premier contretemps, avec si♭4–sol4 puis un saut de quinte vers ré5. Le do5 suspend la phrase. La mesure suivante commence par un silence du soliste. Après fa4 et mi♭4, l’alto répond en deux notes pincées, sol3 puis si♭3.

## Repères

| Mesures | Début | Ce qu’on peut suivre à l’oreille |
|---|---|---|
| 1–8 | 0 s | Sur la basse mi♭–si♭–sol, le clavier pose sa question. La clarinette reprend son rythme en changeant les hauteurs. Le mi naturel de la mesure 4 se résout au fa une double croche plus tard. |
| 9–16 | 16,67 s | La clarinette commence. L’alto descend lentement de do à sol. Les accords de la♭ majeur puis mineur conduisent le do au do♭ à la basse, dans la nappe et chez le soliste. |
| 17–24 | 33,33 s | Éclaircie en fa majeur. La partie d’archet s’étend et les percussions laissent davantage de vide. Les croches gardent la même longueur. |
| 25–32 | 50 s | Une mesure de petites réponses au maillet et en pizzicato alterne avec une phrase plus longue du bois ou du violoncelle. |
| 33–40 | 66,67 s | La clarinette étire les deux premières notes du motif. Le sol de six croches traverse la barre de mesure. Le clavier puis le violoncelle prennent la suite. |
| 41–48 | 83,33 s | Le demi-ton do–do♭ revient. La fin resserre les échanges. Sur la dernière croche, le sol du maillet flotte au-dessus du ré de la basse qui rejoint le mi♭ de la première mesure. |

En Réglages, on peut suivre le même parcours en écoutant la basse et le mouvement intérieur des accords. La nappe ne joue aucun arpège. Dans les passages à quatre voix, 153 des 188 mouvements entre accords voisins conservent la même note ou avancent d’un ton au plus, raccord compris. Les approches chromatiques de la basse restent brèves et rejoignent la fondamentale suivante, parfois une octave plus bas. Le contrôle de partition conserve les couleurs de neuvième et les retards du motif. Il refuse les frottements directs de seconde mineure entre soliste et nappe qui durent au moins trois quarts de temps.

## Pistes et répétition

| Groupe | Pistes | Événements |
|---|---|---:|
| B | Basse | 159 |
| P | Grosse caisse, balai, shaker, cercle, peau | 371 |
| H | Nappe d’accords | 209 |
| M | Clavier, clarinette, violon, alto, violoncelle, piano électrique, maillet | 227 |

Les pistes B, P et H constituent le socle commun. La ligne principale de M comprend 169 attaques sur les 227 événements de cette famille. Les 58 autres servent de ponctuations et de voix intérieures. Chaque note porte son articulation, sa vélocité, une variante et un indicateur de premier plan utilisé lors de la réduction pour les consoles.

### Modifier la musique

La source de la partition est `compose.py`. Dans `CHART`, une virgule partage une mesure en deux accords de deux temps. `CHORDS` fixe le renversement de basse, les notes de nappe et les deux guides harmoniques des profils à quatre voix. Pour les solos, modifier `LEAD`. Pour les voix d’accompagnement, modifier `INNER`. Chaque entrée de `LEAD` et de `BASS` couvre une mesure. Les positions des notes dans les phrases se comptent en croches à partir de zéro, avec do4 = MIDI 60.

Par exemple, `5:D5:1:88` joue le ré5 sur le « et » du troisième temps, pendant une croche, à la vélocité 88. La graine 271828 contrôle les écarts de jeu des percussions et des accords. Après installation des [dépendances de production](../requirements.txt), lancer depuis la racine du dépôt les commandes suivantes.

```sh
python3 tools/audio/chasse/compose.py
python3 tools/audio/chasse/compose.py --check
```

La première commande régénère uniquement les deux exports de cette partition. La seconde compare les fichiers à la source sans les réécrire. Si l’on travaille dans un séquenceur, conserver la session éditée sous un autre nom et reporter les modifications voulues dans les phrases avant toute nouvelle génération. Le contrôle fixe les repères du motif, la durée de la boucle, les renversements, les notes guides, les ambitus et les dissonances autorisées. Lors d’une réécriture volontaire, mettre également à jour ces repères.

### Horloge

Le JSON utilise exclusivement des trames entières pour la position et la durée. À 48 kHz, une noire occupe 25 000 trames et une mesure 100 000 trames. La boucle en fait 4 800 000. Le fichier MIDI de type 1 contient une piste de direction, les 14 pistes instrumentales et les changements de programme entre cordes pincées et frottées. Les programmes General MIDI servent de repères d’audition. Les timbres Android proviennent du rendu HD ou de la synthèse rétro.

Le MIDI compte 25 000 ticks par noire. Comme il encode la durée d’une noire en microsecondes entières, le conducteur distribue 520 833, 520 834 puis 520 833 µs par groupes de seize noires. L’écart maximal avec la partition est de 0,256 trame et s’annule toutes les douze mesures. La durée totale relue est de 100 secondes. Les variations de tempo au sixième chiffre compensent l’arrondi du format. La production audio suit directement l’horloge fixe du JSON.
