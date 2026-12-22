# Chassé-croisé / Interface

Thème original de Mii Plaza, projet `chasse-croise`, intégré à la version Android 3.0.6. Dans **Réglages → Musique et sons → Musiques de Mii Plaza**, alterne entre **Accueil** et **Réglages** pour suivre la même phrase avec deux orchestrations. Le moteur Android utilise les [deux Vorbis](../../../mobile/art/chasse) ou les [cinq banques rétro](../retro.md).

## Écouter et modifier

Le [guide de partition](partition.md) décrit les six mouvements. [compose.py](compose.py) contient la grille, les lignes individuelles et les contrôles d’écriture. La [partition commune](score.json) et son [MIDI multipiste](score.mid) comptent 48 mesures en 4/4 à 115,2 BPM, autour de mi bémol majeur. Le MIDI est une partition de travail. Les timbres, gestes et retours du rendu dépendent du moteur de production.

L’horloge de référence est entière. Une noire dure 25 000 trames stéréo, une mesure 100 000 et un cycle 4 800 000 à 48 kHz. La graine 271828 et l’ordre des quatorze pistes fixent les variantes. Pour changer les notes, éditer les phrases de `compose.py` puis lancer explicitement `python3 -B tools/audio/chasse/compose.py`. Cette opération régénère **uniquement** le MIDI et le JSON de ce projet. La reconstruction vérifie leur cohérence et s’arrête en cas de divergence. Elle ne modifie aucun fichier d’écriture musicale.

Depuis la racine du dépôt, installer Python 3.12, curl, 7-Zip sous la commande `7za`, OpenJDK 17, FFmpeg et FFprobe avec libvorbis et libmp3lame. Les versions utilisées sont 3.12.14, 17.0.21, 7.1.5 pour FFmpeg et les versions de [requirements.txt](../requirements.txt). Prévoir 2 Gio de cache local. Garder ce dossier hors de `mobile` et du dépôt.

```sh
python3 -m venv "$HOME/.venvs/plaza"
source "$HOME/.venvs/plaza/bin/activate"
python -m pip install -r tools/audio/requirements.txt
export PLAZA_BANK="$HOME/.cache/plaza-instruments"
export OPENBLAS_NUM_THREADS=1
python3 -B tools/audio/chasse/rebuild.py
```

La première exécution acquiert les seules prises absentes. Une fois les dépendances et la banque installées, la commande unique de reconstruction hors ligne est la suivante.

```sh
python3 -B tools/audio/chasse/rebuild.py --offline
```

L’ancien point d’entrée `tools/audio/render_home.py` appelle la même procédure. `PLAZA_WORKERS=1` limite le parallélisme. Aucune commande ne demande de clé Android. La signature de l’APK est une étape séparée.

| Objectif | Commande depuis la racine |
|---|---|
| Acquérir les échantillons et indexer la banque commune | `python3 -B tools/audio/bank.py --chasse` |
| Vérifier le MIDI, la grille et les voix sans réécriture | `python3 -B tools/audio/chasse/compose.py --check` |
| Refaire deux pistes d’une session existante | `python3 -B tools/audio/chasse/perform.py violin viola` |
| Analyser les hauteurs jouées | `python3 -B tools/audio/chasse/tuning.py` |
| Refaire les bus depuis les prises | `python3 -B tools/audio/chasse/mix.py` |
| Comparer les trois encodages et copier celui retenu | `python3 -B tools/audio/chasse/encode.py` |
| Tester les boutons et produire une simulation mono 280 Hz–6,5 kHz | `python3 -B tools/audio/chasse/controls.py` |
| Comparer le temps CPU et les niveaux des autres thèmes | `python3 -B tools/audio/chasse/cost.py` |
| Tester le lecteur de paquets Android face à FFprobe | `python3 -B tools/audio/chasse/packets.py` |
| Contrôler dix tours, les transitions et créer les démos | `python3 -B tools/audio/chasse/review.py` |
| Réorchestrer seulement l’accueil rétro | `python3 -B tools/audio/retro.py --home-only` |
| Mesurer les cinq profils et générer le comparatif | `bash tools/audio/retro.sh ../ecoute --measure` |
| Assembler les WAV, MP3 et pistes FLAC | `python3 -B tools/audio/chasse/deliver.py ../ecoute` |
| Créer le lecteur interactif autonome | `python3 -B tools/audio/chasse/listen.py ../ecoute/Ecoute.html` |
| Essayer les instruments et les six rendus | `python3 -B tools/audio/studio.py` |
| Vérifier la banque et le serveur HTTP | `python3 -B tools/audio/check.py` |

Dans [le studio local](http://127.0.0.1:8750/), sélectionner **Chassé-croisé / Interface**. Choisir un instrument et jouer une note au clavier, puis désactiver Solo pour l’entendre sur quatre secondes du mix et de la mesure choisis. La note d’essai s’ajoute à l’extrait, y compris si on essaie un soliste sur le socle des Réglages. Le bouton **Écouter 100 s** lit le vrai master ou la famille choisie à son niveau normal. Les modifications du studio restent locales au navigateur. Pour les intégrer à la partition, reporter les paramètres voulus du JSON exporté dans [patches.json](patches.json) et refaire la prise.

## Bibliothèque commune

Les variantes `cc.*` héritent par identifiant de la version 1 du [catalogue](../presets.json). Elles sont résolues en mémoire, sans modifier les presets du Partage. La banque de base contient 395 zones pour 391 enregistrements. Les prises déjà acquises ont été contrôlées par empreinte. Les sources CC0 de FreePats et VSCO sont décrites dans le [manifeste partagé](../manifest.json). Les [preuves de licence](../proofs) sont vérifiées avant usage.

Les 72 WAV supplémentaires viennent de VSCO 2 Community Edition, Raw WAV 1.1.0, révision `440300901dfe9275fd84e0b7763af1f8443ae62e`, sous CC0. Les auteurs et les empreintes des fichiers, leurs URL précises, leurs notes racines et les formats sont dans le [manifeste additionnel](manifest.json). Il comprend 15 clarinettes 16 bits, 20 altos pincés, 10 altos à l’archet et 27 violoncelles pincés 24 bits. Toutes ces prises sont stéréo à 44,1 kHz. Les originaux restent intacts dans le même cache. La préparation à 48 kHz utilise un rééchantillonnage polyphasé. L’index consolidé contient 467 zones et 463 enregistrements. Les visuels, logiciels et extraits musicaux de référence sont exclus.

Le répertoire `$PLAZA_BANK/chasse-croise` contient les prises 32 bits flottantes NPZ, les noms des échantillons réellement joués par instrument, les six WAV stéréo 24 bits et les mesures JSON. `zones-interface.json` associe à chaque prise sa racine, son étendue, les vélocités, la prise alternée, les bornes, la boucle, le décalage d’attaque, la correction en cents et le contrôle de la source. Une boucle [0, 0] désigne une lecture simple. Les alertes sur les sources décrivent le signal d’origine avant correction. Les décisions par instrument restent dans le preset dérivé. Les pistes FLAC livrées sont à aligner sur zéro, sans normalisation.

| Famille | Presets et rôle |
|---|---|
| B | `cc.bass` hérite de Basse Feutre, basse électrique aux doigts avec renfort sinusoïdal discret. |
| P | `cc.kick`, `cc.brush`, `cc.shaker`, `cc.rim`, `cc.skin` reprennent Grosse Caisse, Bois Tactile et les prises de percussion. Trois gestes de bruit filtré composent le Balai de poche. |
| H | `cc.pad` dérive de Nappe Lecture. Nuage de feutre emploie deux triangles à ±3 cents et un sinus centré, attaque de 188 ms et relâchement de 360 ms, raccourcis sur les demi-mesures. |
| M | `cc.keys` et `cc.ep` héritent de Piano Velours. Bouton de nacre combine une attaque de 6 ms et une FM douce à 2:1. `cc.clarinet` associe clarinette, souffle et tables d’ondes. `cc.pizz`, `cc.alto`, `cc.cello`, `cc.legato` et `cc.bow` dérivent des cordes courtes et à l’archet. `cc.mallet` est le résonateur modal Galet. |

Le maillet est réservé à M. Chaque groupe conserve son effet dans [mix.json](mix.json). Le bas de la basse reste centré. La compression de M est indépendante de B et les queues de pièce sont réinjectées dans leur propre groupe au début du cycle. Deux durées d’historique, trois et quatre secondes, doivent reproduire la première seconde avec un écart inférieur à 0,000002. Un dithering triangulaire indépendant est appliqué à la conversion PCM finale. Seul M varie au changement de page.

## Lecture sur Android

La [session Rust](../../../native/src/session.rs) publie `home_reduced` selon la route propriétaire. Les confirmations temporaires conservent cette route. Le [routeur](../../../android/src/main/java/fr/corbetq/plaza/MusicRouting.kt) l’applique seulement au thème intégré. Une piste personnelle reste entière. Les états du Cinéma, de l’Atelier et du Partage restent prioritaires selon leurs préférences. L’import et le rétablissement du morceau restent dans la file de travail de l’application. La mise à jour visuelle de Musique et sons teste `id=settings.sound`.

| Contexte | Traitement |
|---|---|
| Accueil, bibliothèque et pages générales | B + P + H + M. Changer de page entre ces écrans conserve le lecteur. |
| `settings`, onglets son et graphismes compris, `diag`, `share.backup`, `share.restore`, `share.inspect`, `share.update`, `help` et `help.*` | B + P + H. Les utilitaires de sauvegarde appartiennent aux Réglages. |
| `share_music` 1 à 3, `editor_layer` 1 à 9 activés | Partition spécialisée. Le paramétrage d’un partage garde De main en main. |
| `film_audio`, musique personnelle, perte de focus ou silence | La source dédiée, la priorité et les pauses sont arbitrées avant toute décision d’orchestration. |

[Audio.kt](../../../android/src/main/java/fr/corbetq/plaza/Audio.kt) décode deux flux Vorbis en tâche de fond. Les anneaux stéréo PCM16 de deux secondes représentent 768 000 octets au total. Le groupe muet avance. Le démarrage attend 12 blocs prêts, soit 120 ms de contenu, sans attendre sur le fil de l’interface. Les pages Ogg sont vérifiées par [HomePackets](../../../android/src/main/java/fr/corbetq/plaza/HomePackets.java), limité aux deux ressources de production. Une reprise en milieu de cycle réutilise le dernier paquet de la page précédente pour amorcer le recouvrement Vorbis. Le codec est réutilisé après vidage. Les décodeurs préchargent le début du tour suivant.

[HomeMix](../../../android/src/main/java/fr/corbetq/plaza/HomeMix.java) est commun à l’APK et à la démo JVM. Les gains sont appliqués par trame. L’entrée en Réglages dure 25 000 trames, soit 520,83 ms. Le retour dure 37 500 trames, soit 781,25 ms, à partir de la prochaine croche si M était entièrement muet. Toute inversion repart du gain instantané. Le lecteur rétro travaille par blocs de 480 trames. Le retour à la HD laisse le profil courant jouer le temps d’amorcer les deux flux.

## Recette reproductible

```sh
cargo test --locked --manifest-path native/Cargo.toml
bash android/build.sh
bash android/test-apk.sh
```

Le script de construction lance les tests JVM. La vérification contrôle les trois architectures, le rendu GLES, les ressources et le stockage sans compression ZIP des flux. Pour une sonde facultative sur un émulateur de test déjà démarré, sélectionner son numéro ADB et utiliser le SDK et les outils de compilation indiqués dans le dépôt.

```sh
export ANDROID_SERIAL=emulator-5570
EDGES_ONLY=1 bash tools/audio/chasse/android-probe.sh ../mesures/raccord
bash tools/audio/chasse/edge-review.sh ../mesures/raccord ../mesures/Raccord-Android.wav
bash tools/audio/chasse/android-probe.sh ../mesures/complet
python3 -B tools/audio/chasse/review.py --android ../mesures/complet
```

Le mode court compare les 62 667 dernières et premières trames de chaque flux. Le mode complet lit la piste entière et vérifie le retour à l’identique après repositionnement. Les fichiers `demo-android.wav`, `demo-android.mp3`, `wrap-android.wav` et `wrap-android.mp3` obtenus avec `--android` emploient les PCM Android dans le mélangeur Java sur ordinateur. Le comparateur vérifie chaque échantillon de chaque flux face à FFmpeg avec un plafond de deux unités PCM16. Une captation de la sortie du téléphone demande un essai séparé.

La [démo de 50 secondes](HomeReview.java) passe de l’accueil à la bibliothèque à 12 s, aux Réglages à 18 s, à Graphismes à 32 s et au thème complet à 38 s. Dans l’extrait de 10 s, la boucle revient à zéro à 5 s, en plein fondu d’entrée. Le lecteur HTML autonome est une simulation Web Audio permettant de choisir les écrans et de suivre les accords. Il ne contient aucun enregistrement personnel.
