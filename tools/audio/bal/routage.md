# Le Bal des voisins dans Mii Plaza

## Présence sur la place

`native/src/create/life.rs` construit la liste du quartier dans `plaza()`.
La clé d’un résident est son indice dans la sauvegarde ouverte. Deux Mii
homonymes restent deux personnes. Le personnage suivi et son éventuel invité
sont ajoutés une seule fois selon la règle de remplacement du quartier.
La corbeille et les autres quartiers restent hors du compte.

La page transmet `scene.crowd.population` avant l’ajout des cinq figurants de
démonstration. Une place vide donne donc **P0**, même si `crowd.count` vaut 5.
Le réglage « Nombre de Mii par place » répartit les habitants en quartiers.
Le zoom, l’entrée progressive à l’image, la météo, la pause des déplacements,
les niveaux de détail et les économies d’énergie restent purement visuels.
Le compte provient de la liste déjà construite lors d’un changement de page
ou d’état, sans parcours supplémentaire à chaque image.

## Priorités et continuité

`MusicRouting.kt` réserve le Bal à la route `life` avec une foule au premier
plan, soit l’onglet Place. Maison, Caractère, Journal et Boutique reviennent
au fond habituel. Une population inconnue attend la première valeur valide
ou conserve la dernière valeur de la visite pendant un rechargement.

Le Bal remplace uniquement le fond HD intégré. Cinéma, sourdine, Atelier,
partage, préécoutes et piste personnelle conservent leurs priorités habituelles.
Les profils NES, SNES, Game Boy, Virtual Boy et N64 gardent leurs banques
rétro. Les réglages conservent la version allégée de Chassé-croisé.

`Audio.kt` charge `R.raw.neighbors` sur le fil `PlazaScore`. Un seul
`AudioTrack` reçoit des blocs stéréo de 480 trames à 48 kHz. Un changement
d’effectif appelle `PlazaDance.setPopulation` sur le lecteur courant. Un
changement de thème à l’entrée ou à la sortie laisse décroître le précédent
sur six pas de 10 ms environ. Une navigation inverse annule cette sortie.
La perte de focus, la mise en veille et la déconnexion des écouteurs
suspendent la lecture. Une reprise dans la même visite conserve le curseur.
Quitter la place libère la partition, même en sourdine.

## Vérification

```sh
cargo test --locked --manifest-path native/Cargo.toml create::life
(cd android && gradle testDebugUnitTest --tests fr.corbetq.plaza.MusicRoutingTest)
```

Le parcours CI existant dans `android/smoke.py` vérifie aussi la lecture sur
l’émulateur à 500 Mii. `place-audio.txt` contient les marqueurs `PlazaAudio`
émis après écriture audio, avec les paliers, le curseur en trames, le masque
des pupitres et le nombre de sous-alimentations signalées par Android. Le test
vérifie l’entrée directe en P7, la progression pendant Loupe et Retour puis la
reprise de l’accueil. Les mesures sur téléphone physique restent distinctes.
