# Mii Plaza 2.1.0 · Animer un Mii

[Manuel illustré · 77 pages](Manuel-Mii-Plaza.pdf) · [Documentation technique · 48 pages](Documentation-technique.pdf)

## Transférer une bibliothèque

La 2.1.0 utilise une nouvelle signature et le paquet Android `fr.corbetq.plaza2`. [Suis les étapes de transfert](../../README.md#installation) pour retrouver tes Mii sans désinstaller l’ancienne application.

## Essayer les gestes

Dans **Accueil → Animations**, choisis **Coucou** et touche **× 0,5**. Le bras se lève et la main poursuit le salut grâce au coude. Avec **Bravo**, mets la lecture en pause au moment où les paumes se rejoignent.

<p>
  <img src="animations.png" width="216" alt="Salut de face avec le coude plié">
  <img src="marche-profil.png" width="216" alt="Marche de profil avec le genou fléchi">
</p>

Pour photographier un pas, choisis **Marche** et touche deux fois **Tourner** depuis la vue de face. Mets la lecture en pause, déplace le curseur puis touche **Figer pour la photo**. Le studio reprend le geste, l’instant et l’angle de vue.

Pour créer ton geste, ouvre **Tous les outils → Création → Poses**. Règle le bras dans **Corps**, puis le coude dans **Flexion**. Contrôle le résultat de profil avant de créer la clé suivante. Les projets existants et les QR d’animation conservent leur format.

| Sujet | Manuel illustré | Documentation technique |
|---|---:|---:|
| Mouvement et appuis | 26 | 37 |
| Studio photo et cadrage | 27 à 29 | — |
| Poses et images clés | 30 à 33 | 38 à 39 |

Dans **Réglages → Aide et infos**, ouvre **Guides illustrés** ou **Documentation technique** et cherche « squelette ». Les deux livres se consultent et s’exportent hors ligne.

## Fonctionnement du squelette

[Le squelette Godot](../../mobile/scripts/motion_rig.gd) organise 15 os autour du bassin, de la colonne et du cou. Chaque bras comporte une épaule, un coude et une main. Chaque jambe comporte une hanche, un genou et une cheville. Les échelles des vêtements restent distinctes de celles des os.

[Les 24 gestes intégrés](../../mobile/scripts/motion.gd) et [les poses clés](../../mobile/scripts/pose_track.gd) utilisent les mêmes articulations. Pour la marche, le moteur estime la hauteur du talon ou de la pointe des deux chaussures et ajuste le bassin au point le plus bas. Ce calcul suppose un sol plat.

[Le test des silhouettes](../../mobile/tests/silhouettes.gd) contrôle la longueur du bras et de l’avant-bras, l’alignement de la main, le contact des paumes et le retour au repos. Les tests [du manuel](../../mobile/tests/handbook.gd) et [de la documentation technique](../../mobile/tests/technical.gd) génèrent les PDF complets dans le dossier indiqué par PLAZA_CAPTURES.
