# Le Bal des voisins · carnet de partition

Le morceau est en fa majeur à 120 BPM. Une noire dure 24 000 trames à 48 kHz. Les croches sont droites et les phrases repartent toutes les huit mesures. La partition complète dure 96 secondes.

## Jouer la question

Sur les huit croches de la première mesure, compte « un et deux et trois et quatre et ». Entre sur le premier « et » avec **do5**, puis joue deux **la4** très courts sur deux et trois. Relance le second avec **do5, ré5**. Laisse la dernière croche vide. Tiens le **fa5** suivant presque trois croches. La basse joue **mi2**. Le frottement se détend sur **mi5**, la phrase se pose sur **do5** et le dernier temps reste disponible. La réponse commence plus bas, sur **fa, la, ré**.

Une boucle se repère aux six scènes suivantes. Les numéros de mesure commencent à 1.

| Mesures | Temps | Harmonie, une mesure par accord | À écouter |
|---|---|---|---|
| 1–8 · A | 0 s | F6 · C7/E · Dm7 · A7/C♯ · B♭6 · F/A · Gm7 · C7 | Deux petits coups, la réponse grave et un espace pour répondre à la fin de la mesure 4. |
| 9–16 · A’ | 16 s | F6 · F7/E♭ · B♭/D · B♭m/D♭ · F/C · D7 · Gm7 · C7 | Le motif se retourne. La basse descend fa, mi♭, ré, ré♭, do. Le passage par si♭ mineur retarde le retour à fa. |
| 17–24 · B | 32 s | Dm7 · G7 · Cmaj7 · A7 · Dm7 · G7 · Gm7 · C7 | L’accordéon prend le chant dès P2. Ses accords s’interrompent. À 40 s, au passage P2 → P3, le basson entre sur ré3. |
| 25–32 · C | 48 s | B♭6 · Bdim7 · F/C · D7 · Gm7 · C7 · F6 · C7 | Deux interjections décalées, un fa qui glisse vers fa♯ et la dernière réplique. À 63,5 s, le quatrième temps demeure libre. |
| 33–40 · A’’ | 64 s | F6 · C7/E · Dm7 · F7/C · B♭6 · B♭m6 · F/A · D7 | La question revient. En P7, le sifflet reste seul deux mesures. La fanfare repart sur la deuxième croche de la mesure 35, à environ 68,25 s. |
| 41–48 · D | 80 s | Gm7 · C7 · Am7 · D7 · Gm7 · G7 · C7sus4 · C7 | La cadence passe par le fa suspendu sur do7. Le mi final conduit au fa de la reprise. |

## Changer l’orchestration

Dans [compose.py](compose.py), les constantes `SONG`, `BASS`, `DYADS` et `OFFBEATS` donnent les 48 mesures dans l’ordre. Une position de 0 correspond au premier temps et une position de 7 au dernier contretemps. Un nombre comme 3,5 indique la double croche juste avant le troisième temps. Le point décimal sert à l’écriture en Python.

`1:C5.:.75:84` désigne un do5 marqué sur la deuxième croche, tenu trois quarts de croche avec une vélocité de 84. Le point après la hauteur marque l’accent. `+` réunit des notes simultanées. Les durées inférieures ou égales à 0,85 croche donnent des attaques piquées. La graine dépend du pupitre, de la mesure et de la position de la note. Une note inchangée conserve donc sa prise entre deux paliers. Les attaques en début de mesure restent sur la grille.

| Version | Conduite des voix |
|---|---|
| P0 | Le sifflet parcourt les six phrases. Le grelot ponctue quatorze silences. |
| P1 | Le tuba répond seul dans le grave. Ses approches chromatiques courtes mènent aux changements de basse. |
| P2 | Les deux anches de l’accordéon jouent des contretemps, puis passent au chant dans B. |
| P3 | `RELAY` confie des fragments de la mélodie aux bois. `REEDS` alterne les répliques du basson et de la clarinette. Un soliste qui prend la phrase principale laisse sa réponse habituelle de côté. |
| P4 | `HORNS` remplace plusieurs contretemps par des appels de cuivres à une ou deux voix. |
| P5 | `TUTTI` ajoute des harmonies ponctuelles et le grelot marque certaines fins de phrase. |
| P6A et P6B | `SOLO_A` remplace les mesures 9–12 par le basson syncopé. `SOLO_B` donne les mesures 17–24 à la clarinette liée. |
| P7A et P7B | Les appels de `PARADE_A` et les réponses alternatives de `PARADE_B` entourent des relais courts. L’ordre des relais change au tour suivant. Les deux cadences diffèrent aux mesures 47–48. |

## Reconstruire et contrôler

Avec Python 3 et `mido` de [requirements.txt](../requirements.txt), depuis la racine du dépôt, ces commandes régénèrent les fichiers puis en vérifient le contenu. La dernière écrit aussi les dix MIDI séparés dans le dossier indiqué.

```bash
python3 -B tools/audio/bal/compose.py
python3 -B tools/audio/bal/compose.py --check
python3 -B tools/audio/bal/compose.py --check --midi-dir ../midi-bal
```

[score.json](score.json) conserve les dix orchestrations dans l’ordre de `labels`. Chaque entrée de `versions` est une suite d’événements triés. Les six champs d’un événement sont la trame d’attaque, l’identifiant du pupitre, la note MIDI, la durée de touche en trames, la vélocité et l’articulation. Le relâchement des voix et la réverbération se règlent dans le moteur audio. La source à modifier avant régénération est [compose.py](compose.py).

[score.mid](score.mid) contient P7A au format MIDI 1. Chaque export comporte une piste de direction, les six repères de scène, la grille et sept pistes instrumentales. La résolution de 24 000 divisions par noire permet de conserver exactement les positions des notes. Les programmes General MIDI servent de repères pour un séquenceur. Le jeu utilise les timbres de [presets.json](presets.json).

La vérification relit les dix fichiers MIDI en mémoire et compare chaque attaque, fin de note, hauteur et vélocité. Elle vérifie les instruments attendus, la tessiture, la coupure de la mesure 32, le retour du sifflet, la stabilité du tuba entre P2 et P3, les deux variantes et le maximum de six notes simultanées avant relâchements.
