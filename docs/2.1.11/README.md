# De main en main · Une bossa pour le partage

**Mii Plaza 2.1.11** · Godot 4.7.2 · Android · Stéréo 48 kHz

[Écouter le parcours dans Godot](https://raw.githubusercontent.com/CorbetQ/Godot-Mii-3.5.2/v2.1.11/docs/2.1.11/Godot.ogg) · [Comparer avant et après](https://raw.githubusercontent.com/CorbetQ/Godot-Mii-3.5.2/v2.1.11/docs/2.1.11/Comparaison.ogg) · [Navigation rapide](https://raw.githubusercontent.com/CorbetQ/Godot-Mii-3.5.2/v2.1.11/docs/2.1.11/Rapide.ogg)

## Ce qui a changé à l’oreille

La première version donnait une impression de décalage. La guitare et la voix soliste se disputaient les mêmes accents. Des attaques de cordes aiguës arrivaient en retard et plusieurs arpèges continuaient après le changement d’accord. Sur les quatre premières mesures de la comparaison, écoute surtout la troisième mesure du thème complet et les secondes 5 à 7 de la version lente.

Les violons pincés et les archets ont disparu du morceau. Une basse aux doigts donne l’élan. La guitare nylon répond en contretemps et la mélodie se partage entre un sifflet doux, le piano électrique et de petites réponses électroniques. La nappe commence dès la première mesure. La reprise du motif de départ à la mesure 25 rend le retour reconnaissable.

Pour trouver cet équilibre, nous avons écouté [le mix de création de Mii sur Wii U](https://archive.org/details/wiiu-soundtrack-combined), puis [le GamePad et le téléviseur séparément](https://archive.org/details/wiiumusicrips). Le premier porte la basse et la guitare. Le second apporte de l’air entre les notes. Nous avons retenu cette répartition pour une composition originale. Aucun son des enregistrements de référence n’entre dans les fichiers de l’application.

| Écran | Arrangement intégral | Repère dans la comparaison |
|---|---|---|
| Choix | [A · 60 s](A.ogg) · Basse et percussions seules | 0 s puis 7,75 s |
| Réglages | [B · 60 s](B.ogg) · Même section rythmique et ensemble | 15,50 s puis 23,25 s |
| QR et notices | [C · 80 s](C.ogg) · Arpèges, voix liées et salle diffuse, sans batterie | 31 s puis 41,25 s |

Pour chaque écran, les quatre premières mesures de la 2.1.10 précèdent celles de la 2.1.11. Les six extraits sont ramenés à −22 LUFS avant encodage, avec un quart de seconde entre deux extraits. Dans [la démo de 45 secondes](Demo.ogg), le parcours suit les étapes A, B, C, B, A et C aux instants 0, 7,5, 15, 25, 32,5 et 37,5 secondes.

## Justesse et rythme

La [partition](../../tools/audio/score.json) conserve 32 mesures en ré majeur. Les contrôles portent sur 38 positions d’accord, y compris les demi-mesures. Les 551 notes tonales de B et C ont les mêmes hauteurs. Les 76 accords de guitare de B deviennent des arpèges en C. Le test tient compte de l’écart entre les doigts lors du pincement. Les 55 dépassements de la grille relevés en C sur la 2.1.10 ont disparu. Aucune paire de notes écrites simultanées ne forme un demi-ton ou une neuvième mineure. Les queues de réverbération peuvent naturellement traverser une barre de mesure.

Les [mesures de justesse](tuning.json) comparent la **nouvelle partition** jouée avec et sans correction des prises de basse et de guitare. Les glissés volontaires restent hors calcul. Une erreur de 100 cents représente un demi-ton.

| Instrument | Notes mesurées | Erreur absolue médiane avant puis après | Erreur maximale après | Attaque maximale avant puis après |
|---|---:|---:|---:|---:|
| Guitare | 304 | 9,85 → 0,43 cent | 6,98 cents | 24 → 6 ms |
| Basse | 207 | 3,40 → 1,40 cent | 3,94 cents | 16 → 16 ms |

L’étalonnage cherche les premiers partiels stables et le début audible de chaque prise. Le sampler transpose à la lecture. Les originaux restent intacts. L’oscillateur grave se cale sur la phase de la basse pour éviter que les deux se compensent. La compression applique le même gain à gauche et à droite, avec anticipation et maintien sur les attaques. Les premières réflexions élargissent le son en stéréo et s’annulent lors de la réduction mono. La pièce de B dure 1,5 s. La salle de C dure 2,8 s avec un pré-délai de 32 ms et un retour filtré de 220 Hz à 7 kHz.

## Mix livré

| Mesure après décodage | A | B | C |
|---|---:|---:|---:|
| Tempo | 128 | 128 | 96 |
| Trames par canal | 2 880 000 | 2 880 000 | 3 840 000 |
| Niveau intégré en LUFS | −22,89 | −20,01 | −22,96 |
| Crête vraie en dBTP | −9,21 | −6,49 | −10,20 |
| Réduction mono en LUFS | −22,87 | −20,58 | −24,06 |

Le réglage de A laisse environ 0,9 LU supplémentaire à l’ensemble de B. Les prises de basse et de percussion restent identiques. La somme des pistes isolées reproduit chaque master à moins de 0,00000024 en amplitude. Le retour des percussions est absent en C. Le calcul conservateur avec le bruitage le plus fort donne une crête inférieure à −5,8 dBTP. La [capture dans Godot](capture.json) atteint −7,59 dBTP. [Mesures après décodage et transitions](review.json) · [Comparaison des encodages Vorbis à 160 et 192 kbit/s](meters.json)

## Vérifications et limites

- Godot a décodé dix tours de chacun des quatre flux. Les neuf comparaisons par corrélation sur la capture de 45 secondes retrouvent le bon passage dans chaque master. Les décalages mesurés vont de 0 à 19,1 ms par rapport au parcours théorique et restent constants entre changements de tempo. Le retour C vers B se situe à 4 ms de la position attendue. Ces valeurs concernent le mixeur logiciel.
- Le test de navigation rapide vérifie les six directions, les demandes répétées et les changements de destination avant la fin des fondus. Le contrôle de continuité détecte trois coupures artificielles et reconnaît un silence écrit.
- Le paquet signé contient les quatre musiques et huit sons courts vérifiés contre les imports de l’éditeur, soit 3 784 924 octets compressés avec les redirections Godot. Les banques de travail, les masters et les pistes de référence restent hors du paquet.
- Les 32 tests Android et les 32 suites Godot exécutées sur les données extraites de l’APK signé ont réussi. L’export a vérifié 837 portraits sur 837. Au premier essai, le stockage temporaire était passé sous la réserve de 2 Gio. L’Atelier refusait alors l’enregistrement de test. La libération des caches locaux a permis de relancer toutes les suites sur le même APK, sans changer la réserve.
- L’écoute de contrôle a été faite en mono. Le mix stéréo et la réduction mono ont été mesurés sur ordinateur. Le rendu acoustique du haut-parleur du téléphone, le casque et la latence de sortie Android restent à vérifier sur appareil.

## Reproduire et modifier

[Sources et commandes](../../tools/audio/README.md) · [MIDI à 128 BPM](De-main-en-main-128.mid) · [MIDI à 96 BPM](De-main-en-main-96.mid) · [Instruments](../../tools/audio/presets.json) · [Manifeste et licences](../../tools/audio/manifest.json)

Les 61 prises utilisées proviennent des banques FreePats sous CC0, contrôlées depuis le cache. Les cordes VSCO restent disponibles pour d’autres compositions dans l’outil de production. Les sons de synthèse sont produits localement. Une reconstruction indépendante hors ligne a redonné les mêmes masters WAV, les mêmes huit bruitages et les mêmes signaux décodés des quatre Vorbis.
