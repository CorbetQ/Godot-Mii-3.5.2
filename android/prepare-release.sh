#!/usr/bin/env bash
# Usage: android/prepare-release.sh /absolute/path/to/public-build
# Only the two verified files are staged on android-downloads. The release
# starts when the resulting manifest is pushed to main with its sources.
set -euo pipefail
folder=$(realpath "${1:?Indiquer le dossier de l’APK public et de SHA256SUMS}")
cd "$(dirname "$0")/.."
./android/verify-public.sh "$folder"
version=$(awk -F"'" '/^[ ]*versionName /{print $2}' android/build.gradle)
test -s "docs/releases/$version.md"
tag="v$version"
apk="MiiPlaza-$version.apk"
git fetch origin refs/heads/android-downloads
base=$(git rev-parse FETCH_HEAD)
# Permit another test build only until its tag exists. Revisions are additive
# commits. The previous binary and its digest remain addressable by commit ID.
revise=false
if [[ "${PLAZA_REVISE_CANDIDATE:-0}" == 1 ]]; then
    tags=$(git ls-remote --tags origin "refs/tags/$tag")
    if [[ -n "$tags" ]]; then echo "Version publiée, révision refusée." >&2; exit 1; fi
    git cat-file -e "$base:$tag/$apk"
    test "$(stat -c %s "$folder/$apk")" -lt 104857600
    revise=true
fi
if ! $revise && git cat-file -e "$base:$tag" 2>/dev/null; then
    git show "$base:$tag/SHA256SUMS" | cmp - "$folder/SHA256SUMS"
    if git cat-file -e "$base:$tag/$apk" 2>/dev/null; then
        git show "$base:$tag/$apk" | cmp - "$folder/$apk"
    else
        git ls-tree --name-only "$base:$tag" | grep -F "$apk.part-" | LC_ALL=C sort |
            while IFS= read -r part; do git show "$base:$tag/$part"; done | cmp - "$folder/$apk"
    fi
    revision=$base
else
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    export GIT_INDEX_FILE="$tmp/index"
    git read-tree "$base"
    # GitHub limits individual Git objects to 100 MiB. Keep large APKs in
    # ordered 64 MiB pieces on the staging branch only. Actions checks the
    # digest and Android signature of the reassembled file before publishing.
    files=("$folder/SHA256SUMS")
    if (( $(stat -c %s "$folder/$apk") >= 104857600 )); then
        split -b 64M -d -a 3 "$folder/$apk" "$tmp/$apk.part-"
        files+=("$tmp/$apk".part-*)
    else
        files+=("$folder/$apk")
    fi
    for path in "${files[@]}"; do
        file=$(basename "$path")
        blob=$(git hash-object -w --no-filters "$path")
        git update-index --add --cacheinfo "100644,$blob,$tag/$file"
    done
    revision=$(git commit-tree "$(git write-tree)" -p "$base" -m "Stage signed Mii Plaza $version public build for Actions")
    unset GIT_INDEX_FILE
    git push origin "$revision:refs/heads/android-downloads"
fi
digest=$(cut -d' ' -f1 "$folder/SHA256SUMS")
printf '{"version":"%s","revision":"%s","sha256":"%s"}\n' "$version" "$revision" "$digest" >.github/android-release.json
echo "Prêt pour $tag. Inclure .github/android-release.json dans le commit sur main."
