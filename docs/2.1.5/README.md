# Mii Plaza 2.1.5

Choisis le style dans **Réglages → Affichage → Styles graphiques**. Les trois colonnes montrent le même Mii dans Godot. Le mode sombre de Nintendo Switch suit le réglage de l’application. Virtual Boy conserve le fond noir dans les deux cas.

La grille de Virtual Boy suggère la profondeur sur un seul écran. Le filtre de la scène utilise des trames, tandis que le texte et les commandes gardent une grille plus fine. Dans l’Atelier, les catégories sont placées entre le portrait et les réglages. Le choix du style conserve la couleur enregistrée du Mii et les QR codes restent lisibles en noir et blanc.

## Accueil

| Virtual Boy | Switch clair | Switch sombre |
| --- | --- | --- |
| ![Accueil · vb](vb-accueil.png) | ![Accueil · switch](switch-accueil.png) | ![Accueil · nuit](nuit-accueil.png) |

## Atelier

| Virtual Boy | Switch clair | Switch sombre |
| --- | --- | --- |
| ![Atelier · vb](vb-atelier.png) | ![Atelier · switch](switch-atelier.png) | ![Atelier · nuit](nuit-atelier.png) |

## Bibliothèque

| Virtual Boy | Switch clair | Switch sombre |
| --- | --- | --- |
| ![Bibliothèque · vb](vb-bibliotheque.png) | ![Bibliothèque · switch](switch-bibliotheque.png) | ![Bibliothèque · nuit](nuit-bibliotheque.png) |

## Photo

| Virtual Boy | Switch clair | Switch sombre |
| --- | --- | --- |
| ![Photo · vb](vb-studio.png) | ![Photo · switch](switch-studio.png) | ![Photo · nuit](nuit-studio.png) |

## Styles

| Virtual Boy | Switch clair | Switch sombre |
| --- | --- | --- |
| ![Styles · vb](vb-styles.png) | ![Styles · switch](switch-styles.png) | ![Styles · nuit](nuit-styles.png) |

## Capacité de la bibliothèque

Dans **Réglages → Sauvegardes → Stockage**, sélectionne la marge à garder sur l’appareil. Cette préférence reste sur le téléphone. Elle accompagne les prochaines mesures, y compris après une restauration.

Ces captures utilisent un espace libre simulé de 12 Gio et un budget de 128 Mio pour la lecture de la sauvegarde. Avec 12 fiches dont 3 à la corbeille, 46 600 places au total laissent 46 588 ajouts possibles. Le résultat varie selon l’appareil et la collection.

| Mesure simulée | Détail du calcul | Espace insuffisant |
| --- | --- | --- |
| ![Capacité](storage-example.png) | ![Calcul](storage-method.png) | ![Mii conservés](storage-low.png) |

Le calcul utilise les octets UTF-8 des fiches complètes. Il retient la plus grande taille entre les modèles de base, la moyenne et le 90ᵉ percentile, puis ajoute 25 % de marge. Il tient compte des copies temporaires, du cache et des autres projets. Pour que le document JSON et les données de restauration puissent coexister, le budget du fichier est fixé à un soixante-quatrième de la mémoire physique. C’est une estimation prudente, susceptible d’évoluer à chaque ajout.

Le test de restauration charge 2 001 Mii, en ajoute un et relit les 2 002 fiches depuis le disque. À la frontière d’une centaine, il vérifie qu’un octet de moins fait passer l’estimation de 300 à 200. Une baisse du résultat ne supprime aucune fiche.
