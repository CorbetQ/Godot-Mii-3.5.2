# Mii Plaza sur Windows ARM64

Cette édition portable cible **Windows 11 sur processeur ARM64**. Dans **Paramètres → Système → Informations système**, vérifie que le type de système indique un processeur ARM. L’archive inclut le moteur Rust, Direct3D 11 via ANGLE, les ressources et le runtime .NET 8.

## Démarrer

1. Télécharge [le ZIP Windows ARM64](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.8/MiiPlaza-3.0.8-Windows-ARM64.zip) et [son empreinte SHA-256](https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.8/MiiPlaza-3.0.8-Windows-ARM64.zip.sha256).
2. Dans PowerShell, compare la valeur de `Get-FileHash .\MiiPlaza-3.0.8-Windows-ARM64.zip -Algorithm SHA256` avec celle du fichier d’empreinte. L’exécutable n’a pas de signature Authenticode. Windows peut donc afficher un avertissement.
3. Choisis **Extraire tout**. Garde ensemble le dossier `assets`, les DLL et `MiiPlaza.exe`, puis ouvre ce dernier. Installe chaque mise à jour dans un nouveau dossier.
4. La bibliothèque réside dans `%LOCALAPPDATA%\MiiPlaza`. Pour reprendre tes Mii Android, exporte une sauvegarde JSON puis passe par **Réglages → Sauvegardes** sur le PC. Vérifie les compteurs avant de remplacer la bibliothèque locale. Conserve une copie de ta sauvegarde et des pièces 3D personnelles séparées. La musique personnelle reste sur chaque appareil.

## Repères

- **RTX** active la qualité élevée. La carte graphique calcule le rendu via Direct3D 11, avec repli logiciel WARP si nécessaire. Sur batterie, les réglages d’économie restent prioritaires.
- Fais glisser le portrait pour le faire pivoter. Sur la place, clique sur un Mii pour le suivre, fais glisser la scène pour la déplacer et utilise la molette pour zoomer.
- Dans l’Atelier, utilise **Ctrl+S** pour enregistrer, **Ctrl+Z** pour annuler et **Ctrl+Y** pour rétablir. **Échap** quitte le champ actif ou revient en arrière.
- Les images QR Mii Plaza, tenues et animations passent par le sélecteur de fichiers. Le studio exporte des PNG. Les modèles s’exportent en GLB. Cinéma exporte des GIF de 320 × 320 pixels à 15 images par seconde, pour une durée maximale de 12 secondes. Les guides et fiches utilisent la boîte de dialogue d’impression Windows, dont **Microsoft Print to PDF** si cette imprimante est installée.
- La fenêtre conserve les contrôles Windows pour tous les styles visuels. Les styles rétro modifient la 3D et les vignettes. L’édition PC utilise 14 arrangements déjà mixés pour l’accueil, le partage et l’Atelier. La place reprend le thème d’accueil. Les variations musicales rétro, le mixage selon la foule, l’enregistrement vocal et le son du Cinéma restent sur Android.
- L’accès direct à la caméra, Face2Mii, les QR console, le partage Wi-Fi, PlazaPass et l’encodage vidéo MP4 restent sur Android. Télécharge les nouvelles versions PC depuis les publications GitHub.

## Construire et vérifier

Le workflow [windows.yml](../.github/workflows/windows.yml) sépare la préparation des ressources de la compilation et du test sous Windows 11 ARM64. Les sources communes se trouvent dans [native](../native). Le client WPF appelle la bibliothèque Rust par une interface C sur le thread du contexte graphique. Des caches distincts servent aux vignettes et à la vue principale.

Sous Linux avec Python 3, CairoSVG 2.8.2, Cairo, FFmpeg et ffprobe, depuis la racine du dépôt, exécute les commandes suivantes.

```sh
python3 native/stage.py windows/build/stage
python3 native/books.py windows/build/stage
python3 windows/audio.py windows/build/stage
```

Sous Windows 11 ARM64, installe les outils C++ ARM64 de Visual Studio 2022, Rust 1.91.1 avec la cible MSVC ARM64 et le SDK .NET 8. Copie le dossier généré dans `windows/build/stage`, puis exécute les commandes suivantes à la racine du dépôt dans PowerShell avec un dossier de destination vide.

```powershell
cargo build --locked --release --lib --manifest-path native/Cargo.toml --target aarch64-pc-windows-msvc
dotnet publish windows/desktop/MiiPlaza.csproj -c Release -r win-arm64 --self-contained true -o windows/build/portable
Copy-Item native/target/aarch64-pc-windows-msvc/release/plaza.dll windows/build/portable
Copy-Item windows/build/stage windows/build/portable/assets -Recurse
Start-Process .\windows\build\portable\MiiPlaza.exe -ArgumentList '--self-test','evidence' -PassThru -Wait
Get-Content evidence/success.txt
```

Le test utilise une bibliothèque temporaire, exécute le moteur du paquet et écrit ses captures PNG et le nom du pilote dans `evidence`. Les licences d’ANGLE et ZXing.Net accompagnent l’exécutable. Les ressources et musiques publiques proviennent du même ensemble que l’édition Android, avec conversion des arrangements en MP3 stéréo à 48 kHz pour le lecteur Windows.
