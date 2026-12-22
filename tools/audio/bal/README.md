# Le Bal des voisins · Place HD

[Écouter le bal en 2 min 24](ecoutes/Bal-des-voisins.mp3) · [Test à l’aveugle de 32 s](ecoutes/Quatre-places.mp3) · [Partition](partition.md) · [Instruments en solo](instruments.md) · [Intégration Android](routage.md)

Dans **Ma Plaza → Place**, choisir le son intégré et un style HD. Un sifflet frappe deux petits coups et se suspend sur un fa. Dès le premier voisin, le tuba lui donne un appui grave. Puis les instruments se passent la question. À 500, tout l’orchestre s’écarte à la mesure 33 pour qu’on puisse la siffler à nouveau.

La partition commune en fa majeur compte 48 mesures à 120 BPM. Le [MIDI multipiste](score.mid) ouvre la version P7A. Les dix orchestrations sont dans [score.json](score.json). Pour modifier les notes, commencer par [compose.py](compose.py). Pour changer les timbres ou la balance, voir [presets.json](presets.json) et [mix.json](mix.json).

## Repères d’écoute

La démo démarre à la mesure 33 avec la résonance du tour précédent. Les voix arrivent au fil d’une seule lecture du moteur Android. Chaque extrait ci-dessous reprend les mêmes mesures 9 à 24 sur 32 s, à −22,3 LUFS après décodage MP3. Les niveaux du tableau sont ceux des boucles intégrales avant volume utilisateur.

| Démo | Population | Écouter | Ce qui change | LUFS | dBTP |
|---|---|---|---|---:|---:|
| 0:00 | 0 | [P0](ecoutes/P0.mp3) | Sifflet et grelot très espacé | −22,8 | −12,1 |
| 0:08 | 1–5 | [P1](ecoutes/P1.mp3) | Réponse du tuba | −22,2 | −10,5 |
| 0:16 | 6–15 | [P2](ecoutes/P2.mp3) | Accordéon à contretemps, puis chant lié | −21,6 | −7,9 |
| 0:24 | 16–30 | [P3](ecoutes/P3.mp3) | Clarinette et basson se répondent | −21,3 | −8,3 |
| 0:32 | 31–50 | [P4](ecoutes/P4.mp3) | Appels de cuivres en fin de phrase | −21,0 | −7,5 |
| 0:40 | 51–100 | [P5](ecoutes/P5.mp3) | Harmonies et retours du grelot | −20,8 | −7,3 |
| 0:48 | 101–250 | [P6A](ecoutes/P6A.mp3) · [P6B](ecoutes/P6B.mp3) | Solo de basson ou de clarinette | −20,6 | −7,1 / −7,0 |
| 0:56 | 251–500 | [P7A](ecoutes/P7A.mp3) · [P7B](ecoutes/P7B.mp3) | Relais rapides et fanfare | −20,5 | −4,4 / −5,2 |

À **1:35,5**, le dernier temps de la mesure 32 est libre. Le sifflet reprend à **1:36** et la fanfare rentre à **1:40,25**. Comparer les deux cadences des mesures 41 à 48 [en A](ecoutes/P7A-final.mp3) et [en B](ecoutes/P7B-final.mp3). La démo revient à 40 voisins à 2:08, à 2 voisins à 2:12 et à vide à 2:16.

<details>
<summary>Réponses du test à l’aveugle, quatre passages de huit secondes</summary>

Dans l’ordre, 16, 0, 500 et 1 Mii. Chercher les deux la détachés puis le fa tenu. Les cuivres de la troisième phrase accentuent les appels. La dernière garde uniquement le dialogue entre aigu et grave.

</details>

## Simulateur

Lancer `python3 -B tools/audio/studio.py`, puis ouvrir [la place locale](http://127.0.0.1:8750/bal). Choisir un nombre avant **Lecture** pour entendre directement la bonne version. Déplacer ensuite le curseur. Les compteurs indiquent la mesure, le temps, le tour, la variante, le palier demandé et celui qui joue. Les indicateurs suivent les notes actives, hors queues de salle. Aucun accès aux sauvegardes. Le [worklet](bal.js) lit la banque embarquée et reproduit le séquenceur à 48 kHz. Les mesures de référence viennent de la classe Java du téléphone.

Pour obtenir un HTML autonome avec l’audio intégré, lancer `python3 -B tools/audio/bal/portable.py Bal.html`. Un navigateur avec AudioWorklet et un contexte sécurisé ou localhost sont nécessaires. Le [studio](../studio.py) permet aussi d’auditionner les instruments et les dix masters après rendu.

## Horloge et population

La [liste du quartier](../../../native/src/create/life.rs) est calculée lors de la construction de la vue. La population ignore les figurants de démonstration, la corbeille et les autres quartiers. Elle inclut les invités selon les règles de la place. Le moteur ne recompte aucune silhouette à l’écran. [MusicRouting](../../../android/src/main/java/fr/corbetq/plaza/MusicRouting.kt) réserve la partition à la place HD au premier plan. La piste personnelle, le mode muet, les styles rétro, les préécoutes et les écrans spécialisés conservent leurs priorités.

[PlazaDance](../../../android/src/main/java/fr/corbetq/plaza/PlazaDance.java) lit [neighbors.bin](../../../android/src/main/res/raw/neighbors.bin) sur le fil audio. La banque BAL1 regroupe 100 prises PCM 16 bits et 1 020 événements distincts. Un masque de dix bits associe chaque note à ses versions. Le fondu agit sur un seul exemplaire de chaque note commune et son envoi de salle. Quatre délais amortis partagent une décroissance de 0,94 s. Le tuba reste au centre. Les 3 982 300 octets de prises en mémoire évitent de décoder dix boucles stéréo qui occuperaient environ 176 Mio en PCM 16 bits. Aucune synthèse de vent à effectuer sur le téléphone.

La première population connue joue directement. Une valeur négative signifie chargement. Les changements suivants se regroupent sur 350 ms de stabilité, avec un maximum de 1 s avant quantification. Le dernier choix entre au groupe suivant de deux mesures, ou dès la prochaine mesure pour P0 vers P1. La courbe en S dure 36 000 trames, soit un temps et demi. Pendant ce fondu, une nouvelle demande prépare le groupe suivant. Un retour à la cible courante annule cette demande. P6 et P7 alternent selon la parité du tour.

Pour modifier les bornes, éditer les huit entiers croissants de `thresholds` dans [mix.json](mix.json) en conservant zéro en premier. Reconstruire la banque, adapter les effectifs de démonstration et les tests de frontière, puis recompiler Android. Le simulateur lit les bornes de la même banque.

## Reconstruction hors connexion

Dépendances utilisées en production, Python 3.12 avec [requirements.txt](../requirements.txt), JDK 17, Node.js et FFmpeg 7.1 avec libmp3lame. Depuis la racine, installer les dépendances une fois puis exécuter le script de reconstruction.

```sh
python3 -m pip install -r tools/audio/requirements.txt
export PLAZA_BANK="$HOME/.cache/plaza-instruments"
bash tools/audio/bal/rebuild.sh
```

Le script écrit les MIDI, les dix masters et les 53 pistes séparées FLAC stéréo 24 bits à 48 kHz dans `$PLAZA_BANK/plaza.le_bal_des_voisins`, hors APK. Il met à jour les ressources de jeu, les aperçus et les MP3 du dépôt. Chaque piste dure 4 608 000 trames par canal, silences et part de salle compris. Les signaux sont imprimés après un ou deux tours de chauffe selon la variante. Pour réimprimer depuis les sons déjà embarqués, utiliser `python3 -B tools/audio/bal/build.py --use-bank --stems`. La reconstruction ne demande aucun échantillon tiers.

## Contrôles de la 3.0.7

- [Mesures](measurements.json) de [review.py](review.py) sur poste Linux. Les trois tours de chaque palier reproduisent les FLAC à moins de 0,000001 de pleine échelle, avec A → B → A en P6 et P7. Le plus grand saut au raccord vaut 0,000254. Les sommes des pistes isolées reproduisent les masters à moins de 0,00001. Le plus grand écart entre paliers voisins est de 0,6 LU. La démo complète atteint −21,1 LUFS et −4,4 dBTP, puis −21,3 LUFS et −4,7 dBTP en MP3.
- Écoutes intégrales des 24 tours en réductions mono. Aucun raccord gênant entendu. Dans ce format, l’accordéon et les cuivres de P4 fusionnent parfois sur les premières notes. Les appels en fin de phrase les distinguent mieux. Le tuba peut couvrir le grelot. La mélodie passe au premier plan dans les silences. Une simulation mono filtrée de 250 Hz à 6 kHz complète les mesures.
- La JVM de production a calculé 288 s de P7 en 1,035 s cumulée dans le mixeur. Le 99e centile des blocs de 10 ms reste sous 0,18 ms sur les huit essais. Des pauses de l’hôte en compilation simultanée atteignent 61,4 ms. Ces mesures en temps mural excluent les écritures et ne prédisent ni l’autonomie ni la latence Android.
- L’APK signé passe de 92 253 736 à 95 800 928 octets. La banque compressée en occupe 3 537 365. Les masters, fichiers de production et musiques personnelles restent hors de l’installation. Le projet Android actuel utilise Rust et Android natif. Aucun import Godot ne fait partie de ce paquet.
- [Tests du séquenceur](../../../android/src/test/java/fr/corbetq/plaza/PlazaDanceTest.kt) et [du routage](../../../android/src/test/java/fr/corbetq/plaza/MusicRoutingTest.kt) pour les seuils dans les deux sens, le chargement, les rafales, les interruptions, la coupure de la mesure 32 et la reprise de boucle. À 37,2 s, le passage de 15 à 16 déclenche le basson à 40 s. Lancer `bash android/build.sh`, puis `bash android/test-apk.sh` avec le SDK et le NDK du projet. Le scénario de mise à jour Android [smoke.py](../../../android/smoke.py) vérifie aussi le curseur à 500 Mii.
- Essais physiques à prévoir sur téléphone et au casque stéréo pour les interruptions réelles, la réserve de volume avec les effets d’interface, la batterie et les haut-parleurs. Le fichier à l’aveugle permet un test utilisateur indépendant.
