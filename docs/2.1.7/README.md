# Échanger en Wi-Fi local

Les deux téléphones Android doivent avoir Mii Plaza 2.1.7 ou une version compatible et être connectés au même Wi-Fi privé. Aucune connexion Internet n’est nécessaire. Le destinataire peut recevoir des Mii même si sa bibliothèque est vide.

## 1. Ouvrir la réception

Dans **Partage → Recevoir**, touche **Recevoir en Wi-Fi local**. Ton téléphone affiche un nom temporaire comme **Plaza-8C913B** et un QR de connexion. Garde cet écran ouvert. L’invitation expire au bout de deux minutes.

<img src="wifi-recevoir.png" width="270" alt="Onglet Recevoir avec le nouveau bouton Wi-Fi en première position"> <img src="wifi-invitation.png" width="270" alt="Nom temporaire et QR de démonstration sans session active">

## 2. Sélectionner le contenu

Sur l’autre téléphone, ouvre **Partage → Envoyer → Envoyer en Wi-Fi local**. Le Mii actif est présélectionné. Touche son portrait pour le décocher. Tu peux changer de page sans perdre ta sélection.

| Choix | Contenu d’un envoi | Où le retrouver |
| --- | --- | --- |
| Mii | De 1 à 30 Mii avec leur prénom, leur apparence et leur tenue | Bibliothèque |
| Tenue | La tenue portée par le Mii choisi | Dressing → Mes tenues |
| Animation | Le brouillon ou l’un des six projets de poses | QR d’animation → Reçues |

Touche **Rechercher un téléphone**, puis le nom indiqué par ton ami. Si tu ne le vois pas, touche **Scanner le QR de connexion**. Utilise le QR affiché sur son écran de réception.

<img src="wifi-lot.png" width="270" alt="Lina, Zoé et Maya sont sélectionnées"> <img src="wifi-appareils.png" width="270" alt="Choix du téléphone et accès au scanner de connexion">

## 3. Comparer les chiffres et enregistrer

Lisez les six chiffres sur les deux appareils. S’ils diffèrent, choisissez **Refuser** et recommencez. S’ils sont identiques, touchez tous les deux **Les codes correspondent**. Le destinataire peut examiner les Mii, essayer la tenue ou lire l’animation. Il dispose de 90 secondes pour enregistrer ou refuser.

<img src="wifi-code.png" width="270" alt="Exemple de code à vérifier sur les deux écrans"> <img src="wifi-apercu.png" width="270" alt="Quatre profils, dont deux nouveaux et deux doublons">

Un prénom identique ne suffit pas à créer un doublon. L’application compare les profils partagés et ignore les copies identiques, y compris dans un même lot. Elle conserve ton brouillon. Un message confirme la sauvegarde à l’expéditeur une fois l’écriture terminée.

## En cas de difficulté

- **Téléphone invisible** — Vérifie que le destinataire est encore sur l’écran de réception. Le QR peut remplacer la détection automatique. Les réseaux invités qui isolent les appareils bloquent aussi la connexion par QR.
- **Connexion interrompue** — Laisse l’application au premier plan des deux côtés. Vérifie la bibliothèque avant de réessayer si l’envoi s’est interrompu pendant la confirmation.
- **Stockage insuffisant** — Ouvre **Réglages → Sauvegardes → Stockage**. Un lot de Mii s’enregistre en une seule fois. Un échec d’écriture n’ajoute pas de lot incomplet.
- **Autre usage** — Pour échanger deux cartes simultanément, utilise PlazaPass. Pour une console, utilise les formats de **Partage → Consoles**.

## Données et fonctionnement

La détection utilise Android NSD sur le réseau local. Le QR contient une adresse IPv4 privée, un port et le nom de session. Le transfert requiert un même sous-réseau et une connexion TCP directe. L’application arrête l’annonce après connexion, fermeture ou expiration.

Chaque session crée de nouvelles clés P-256. Les deux téléphones calculent leur code de comparaison à partir de l’échange de clés et utilisent des clés AES-GCM distinctes par direction. La comparaison visuelle protège contre une substitution de correspondant. Aucune donnée de profil ne part avant les deux validations. Le message est limité à 256 Kio.

Les surnoms, anniversaires, groupes, favoris, statistiques, données binaires d’origine et chemins vers des modèles locaux sont exclus. Les tenues utilisent le format portable de Mii Plaza. Les fichiers 3D importés sur ton téléphone restent locaux.

Les captures proviennent du rendu Godot avec des profils de démonstration et des événements Android simulés. Les tests de transport utilisent des connexions TCP locales. La détection et le scan par caméra restent à vérifier entre deux téléphones physiques.

### Vérifications de la version 2.1.7

- Le transport Kotlin a transféré un lot de 30 profils généré par Godot entre deux bibliothèques de test distinctes, sur une boucle locale. Le premier envoi de 43 304 octets a donné 30 profils après relecture du disque. Le second envoi du même lot a donné 30 profils au total.
- Le lecteur ZXing a retrouvé le nom et les coordonnées de l’invitation à partir des captures de l’écran de réception en 432 × 768 et en 591 × 1 280.
- Les tests couvrent aussi le refus, la perte de connexion, les messages trop grands ou altérés, le manque d’espace, l’échec d’écriture et la conservation du brouillon.

Pour valider sur matériel, ouvre la réception sur un premier téléphone et utilise la détection sur le second. Recommence en scannant le QR. Essaie ensuite un refus, un nouvel envoi du même contenu puis une coupure Wi-Fi avant la validation. Le téléphone qui envoie ne doit jamais annoncer un enregistrement sans accusé de réception.
