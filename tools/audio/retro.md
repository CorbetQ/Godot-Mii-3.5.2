# Chassé-croisé sur les cinq profils rétro

Le [conducteur](chasse/score.json) est commun aux deux orchestrations acoustiques et aux cinq arrangements rétro. Le [compilateur](retro.py) conserve les 4 800 000 trames, la position des accords et les vélocités. Il choisit le soliste indiqué par chaque événement et confie les contrechants aux canaux encore disponibles. La banque sélectionnée suit la même horloge de 48 kHz que la version HD.

## Écouter et reconstruire

Depuis la racine du dépôt, avec les dépendances de [requirements.txt](requirements.txt), le JDK 17 et FFmpeg incluant libmp3lame, les commandes suivantes fonctionnent hors ligne.

```sh
python3 -B tools/audio/retro.py --home-only
bash tools/audio/retro.sh ../ecoute --measure
```

La première commande lit la partition d’interface existante et remplace uniquement ses parties dans les cinq ressources Android. Elle réutilise les notes et les formes d’onde des autres morceaux déjà compilés. Pour reconstruire toutes les banques à partir des sources, y compris les morceaux historiques, retirer `--home-only`. L’option `--out DOSSIER` permet d’écrire des copies. Les deux méthodes donnent ici cinq fichiers identiques octet pour octet.

La deuxième commande produit trois MP3. **retro-chasse.mp3** enchaîne 16 secondes par console dans l’ordre NES, Super NES, Game Boy, Virtual Boy, Nintendo 64. Chaque extrait commence en orchestration complète, ouvre les Réglages à 5 s et les quitte à 10 s. Le [lecteur Java](../../android/src/main/java/fr/corbetq/plaza/RetroScore.java) et le [mixeur de l’application](../../android/src/main/java/fr/corbetq/plaza/HomeMix.java) tournent ici sur la JVM de production musicale. Une atténuation de 30 ms ferme chaque extrait. Les boucles installées ne comportent aucune atténuation de fin.

**retro-accueil.mp3** présente six secondes par profil. **retro-parcours.mp3** ajoute les trois états du Partage, la rubrique Visage et la sauvegarde. Ces deux montages servent à comparer les timbres. Ils ne simulent pas la navigation.

## Répartition des voix

| Profil | Rythme | Basse | Accords en Réglages | Mélodie et réponses disponibles en mode complet |
|---|---:|---:|---:|---|
| NES | 1 | 1 | 2 | La seconde impulsion passe de l’accord au solo. La première tient une note de l’accord. |
| Super NES | 2 | 1 | 3 | Une voix de solo et une de réponse |
| Game Boy | 1 | 1 | 2 | Même partage des impulsions que la NES, avec basse sur table de 32 pas et placement stéréo |
| Virtual Boy | 1 | 1 | 2 | Deux des cinq voix à tables d’ondes, en plus des deux tenues et de la basse |
| Nintendo 64 | 3 | 1 | 4 au plus | Une voix principale et jusqu’à trois contrechants dans un budget logiciel de douze voix |

Le format MRP2 attribue le numéro 4 au socle et le numéro 7 aux réponses et au thème. Sur les consoles à quatre voix, la partie 8 contient la seconde note tenue. Si le gain du thème vaut g, l’impulsion joue le solo à max(0, 2g − 1) ou la tenue à max(0, 1 − 2g). À mi-course la voie passe brièvement par zéro. Ces deux enveloppes ne peuvent jamais se superposer. La première tenue, la percussion et la basse continuent sans changement de niveau. Les profils plus larges gardent toutes les voix d’accord du socle et appliquent directement g au thème.

Les deux notes guides proviennent de la tierce et de la septième écrites dans le conducteur, ou de leurs équivalents sur les triades et accords suspendus. Une enveloppe douce sur des cycles tenus remplace les arpèges. Le contrôle de hauteur rejette une erreur supérieure à huit centièmes de demi-ton sur le pas de lecture nominal, hors vibrato. Sur Virtual Boy le diviseur de 11 bits donne une fréquence minimale de 76,29 Hz. Les notes de basse de si♭1 à ré2 sont transposées d’une octave vers le haut pour conserver leur classe de hauteur et leurs attaques.

Les tables et les frappes sont synthétisées par le projet. Les prises de synthèse PCM viennent des [instruments de l’Atelier](../../audio/like-you/instruments.py). Les oscillateurs NES et Game Boy atténuent les partiels aigus, la SNES utilise de courts échantillons quantifiés à 16 kHz, la N64 à 24 kHz. Les [approximations de timbres déjà documentées](../../docs/3.0.4/musique.md) s’appliquent toujours. La présente fiche remplace la description historique de la boucle d’accueil et de son lecteur statique.

## Mesures hors appareil

Les mesures portent sur 100 secondes par ligne et par état, au gain nominal, en stéréo 48 kHz. FFmpeg 7.1.5 mesure la sortie PCM16 du mixeur avec le filtre ebur128 et suréchantillonnage des crêtes. Le parcours à transitions répète les changements de la démo toutes les 16 secondes.

| Profil | Complet LUFS | Réglages LUFS | Plus haute crête vraie parmi les deux états et les transitions, dBTP |
|---|---:|---:|---:|
| NES | −20,4 | −22,4 | −8,8 |
| Super NES | −19,8 | −22,2 | −6,1 |
| Game Boy | −20,5 | −22,5 | −7,8 |
| Virtual Boy | −20,1 | −22,3 | −8,8 |
| Nintendo 64 | −19,9 | −22,2 | −6,2 |

Les cinq banques totalisent 2 374 202 octets avant compression APK, contre 2 339 697 auparavant. Un seul profil est requis pour la lecture. Le lecteur statique précédent produisait 1 136 640 octets de PCM en 15 à 30 ms sur cet hôte pour la boucle de 5,92 s, moyenne de dix créations par profil après deux échauffements. Pour 100 secondes, ce chemin aurait demandé 19 200 000 octets avant la copie dans AudioTrack.

La lecture par blocs utilise trois tampons stéréo de 480 trames en flottant et une sortie PCM16, soit 13 440 octets d’échantillons de travail hors objets, formes d’onde, notes et file Android. Le 99e centile du calcul d’un bloc de 10 ms en orchestration complète a varié de 0,185 à 1,341 ms sur la JVM Linux Temurin 17.0.21.1 sous charge partagée. Ce chronométrage exclut l’écriture dans AudioTrack et ne prédit pas la latence ni l’autonomie d’un téléphone.

L’option `--measure` ajoute dix boucles consécutives par profil avec le passage en Réglages de 18 s à 38 s, vérification du curseur et comparaison de la signature de chaque bloc avec le premier tour. Les cinq parcours de 48 000 000 trames ont passé le contrôle. Les [tests JVM](../../android/src/test/java/fr/corbetq/plaza/RetroScoreTest.kt) couvrent aussi le raccord pendant le fondu, la nullité du soliste après la rampe et les limites de canaux. Une comparaison séparée des empreintes SHA-256 du PCM des vingt parties hors accueil de chaque console a donné les mêmes cinq empreintes avant et après migration du lecteur et des banques.
