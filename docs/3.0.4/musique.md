# Écouter Mii Plaza sur cinq consoles rétro

Dans **Réglages → Graphismes**, choisis une console. Reviens à l’accueil pour entendre le thème, puis ouvre l’Atelier et change de rubrique. Les notes de la mélodie se déplacent entre les instruments sans interrompre l’accompagnement. Dans Partage, compare la liste des canaux, la préparation et l’affichage du QR.

Dans **Réglages → Musique et sons**, les volumes et les interrupteurs de l’Atelier et du partage restent indépendants. Si un morceau personnel est déjà sélectionné, il reste prioritaire à l’accueil. Les prises audio du Cinéma, leur préécoute et l’export vidéo restent intacts.

## Un arrangement par console

| Console | Voix musicales réservées | Repères à l’écoute |
|---|---:|---|
| NES | 4 | Deux impulsions à largeur variable, basse triangulaire et bruit. L’accord passe note par note sur la seconde impulsion. Les deux sorties sont identiques. |
| Super NES | 8 | Deux percussions, basse, mélodie, trois notes d’accord et une voix d’accent. Cloches et marimba sur de petits échantillons, avec un écho discret. |
| Game Boy | 4 | Deux impulsions, basse sur table de 32 pas et 4 bits, bruit. Les accords sont parcourus en sens inverse, avec des réponses courtes et un placement stéréo. |
| Virtual Boy | 6 | Cinq voix sur tables de 32 pas et 6 bits, plus une voix de bruit. La flûte et les bulles se répondent sur une harmonie plus large. |
| Nintendo 64 | 12 | Basse, trois percussions, deux voix mélodiques, quatre notes d’accord et deux voix de soutien. La ligne pincée est doublée par la flûte. |

Ces répartitions s’appliquent en régime établi. Les fondus peuvent superposer brièvement les voix sortantes et entrantes. Les effets de l’interface restent sur leur propre circuit. Les arrangements NES laissent le canal DPCM libre. Le budget de douze voix N64 est un choix de mixage pour ce projet, la synthèse logicielle de la console autorisant d’autres configurations.

Les tables de la NES, de la Game Boy et du Virtual Boy partent des pas des oscillateurs et des fréquences accessibles par des compteurs entiers. Le lecteur adoucit les harmoniques hautes pour le casque. La Super NES utilise ici des échantillons à 16 kHz, une approximation du codage prédictif par blocs de seize valeurs et un filtrage court. La N64 emploie des échantillons à 24 kHz avec une quantification différentielle. Ces choix évoquent la couleur des consoles. Le moteur ne reproduit ni les circuits à l’identique, ni les formats BRR ou ADPCM matériels, ni leurs limites de mémoire.

## Ce qui change selon l’écran

- **Accueil et fond des menus**. Mélodie Plaza conserve ses seize notes et ses 284 160 trames. Les variantes ajoutent une ligne de basse et des réponses harmoniques.
- **Atelier**. A Little More Like You conserve ses 48 mesures, les neuf variations, la modulation et les deux formules de sauvegarde en fa et la bémol. Le rythme commun laisse toujours une voie libre à la ligne soliste.
- **Partage**. De main en main conserve ses trois états. Le choix n’emploie que basse et percussion. La préparation ajoute les autres parties à la même position. La lecture réinterprète la partition à 96 BPM, sans voix de percussion. Les 60 secondes à 128 BPM et les 80 secondes à 96 BPM restent synchronisées par la position musicale.
- **Jeu musical**. Les quatre notes jouables reprennent les timbres de la console. Les clics de navigation et autres effets utilitaires restent les sons de Mii Plaza.

## Sources et vérifications

Les notes proviennent des partitions existantes de [l’accueil](../../tools/audio/render_home.py), de [l’Atelier](../../audio/like-you/score.py) et du [partage](../../tools/audio/score.json). Le [compilateur](../../tools/audio/retro.py) produit cinq ressources de 2 339 697 octets au total avant compression. Il réutilise les [instruments originaux](../../audio/like-you/instruments.py) du projet. Il ne prélève aucun enregistrement sur une console ou dans un fichier personnel.

Le [lecteur](../../android/src/main/java/fr/corbetq/plaza/RetroScore.java) programme les événements à 48 kHz. Une seule banque est sélectionnée à la fois. Aucun décodeur Vorbis ne tourne pour ses voix. L’accueil est calculé une fois par entrée et confié à une piste audio statique. Les parties de l’Atelier et du partage sont mélangées par blocs de dix millisecondes avec les mêmes transitions que la musique standard.

Depuis la racine du dépôt, ces commandes régénèrent les ressources puis créent deux comparatifs MP3. Il faut Python 3, NumPy, SciPy, un JDK 17 et FFmpeg avec libmp3lame. Les banques déjà livrées permettent aussi d’exécuter directement la seconde commande.

```sh
python3 -B tools/audio/retro.py
bash tools/audio/retro.sh ../ecoute
```

- **retro-accueil.mp3** enchaîne les cinq versions de l’accueil dans l’ordre du tableau, pendant environ 30 secondes.
- **retro-parcours.mp3** consacre 32,7 secondes à chaque profil, dans le même ordre. Accueil, choix du canal, préparation, lecture, visage dans l’Atelier, puis jingle de sauvegarde. Les extraits sont coupés pour comparer les états et ne simulent pas les fondus de navigation.

Sur la JVM, le test de rendu a parcouru les 95 combinaisons complètes, soit par console un accueil, trois états du partage, neuf sections d’Atelier, deux jingles et quatre notes de jeu. Aucun dépassement de capacité PCM. Le maximum mesuré en régime établi atteint −2,4 dBFS en préparation du partage sur N64. Il s’agit du pic des échantillons avant cumul des effets utilisateur. Cette mesure ne décrit ni la crête analogique ni la consommation d’un appareil physique.

Les [tests unitaires](../../android/src/test/java/fr/corbetq/plaza/RetroScoreTest.kt) contrôlent les voix simultanées, l’absence de percussion en lecture, les reprises au milieu d’un bloc, le silence au gain nul, la stéréo, la durée de la boucle et le refus d’une banque invalide.
