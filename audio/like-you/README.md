# Atelier de Mii Plaza · session de rendu

Toutes les parties de **A Little More Like You** sont générées localement. Les fichiers sources sont la partition et les instruments. Aucun échantillon ni morceau importé n’est nécessaire.

Depuis la racine du dépôt, avec Python 3, NumPy, SciPy et FFmpeg incluant libvorbis, utiliser un dossier de sortie extérieur au projet Godot.

```sh
python -B audio/like-you/render.py ../masters --mobile ../ogg
python -B audio/like-you/check.py ../masters --mobile ../ogg
```

Le rendu produit les dix pistes synchronisées, le mix Profil et les deux jingles en PCM 24 bits stéréo à 48 kHz. Sans l’option `--mobile`, les deux scripts travaillent seulement sur les WAV. La cible Vorbis est de 160 kbit/s par piste en débit variable. Les longues respirations réduisent le débit moyen. Les fichiers de l’application résident dans `mobile/art/like_you`.

Dans un séquenceur, placer **00_CORE** et **une** variation à l’origine et à gain unitaire. Conserver les silences initiaux. Activer la boucle de la trame 0 à la trame 4 189 091 exclue. Les faders sont calculés en mesurant chaque duo complet. Les jingles restent hors de la boucle.

Pour contrôler les ressources de l’application avec Godot 4.7.2, utiliser le pilote simulé à 48 kHz. Le second appel lit la banque synchronisée sur dix tours et contrôle ensuite les pistes séparément. L’argument suivant `--` enregistre les 94 premières secondes du bus de démonstration en stéréo flottante.

```sh
godot --headless --path mobile --import
godot --headless --path mobile -s tests/score_audio.gd -- /tmp/atelier.f32
ffmpeg -f f32le -ar 48000 -ac 2 -i /tmp/atelier.f32 -c:a pcm_s24le /tmp/atelier.wav
```

[Repères d’écoute, composition, mesures et limites](../../docs/2.1.9/README.md)
