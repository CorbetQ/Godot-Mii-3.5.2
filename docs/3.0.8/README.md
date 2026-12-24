# Rendu RTX et version Windows ARM64

![Accueil WPF capturé sous Windows 11 ARM64](Windows.png)

## Rendu des portraits

![Choix de la forme du visage dans l’Atelier Windows](Atelier.png)

Le rendu conserve les proportions, les pièces de visage et les couleurs choisies dans l’Atelier. Dans le profil RTX élevé, le moteur affine les triangles des surfaces courbes après assemblage. Les normales définissent la tangente de chaque arête. La correction s’atténue au voisinage du masque peint pour que les yeux restent visibles. Le maillage des hauts et des manches suit les coutures et les ourlets. Une photo de groupe dispose au total de 64 000 triangles supplémentaires au maximum. Cette géométrie reste en cache et ne modifie ni les données de sauvegarde ni l’export GLB.

<img src="rtx-studio.png" width="480" alt="Mii sous la verrière du studio">

Le shader calcule la lumière en espace linéaire et compresse les hautes lumières avant affichage. Une diffusion colorée adoucit la transition entre les zones éclairées et les ombres de la peau. Deux lobes de réflexion orientés suivent la chevelure avec un grain filtré en fonction de la taille à l’écran. La rugosité et le relief des tissus proviennent des textures du moteur. Des panneaux lumineux virtuels apparaissent selon l’angle de vue, notamment sur les verres de lunettes. L’occlusion à plusieurs échelles renforce les contacts. Une image de fond importée et le canal alpha restent prioritaires sur le décor de studio.

## Place et performances

![Plan rapproché de la place sous la pluie](rtx-duo.png)

Le sol utilise un second point de vue pour les reflets sur les dalles mouillées. La passe de réflexion exclut le sol lui-même. Les ombres des voisins proches suivent les modèles animés. La foule éloignée réutilise des portraits en atlas. Les petits aperçus et les poses animées conservent leur géométrie de base. Le profil élevé fixe un budget de 6 millions de pixels pour la cible de rendu hors foule et de 2,5 millions sur la place. La résolution finale dépend également du pilote, de la fenêtre et des réglages d’économie d’énergie.

RTX est un nom de profil interne. Le rendu repose sur la rastérisation OpenGL ES 3, des cartes d’ombres, des réflexions planaires et des approximations à l’écran. Il fonctionne sur Android et via ANGLE avec Direct3D 11 sous Windows ARM64.

## Reproduire les captures

Les deux vues 3D ci-dessus viennent de l’exécutable de contrôle sous Mesa. La capture de l’interface vient du client Windows exécuté par GitHub Actions sur Windows 11 ARM64. Le pilote de ce test, Microsoft Basic Render Driver, utilise le processeur. Ces vérifications fonctionnelles ne permettent pas de prédire la fréquence d’images ou l’autonomie d’un appareil physique.

Depuis la racine du dépôt sous Linux, avec Rust 1.91.1, Mesa EGL et CairoSVG 2.8.2, utilise les commandes suivantes.

```sh
python3 native/stage.py android/build/stage
cargo test --locked --manifest-path native/Cargo.toml
export EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1
cargo run --locked --manifest-path native/Cargo.toml --example capture -- --verify --rtx --out /tmp/portraits --size 900x900
cargo run --locked --manifest-path native/Cargo.toml --example capture -- --verify --rtx --crowd --out /tmp/place --size 1536x960
```

La place de contrôle à 500 résidents réemploie huit apparences. Le test vérifie les effectifs et le partage des textures. La [procédure Windows](../../windows/README.md) permet de lancer le contrôle du paquet ARM64 et de récupérer les captures sur un autre ordinateur.
