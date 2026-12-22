#!/usr/bin/env bash
# Build the two listening reels from the same raw resources and mixer as Android.
set -euo pipefail
out=${1:?Usage: bash tools/audio/retro.sh output_directory}
mkdir -p "$out"
out=$(cd "$out" && pwd)
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
javac -d "$work" android/src/main/java/fr/corbetq/plaza/RetroScore.java tools/audio/RetroPreview.java
for name in nes snes gb vb n64; do
    echo "$name"
    java -cp "$work" fr.corbetq.plaza.RetroPreview "android/src/main/res/raw/retro_$name.bin" "$work/current.pcm"
    head -c 1136640 "$work/current.pcm" >> "$work/accueil.pcm"
    cat "$work/current.pcm" >> "$work/parcours.pcm"
done
for name in accueil parcours; do
    ffmpeg -loglevel error -y -f s16le -ar 48000 -ac 2 -i "$work/$name.pcm" \
        -codec:a libmp3lame -b:a 192k "$out/retro-$name.mp3"
done
