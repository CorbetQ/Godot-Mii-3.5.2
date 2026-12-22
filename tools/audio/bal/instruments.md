# Les sept instruments du Bal des voisins

Les liens donnent la même phrase transposée dans le registre de chaque instrument. Chaque aperçu dure 3,25 s en FLAC mono 24 bits à 48 kHz. Les deux premiers coups courts permettent de comparer l’attaque. Une note marquée précède la tenue, puis deux coups légers ramènent la phrase à son point de départ.

| Écoute | Attaque de base | Ce qu’on entend |
|---|---:|---|
| [Sifflet de porcelaine](previews/whistle.flac) | 13 ms | Sinus arrondi par quelques harmoniques de triangle. Le souffle entre brièvement. Sur les tenues, un vibrato de 8 cents à 5,05 Hz s’ouvre entre 127 et 312 ms. |
| [Tuba à ressort](previews/tuba.flac) | 24 ms | Le départ légèrement sous la note rejoint l’appui. Les résonances vers 238 et 508 Hz portent le grave sur un petit haut-parleur. |
| [Accordéon de poche](previews/accordion.flac) | 18 ms | Les deux anches sont espacées de 7,4 cents. Le soufflet se referme sur les contretemps et s’ouvre dans le chant. |
| [Clarinette ronde](previews/clarinet.flac) | 19 ms | Les harmoniques impaires donnent la couleur d’un tuyau fermé. Les paires et le souffle restent en retrait. |
| [Basson bavard](previews/bassoon.flac) | 23 ms | Une résonance mobile descend vers 436 Hz pendant l’attaque. Une deuxième zone vers 1 080 Hz met l’anche en relief. |
| [Cuivres de quartier](previews/brass.flac) | 26 ms | Éclat du pavillon vers 785 et 1 450 Hz. Le départ des lèvres et la réponse du pavillon sont légèrement décalés. |
| [Grelot de verre](previews/bell.flac) | 5 ms | Le modulateur FM s’efface plus vite que la note. Le son perd ainsi son éclat avant de s’éteindre, avec une constante de décroissance de 164 ms. |

## Origine et choix du son

Le [manifeste](previews/manifest.json) associe chaque timbre à son identifiant, sa méthode de synthèse, la note centrale de l’aperçu et son empreinte SHA-256. Les sept sons sont des créations originales du projet. Les prises du jeu, le souffle, les bruits de touche et les aperçus proviennent de [voices.py](voices.py). Aucun sample externe ni extrait de la référence ne participe au rendu. Aucune licence audio tierce ne s’ajoute à ces sons.

Pour le choix des timbres, les essais de la banque commune ont porté sur la flûte, le verre et la basse du partage ainsi que la clarinette, les lames et la basse de Chassé-croisé. La flûte et la clarinette existantes se confondaient sur une attaque isolée, les lames évoquaient un bouton de l’interface et les basses manquaient du mouvement des lèvres du tuba. Le nouveau jeu d’instruments garde le clavier de travail, les effets de contrôle, le catalogue et le sonomètre communs. Les projets antérieurs conservent leurs propres réglages et leurs prises.

## Modifier un son

1. Installer les dépendances de [requirements.txt](../requirements.txt) puis lancer le studio depuis la racine du dépôt. Le serveur écoute sur l’interface locale de la machine.

   ```bash
   python3 -B tools/audio/studio.py
   ```

2. Ouvrir [l’atelier sonore](http://127.0.0.1:8750/) et choisir **Le Bal des voisins / Place HD**. La banque de samples téléchargés est facultative pour ce projet. **Solo de référence** restitue le FLAC d’origine. Pour écouter une modification, utiliser **Jouer** ou le clavier.
3. Choisir **Piqué**, **Lié** ou **Marqué** puis copier A dans B. Modifier un seul réglage sur B et alterner les lettres pour comparer à niveau égal. Décocher **Niveau égal** pour entendre les différences de gain. À 72 puis 73 de vélocité, écouter le changement de couleur des cuivres et de la clarinette.
4. Le bouton **Sauver** conserve les réglages dans le navigateur. **Preset JSON** exporte une variante. Pour l’appliquer au jeu, reporter les paramètres de timbre de son champ `patch` sous la clé correspondante de [presets.json](presets.json). Le préfixe `bal.` est réservé au catalogue. Le gain, la position et l’envoi à la salle se règlent dans [mix.json](mix.json).
5. Après reconstruction, choisir un palier ou une variante et lancer **Écouter 96 s** pour vérifier le mix du jeu. Sélectionner la mesure 48 dans le contexte du clavier pour entendre le passage à la mesure 1. Le clavier utilise les effets de travail du studio. Les dix rendus complets du lecteur proviennent du moteur Android. Le [simulateur de population](http://127.0.0.1:8750/bal) lit la banque du jeu.

## Réglages et reconstruction

La clé `schema` de [presets.json](presets.json) donne l’unité, le minimum, le maximum et la valeur de repli des commandes. Chaque instrument définit ses valeurs propres sous `patches`. La graine 475017, l’ordre des timbres, la note racine et l’articulation fixent les variations de souffle et de hauteur.

- L’attaque de base est multipliée par 0,88 en piqué, 1,12 en lié et 0,70 en marqué. Le lié assouplit aussi le départ des harmoniques. Les vents filtrent le souffle entre 780 et 4 300 Hz.
- Le réglage `bend_ct` donne l’inflexion initiale en cents. Le vibrato est défini en cents et en hertz. La saturation douce précède un filtre passe-bande de 24 Hz à `cutoff_hz`.
- La couche douce de la clarinette et des cuivres finit à la vélocité 72 incluse. Elle emploie une brillance de 0,74 et une saturation de 0,24. Les curseurs du studio modifient les deux couches du même écart.
- Les notes sources sont synthétisées en flottant à 48 kHz. Les prises durent au maximum 1 s en piqué et marqué, 2,35 s en lié. Le générateur vise 0,12 RMS sur les 200 premières millisecondes avec une crête absolue limitée à 0,86.
- [build.py](build.py) regroupe les racines par quatre demi-tons. Il conserve uniquement les prises et les durées utiles à la partition. Le gain suit `(vélocité / 80) ^ 1,35` avec un renfort de 1,24 sur le chant lié de l’accordéon à partir de 70. Le tuba reste centré. La salle de 0,94 s reçoit les sept envois séparés.
- Seule la banque compilée avec sa partition est intégrée à l’application. Les aperçus du studio et les masters restent hors de l’APK.

Depuis la racine, les commandes suivantes régénèrent les sept aperçus et leur manifeste, vérifient les prises, puis testent le studio local. Le premier appel remplace les aperçus. Utiliser uniquement `--check` pour contrôler ceux du dépôt.

```bash
python3 -B tools/audio/bal/auditions.py
python3 -B tools/audio/bal/auditions.py --check
python3 -B tools/audio/bal/check_studio.py
```

Pour reconstruire la banque du jeu et les dix masters, utiliser un JDK et le même `PLAZA_BANK` que le studio. La dernière commande vérifie la livraison des fichiers du simulateur, les dix rendus 24 bits, les niveaux et les contextes d’écoute à cheval sur la fin du morceau.

```bash
python3 -B tools/audio/bal/build.py
python3 -B tools/audio/bal/check_studio.py --full
```

Les masters se trouvent dans `$PLAZA_BANK/plaza.le_bal_des_voisins`. Par défaut, `PLAZA_BANK` désigne `~/.cache/plaza-instruments`. Redémarrer le studio après une modification des fichiers de préréglages.
