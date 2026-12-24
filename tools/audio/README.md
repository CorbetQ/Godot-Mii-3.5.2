# Bibliothèque HD de Mii Plaza

[Le Bal des voisins / Place HD](bal/README.md) se joue dans **Ma Plaza → Place** avec le fond HD intégré. Il propose huit paliers, dix orchestrations et [un simulateur de population](bal/README.md#simulateur).

[Chassé-croisé / Interface](chasse/README.md) et [ses versions rétro](retro.md) utilisent le même catalogue et le même studio. La commande de reconstruction de l’interface est `python3 -B tools/audio/chasse/rebuild.py --offline` après acquisition.

## Écouter dans Mii Plaza

Ouvrir **Réglages → Musique et sons → Musiques de Mii Plaza** ou rechercher le titre dans **Tous les outils**. Le lecteur utilise les pistes déjà installées. Le style graphique sélectionné s’applique aussi à la préécoute.

| Thème | Versions à écouter | Pistes dans l’APK |
|---|---|---|
| Chassé-croisé | Accueil et Réglages | Deux pistes synchronisées dans `assets/audio` |
| De main en main | Choix, préparation et lecture du QR | Quatre pistes dans `assets/art/hand` |
| [A Little More Like You](../../audio/like-you/README.md) | Neuf versions de l’Atelier et du Dressing | Un accompagnement et neuf solistes dans `assets/art/like_you` |

Une deuxième pression sur la version choisie, **Terminer l’écoute** ou la sortie de la page rendent la main à la musique habituelle. Le morceau personnel est mis en pause pendant l’écoute. Les interrupteurs de l’Atelier et du partage contrôlent uniquement le démarrage automatique. La préécoute respecte le volume et la coupure de la musique. Seule une action explicite sur **Activer la musique** rétablit le son.

Pour contrôler les pistes d’un APK construit avec `android/build.sh`, lancer ces commandes depuis la racine avec le SDK Android, Python, NumPy et FFmpeg doté de libmp3lame.

```sh
apk="$(realpath android/build/MiiPlaza-3.0.8.apk)"
bash android/test-apk.sh "$apk"
python3 -B tools/audio/album.py "$apk" ../Musiques.mp3
```

Le montage de 74 secondes parcourt les 14 versions en HD au volume musical maximal. Il est calculé hors ligne à partir de l’APK. Le fichier `Musiques.json` fournit les repères, les empreintes des 16 pistes et les mesures après décodage. Le scénario `android/test-music.py` est réservé à l’émulateur jetable de test. Il vérifie la reprise d’une piste personnelle après l’écoute du partage et de l’Atelier, puis le retour à Chassé-croisé.

## De main en main · Atelier de production

La [partition](score.json) et les [presets](presets.json) sont les deux entrées du rendu. Le téléphone charge seulement quatre Vorbis et huit sons courts. Les prises, les masters et les outils Python restent sur la machine de production.

## Reconstruire

Depuis la racine du dépôt, utiliser Python 3.12, curl, FFmpeg avec libvorbis, 7-Zip sous la commande `7za` et les versions de [requirements.txt](requirements.txt). Essais sous Linux avec Python 3.12.14, 7-Zip 25.01, FFmpeg 7.1.5, Godot 4.7.2 et OpenJDK 17. Prévoir environ 2 Gio de travail et davantage pour une compilation Android.

```bash
python3 -m venv "$HOME/.venvs/plaza"
source "$HOME/.venvs/plaza/bin/activate"
python -m pip install -r tools/audio/requirements.txt
export PLAZA_BANK="$HOME/.cache/plaza-instruments"
export OPENBLAS_NUM_THREADS=1
python tools/audio/rebuild.py
```

La commande unique de reconstruction hors ligne est `python tools/audio/rebuild.py --offline`. Elle fonctionne après une première acquisition ou après extraction du paquet de production dans un dossier contenant `tools/`, `audio/`, `mobile/` et `library/`. Dans ce dernier cas, lancer les commandes depuis ce dossier après `export PLAZA_BANK="$PWD/library"`. Le paquet ne contient aucun visuel des banques. L’acquisition hors ligne vérifie les empreintes des fichiers extraits lorsque les archives 7z ne sont pas présentes. Les dépendances doivent déjà être installées. Pour limiter la mémoire, utiliser `export PLAZA_WORKERS=1`.

## Écouter et modifier

Après le rendu, lancer `python tools/audio/studio.py`, puis ouvrir [l’atelier local](http://127.0.0.1:8750/). Le serveur écoute uniquement sur 127.0.0.1. Aucun service externe ne reçoit les notes ni les prises.

1. Choisir un instrument. Utiliser le clavier à la souris ou les touches A Z E R T Y U I. Régler la durée, la vélocité et le tempo des modulations.
2. Copier A dans B et modifier B. Les boutons A et B rejouent la même note. « Niveau égal » vise −26 LUFS sur la note isolée et plafonne les crêtes. Désactiver cette option pour comparer les gains. « Sans effets » désactive la chaîne d’insertion. Décocher Solo ajoute la basse et les percussions du début du thème.
3. Déplier les familles de paramètres. Dans la chaîne d’effets, cocher, doser, déplacer ou retirer les blocs. Le panneau JSON donne aussi accès aux matrices, tables, formes, filtres et réglages par prise. Choisir **Appliquer le JSON** après toute édition manuelle.
4. Sauver ou dupliquer dans le stockage local du navigateur. Réinitialiser rappelle le réglage d’usine. **Preset JSON** télécharge la variante active. Pour modifier la partition de référence, reporter son champ `patch` sous la bonne clé dans `presets.json`. **WAV** exporte la dernière écoute.
5. Le catalogue accepte plusieurs mots, par exemple `violin pizz`, `cello low`, `nylon finger`, `wood rhythm` ou un nom de prise. **Brut** garde le nombre de canaux et la résolution du fichier. **Traité** joue la zone à sa note racine. **En contexte** ajoute la section rythmique. Ces préécoutes sont générées à la demande.

## Étapes indépendantes

| Commande depuis la racine | Résultat |
|---|---|
| `python tools/audio/bank.py` | Acquisition HTTPS avec SHA-256, extraction sélective et audit dans PLAZA_BANK |
| `python tools/audio/bank.py --offline` | Contrôle du cache et reconstruction de zones.json, intonation.json, audit.json et ignored.json |
| `python tools/audio/harmony.py` | Contrôle d’accords, d’attaques, de durées et de retours du motif aux deux tempos |
| `python tools/audio/tuning_test.py` | Mesure des notes effectivement jouées avec et sans étalonnage, hors glissés |
| `python tools/audio/continuity.py` | Vérifie que le détecteur distingue une respiration écrite de trois coupures artificielles |
| `python tools/audio/compare.py /chemin/anciens-masters` | Crée Comparaison.wav et un lecteur HTML autonome à partir des deux jeux de masters A.wav, B.wav et C.wav |
| `python tools/audio/cues.py` | Huit sons, masters PCM 24 bits, recette et PCM 16 bits pour le téléphone |
| `python tools/audio/render.py` | Interprétation, pistes de travail, MIDI à 960 divisions par noire, WAV 24 bits, comparaison 160/192 et quatre flux dans mobile/art/hand |
| `python tools/audio/render.py --mix` | Nouveau mix à partir des pistes .npy existantes, après un simple changement de gains |
| `python tools/audio/review.py` | Démonstrations, mesures, vérifications de somme et de notes, préécoutes de chaque preset |
| `python tools/audio/check.py` | Tests du sampler, des synthés et effets, puis du serveur sur un port local temporaire |
| `godot --headless --path mobile --import` | Import de la version Android avec Godot 4.7.2 |
| `godot --headless --path mobile -s tests/share_decode.gd` | Dix lectures intégrales de chacun des quatre flux importés |
| `python tools/audio/bus_test.py` | Enregistrement et comparaison de la sortie réelle du mélangeur Godot sur Linux |
| `python tools/audio/listen.py` | Démonstration de 45 secondes enregistrée sur le bus de sortie Godot après import, dans masters/Godot.wav |
| `python tools/audio/takes.py` | Liste des prises réellement jouées par piste, crêtes et corrélations |
| `bash android/test-apk.sh /chemin/absolu/MiiPlaza-2.1.11.apk` | Parcours sur les données du paquet signé, avec un écran GL ou Xvfb |

Les commandes facultatives `python tools/audio/compose.py` et `python tools/audio/patches.py` **remplacent** respectivement la partition et les presets par les versions écrites dans les générateurs. Sauvegarder les éditions manuelles avant de les lancer. Le rendu ordinaire ne les appelle jamais. Le calcul du niveau utilise la pondération K de [l’Atelier](../../audio/like-you/render.py). L’éventuel numéro de série du conteneur Vorbis ne sert pas au contrôle de reproductibilité. Comparer les PCM décodés.

## Vérifier la justesse et le rythme

Le catalogue conserve les prises originales. `intonation.py` recherche un début de note soutenu et garde jusqu’à 4 ms d’amorce pour les attaques. Il mesure les cinq premiers partiels sur trois fenêtres à partir de la fréquence théorique de la zone. La médiane donne une correction en cents, appliquée pendant la transposition du sampler. Les percussions gardent leur hauteur. Les cordes restent disponibles dans le catalogue pour d’autres projets. La partition du partage ne les utilise plus. Le rendu de démonstration de chaque preset est indépendant de la musique livrée dans l’APK.

`tuning_test.py` rejoue les gestes de la partition à travers le rack de production, aux vélocités et aux durées écrites. Pour chaque note, il chronomètre la première tranche de 2 ms qui atteint 20 % du niveau efficace maximal, puis estime la hauteur du partiel dominant en mono. Les notes volontairement glissées restent hors des statistiques. Le témoin sans correction utilise les points de départ de la version 2.1.10 sur la nouvelle partition.

`listen.py` enregistre le mix Godot et recherche neuf extraits de la capture dans les masters. Les offsets doivent rester constants entre deux changements de tempo. Le test vérifie les silences numériques de 48 trames ou plus dans le signal décodé en comparant également le contexte stéréo qui les précède.

## Lire les sources

- Une cellule de `chords` couvre quatre temps, une virgule sépare deux demi-mesures. Dans `tracks`, les temps commencent à zéro. `beat`, `duration_beats`, `velocity`, `note`, `pan`, `level` et `strum_ms` décrivent le geste. `id` choisit le timbre. `reading` remplace seulement les champs indiqués à 96 BPM. Les marqueurs MIDI donnent les changements de timbre. Les sensations de jeu et les effets complets restent dans le JSON.
- `mix` indique le gain par piste en dB. `wet` donne les fractions de pièce et de hall. Chaque piste a son retour indépendant. Trois passages utilisent un recouvrement de 4,5 s ou une boucle complète pour un délai plus long. Le passage central est retenu. Les traitements ont lieu en flottant. Le bruit triangulaire est ajouté à la dernière conversion PCM.
- Chaque zone documente le fichier natif, la racine, les bornes MIDI, la plage de vélocité, la séquence réelle et la plage de tirage SFZ. Les paramètres `fine`, `gain`, `pan`, `start`, `end`, `loop`, `attack`, `release`, `cutoff`, `choke` et `off_by` sont respectivement en cents, dB, position de −1 à 1, trames natives, secondes, Hz et groupes. Une boucle explicite utilise un fondu de 512 trames au maximum. Le tirage des variantes devient une rotation déterministe. Seules les couches existantes se fondent, sur une marge de 13 unités de vélocité. Les groupes d’étouffement du séquenceur se règlent avec `group` et `off_by` dans le preset ou l’événement. Les banques retenues n’imposent aucun groupe SFZ.
- `presets.json` versionne les unités, bornes et valeurs usuelles dans `schema` et `parameters`. Les valeurs propres à chaque timbre figurent dans `patches`. Les trois enveloppes contiennent attaque, déclin, maintien, relâchement et courbe. Chaque LFO accepte sine, triangle, square, saw ou random interpolé. Une durée `sync` positive en temps remplace la fréquence libre. Une route comme `["lfo1","pitch",0.06,1]` ajoute du vibrato. Les sources sont amp, tone, pitch, velocity, key, random et lfo1 à lfo3. Les destinations sont amp, pitch en demi-tons, cutoff en octaves, pan, index FM, morph et noise. Le panneau accepte 48 routes.
- Le soustractif utilise trois oscillateurs, des tables limitées en harmoniques et un suréchantillonnage ×2 lors d’une synchronisation. Les paramètres `mode` et `priority` acceptent poly, mono ou legato et oldest, low ou high pour la voix sacrifiée. Le remplacement dure 9 ms. La FM évalue les quatre opérateurs de 4 vers 1 avec matrice triangulaire, fréquence fixe ou ratio et feedback borné. La flûte et la nappe interpolent les tables originales. Le moteur physique propose une corde à retard amortie et un banc modal. Le paramètre de résonance des filtres est borné. Les réponses modulées interpolent une grille logarithmique.
- `dsp.effects` exécute les blocs dans l’ordre, avec `enabled` et `mix`. L’entrée optionnelle `side` de duck reçoit le signal de commande. Pour les sources, consulter le [manifeste](manifest.json), les [preuves de licence](proofs) et le [bilan de recette](../../docs/2.1.10/README.md).

## Comparaison optionnelle sur Android

Avec ADB, un émulateur de test sélectionné explicitement par `ANDROID_SERIAL`, `ANDROID_HOME`, la plateforme 36 et les Build Tools 36.1.0, exécuter `bash tools/audio/codec.sh`, puis `python tools/audio/codec_report.py`. Le programme autonome compare les quatre premières secondes de chaque encodage par MediaCodec. Il demande uniquement un dossier temporaire dans l’émulateur. Il ne fait pas partie de l’application. Les mesures de ce décodeur ne décrivent ni la latence du haut-parleur ni le coût du lecteur Vorbis de Godot.
