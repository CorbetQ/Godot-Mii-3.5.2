# Publication Android

Après chaque série de modifications de l’application demandée par le propriétaire, publier une version stable sur le fork CorbetQ/Godot-Mii-3.5.2. Sauf consigne contraire, incrémenter le correctif et le versionCode. Regrouper les changements d’une même demande. La documentation seule ne nécessite pas de version.

1. Aligner la version dans Android, Godot, les tests et les liens du README. Rédiger les notes dans docs/releases/VERSION.md en français avec un titre court en première ligne.
2. Construire la version publique avec android/build.sh et la clé de signature dédiée hors dépôt. Exclure le MP3 personnel et son fichier d’import de cette compilation. Tester l’APK signé avec android/test-apk.sh. Conserver la clé, les mots de passe et les éditions personnalisées hors de GitHub.
3. Exécuter android/prepare-release.sh avec le dossier contenant l’APK public signé et SHA256SUMS. Ce script vérifie les fichiers et les dépose sur android-downloads. Inclure .github/android-release.json dans le commit des sources envoyé sur main pour déclencher GitHub Actions. Garder feature/mobile-studio synchronisée avec main.
4. Suivre le workflow Android jusqu’à sa réussite. Vérifier la version stable via releases/latest, la cible du tag, les deux fichiers téléchargés et leur signature. Fournir les liens de la release et de l’APK. En cas d’échec, corriger la cause et reprendre la publication sans changer la clé.
