# De main en main

**Mii Plaza 2.1.10 · Godot 4.7.2 · Android · 48 kHz**

[Écouter le parcours de 45 secondes](https://raw.githubusercontent.com/CorbetQ/Godot-Mii-3.5.2/v2.1.10/docs/2.1.10/Demo.ogg) · [Navigation rapide de 12 secondes](https://raw.githubusercontent.com/CorbetQ/Godot-Mii-3.5.2/v2.1.10/docs/2.1.10/Rapide.ogg) · [Reconstruction et clavier local](../../tools/audio/README.md)

La basse pose une question en trois notes. Une guitare en nylon lui répond depuis la droite. À l’apparition du QR, la percussion disparaît et la même phrase continue à un tempo plus lent. On peut revenir en arrière sans revenir au début du morceau.

## Parcours d’écoute

| Instant | Écran | Repère sonore |
|---|---|---|
| 0 s | Choix | Basse aux doigts, grosse caisse, shaker, clap et accents de bois |
| 7,5 s | Réglages | La flûte entre à gauche. La guitare répond à droite |
| 15 s | QR | Début de la mesure 9. Passage à 96 BPM avec davantage d’espace entre les notes |
| 25 s | Retour aux réglages | Mesure 13. Le piano et la guitare passent de sol majeur à sol mineur |
| 32,5 s | Choix | Le thème se réduit de nouveau à sa section rythmique |
| 37,5 s | Notice | Retour au tempo de lecture et aux cordes tenues |

Ces deux démos sont montées hors ligne à partir des flux Vorbis décodés et des effets PCM de l’application. Les instants indiquent les demandes de changement. La [capture indépendante du mélangeur Godot](mesures/sortie.txt) sert au contrôle du lecteur embarqué.

[Écouter le même parcours enregistré dans Godot](Godot.ogg). Le moteur a joué les deux lecteurs et les cinq effets de navigation pendant 45 secondes. La prise atteint −22,70 LUFS et −4,33 dBTP, sans trame abandonnée par la capture. Les changements suivent les tampons du pilote de test. [Chronologie mesurée](mesures/lecture.txt)

## Une partition, trois arrangements

| Mix complet | Tempo | Durée | LUFS intégrés | Crête vraie | LUFS mono |
|---|---:|---:|---:|---:|---:|
| [A · Choix](A.ogg) | 128 | 60 s | −21,97 | −6,26 dBTP | −21,97 |
| [B · Préparation](B.ogg) | 128 | 60 s | −19,96 | −3,23 dBTP | −20,05 |
| [C · Lecture](C.ogg) | 96 | 80 s | −22,98 | −8,86 dBTP | −23,17 |

Mesures des flux de l’application après décodage, avant le réglage de volume. La réduction mono est la moyenne des deux canaux recopiée en stéréo. Les masters PCM 24 bits mesurent respectivement −22, −20 et −23 LUFS. La crête vraie est estimée par suréchantillonnage ×4. Les fichiers d’écoute ci-dessus sont un encodage séparé des masters.

La [partition éditable](../../tools/audio/score.json) tient en 32 mesures à quatre temps en ré majeur. Les huit premières mesures installent le dialogue. Le piano et la guitare prennent ensuite la main, puis la flûte s’étire sur la partie en si mineur. La question revient à la mesure 25. Les 658 notes tonales sont communes aux deux tempos. Le placement et la durée changent. La basse devient plus liée, les cordes passent du pizzicato à l’archet et les accords de guitare se déploient en arpèges.

Chaque piste est rendue sur trois cycles avec ses propres effets. Le cycle central garde les queues de réverbération du cycle précédent. Le hall de lecture a une décroissance de 2,8 s, un prédélai de 32 ms et un retour filtré entre 220 Hz et 7 kHz. Les dosages sont de 24,5 % pour la flûte principale, 23 % pour le piano, 14 % pour la guitare d’accompagnement et 1,6 % pour la basse.

## Dans l’application

<img src="musique-nuit.png" width="270" alt="Réglages Son et musique avec deux volumes et deux options de musique adaptative">

Dans **Réglages → Son et musique**, désactiver **Musique du partage** permet de conserver la piste habituelle pendant un échange. L’option est active par défaut sur les sauvegardes antérieures. Le volume de musique reste prioritaire et les effets ont leur propre volume. La musique importée reste locale.

[share_music.gd](../../mobile/scripts/share_music.gd) choisit l’arrangement selon la vue et son sous-état. Un QR réellement affiché, une notice ou un résultat passent en lecture. Un scan, une comparaison de codes ou un transfert en cours restent en préparation. [soundtrack.gd](../../mobile/scripts/soundtrack.gd) arbitre avec l’Atelier, le morceau personnel, le fond de secours et la préécoute vidéo. L’écran ne dépend pas du chargement audio.

- Les trois pistes rapides partagent un lecteur synchronisé. L’ensemble et sa pièce sont coupés en A. L’ouverture commence à la prochaine croche de 11 250 trames et prend 45 000 trames. La fermeture dure 22 500 trames.
- Le lecteur lent est indépendant. La conversion de phase au milieu d’un fondu de 160 ms utilise le compteur des boucles et la position audio corrigée du bloc de lecture anticipée. La file de sortie commune n’est pas soustraite deux fois. À 15 s du mix rapide on retrouve 20 s du lent. À 79 s du lent on retrouve 59,25 s du rapide.
- La batterie se ferme en 80 ms au maximum. La coupure est avancée si une nouvelle attaque approche. Le lecteur devenu inaudible s’arrête. Une nouvelle destination reprend les gains en cours. Les changements de gain sont appliqués par trame de jeu, avec la précision que permettent la cadence et le tampon audio du téléphone.
- Les [huit effets](../../mobile/scripts/share_sfx.gd) couvrent choix du canal, réglage, retour, apparition du QR, ouverture de la notice, réussite, annulation et erreur. Leurs durées sont de 68, 51, 124, 256, 202, 563, 178 et 294 ms. Afficher le code n’indique aucune réussite. Un changement de page de la notice ne rejoue pas le souffle. Après le débranchement des écouteurs, une interaction réactive le son.

## Banque et provenance

Les 103 téléchargements comprennent trois archives FreePats et 100 WAV de VSCO 2 Community Edition. Le [manifeste](../../tools/audio/manifest.json) donne auteurs, dates, révisions, URL, formats, membres autorisés, SHA-256 et dérivés. Les [notices](../../tools/audio/proofs) distinguent les enregistrements CC0 et les autres éléments. L’image CC BY 4.0 de World Percussion est exclue des fichiers extraits et du kit de production. Aucun enregistrement de jeu ni fichier utilisateur n’est utilisé.

| Source | Prises dans la banque | Prises du thème | Résolution native |
|---|---:|---:|---|
| FreePats Spanish Classical Guitar | 48 | 24 | 16 bits, 44,1 kHz |
| FreePats Finger Bass YR | 12 | 8 | 24 bits, 44,1 kHz |
| FreePats World Percussion | 231 | 43 | 16 ou 24 bits, 44,1 ou 48 kHz |
| VSCO 2 CE | 100 | 13 | 16 ou 24 bits, 44,1 kHz |

Les 391 enregistrements alimentent 395 zones. La flûte acoustique et le marimba restent disponibles dans le catalogue. La flûte du thème est synthétique. Le sampler utilise les prises réellement disponibles et les enchaîne par rotation. Le nombre de nuances et de variantes dépend de l’instrument. Les trois définitions SFZ n’ont signalé [aucun opcode inconnu](mesures/ignored.json).

Le contrôle des originaux signale 134 pics proches de la pleine échelle, 112 variations rapides, 20 corrélations stéréo négatives, deux hauteurs à examiner et une longue amorce. Une transitoire de percussion peut déclencher une alerte. Sur les 88 prises retenues, aucune des deux hauteurs signalées n’est utilisée. Quatorze prises atteignent le seuil de pleine échelle pendant deux trames consécutives au maximum. Trois demandent une attention particulière en mono. Le mix le plus affecté perd 0,19 LU en mono. [Prises retenues et analyse](mesures/takes.json)

## Recette audio

- **Séparation des groupes.** Sur les WAV, les deux soustractions A moins batterie et basse, puis B moins A et ensemble, donnent un résidu maximal de 0,000000239. La reconstruction de C à partir des seules parties tonales et de leurs retours donne 0,000000178 au maximum. Le générateur exclut toute la piste de percussion en C. Les faibles résidus correspondent à la réduction finale en PCM.
- **Boucles.** Chaque flux rapide décodé contient 2 880 000 trames par canal. Le lent en contient 3 840 000. Le [test Godot](mesures/decodeur.txt) a parcouru dix boucles de chacun sans écart entre les retours ni fin prématurée. Il a mesuré environ 4,83 Mo de mémoire statique supplémentaire lors du chargement.
- **Transitions.** Les démos de 45 et 12 secondes culminent à −4,33 et −6,24 dBTP, effets inclus. Sur des fenêtres de trois secondes avancées de 100 ms, les écarts maximaux entre deux mesures successives sont de 0,675 et 0,610 LU. La borne conservatrice pour un état stable avec un effet à niveau maximal est −3,09 dBTP. [Mesures et chronologie](mesures/review.json)
- **Mélangeur.** Sur l’hôte Linux avec pilote Dummy, le test de 9,6 s a capturé 454 656 trames, avec zéro perte signalée et aucun trou numérique après le démarrage. Le démarrage mesuré dans le signal est à 86,7 ms. Le processus Godot complet a utilisé 0,845 s de CPU et 89 544 Kio de mémoire résidente maximale, capture comprise. Les rapports signal sur erreur atteignent 135,7 dB pour A et 135,4 dB pour B face aux sommes de référence. Ces chiffres décrivent l’hôte de test.
- **Reproductibilité.** La [reconstruction hors ligne](mesures/reconstruction.txt) dans un deuxième dossier a reproduit les masters des boucles, les démos, les MIDI et les huit effets du téléphone à l’octet près. Les quatre flux Vorbis ont rendu des PCM identiques. Le serveur local a fourni les écoutes brutes, traitées et en contexte. Les tests de la banque, des quatre moteurs, de douze routes simultanées et des 22 types d’effets passent.

Le test de démarrage dans un projet isolé sans les quatre flux a déclenché [un avertissement unique](mesures/absence.txt) avec le chemin du fichier manquant. Le moteur de partage est resté arrêté. La banque est chargée à la première entrée dans Partage. Un retour immédiat pendant le chargement collecte les requêtes sans lancer la musique.

## Comparaison Android et poids

Sur un émulateur x86-64 Android 11 sans accélération matérielle, MediaCodec a décodé les quatre premières secondes des huit fichiers. Le rapport signal sur erreur compare 192 000 trames à chaque master. Les huit décalages mesurés sont nuls. Une valeur élevée traduit un écart numérique plus faible.

| Piste | 160 kbit/s | 192 kbit/s retenu | Taille retenue |
|---|---:|---:|---:|
| Percussions | 28,53 dB | 29,78 dB | 1 027 034 octets |
| Basse | 29,28 dB | 31,16 dB | 290 155 octets |
| Ensemble | 32,98 dB | 34,71 dB | 979 605 octets |
| Lecture | 28,36 dB | 30,32 dB | 1 408 768 octets |

Les quatre fichiers passent de 3 142 346 à 3 705 562 octets. L’amélioration mesurée justifie les 563 216 octets supplémentaires. Le contrôle intégral sur ordinateur donne également un meilleur résultat à 192 kbit/s pour les quatre pistes. [Mesures Android](mesures/comparison.json) · [Mesures intégrales](mesures/meters.json) · [Journal du décodeur Android](mesures/codec.txt)

Après les huit écritures PCM, la première sonde autonome a signalé un problème de libération d’un verrou natif à sa fermeture. La sonde a reçu une fin explicite. Une seconde exécution sur les deux basses a terminé normalement et produit les mêmes échantillons. Cette sonde utilise le décodeur système pour le contrôle qualité. Le lecteur de l’application utilise Godot.

L’APK signé mesure **171 049 500 octets**, soit **3 697 342 octets supplémentaires** par rapport à la 2.1.9. Les douze flux importés et leurs fichiers de correspondance occupent 3 675 965 octets compressés dans le paquet. [L’inspection du paquet](mesures/paquet.txt) n’y trouve ni MP3, ni piste personnelle, ni banque native, ni master, ni script de production. Aucun changement de format QR, de protocole de transfert ou de document exporté.

## Vérifications et limites

**32 suites Godot et 32 tests Kotlin réussis.** [Résultats de l’APK final](mesures/tests.txt). Une première exécution pendant les mesures en émulation avait échoué au contrôle de chargement des 12 personnages immobiles de la place. La relance puis le test du paquet final passent sans changer ce contrôle. La version finale collecte également les quatre requêtes de chargement audio à la sortie. Le journal de fin ne signale plus de référence en attente. L’avertissement de synchronisation verticale du pilote graphique logiciel reste présent.

L’import, les tests du moteur, la compilation signée et les essais sur les données extraites de l’APK sont exécutés localement. Les [tests du partage](../../mobile/tests/share_music.gd) couvrent les six directions, le dernier temps, l’entrée directe, les demandes répétées, les changements rapides, le retour, le silence et les notifications simulées. Les parcours existants exercent aussi le partage local, les animations, les fiches et le modèle 3D. Le scénario du PDF reproduit la suspension et la reprise de l’application. Les essais Kotlin couvrent notamment les formats et les échanges.

L’écoute des deux démos a été faite par extraits en mono à 24 kHz. Un essai supplémentaire a filtré les onze premières secondes entre 210 Hz et 9,5 kHz. La basse reste identifiable. Le passage au QR retire les impacts et laisse les notes plus espacées.

**À contrôler sur téléphone.** L’émulateur a permis le test de codec, mais ses services système ne permettaient pas de lancer l’application complète de façon fiable. Aucun essai physique sur Galaxy S25 FE, casque, haut-parleur ou deux téléphones en Wi-Fi. Il reste à mesurer la latence acoustique, le CPU, la mémoire et les éventuelles coupures sur appareil, à ouvrir un vrai PDF externe, à débrancher les écouteurs en lecture et à vérifier le verrouillage. Une écoute à l’aveugle par une autre personne reste à faire.
