#!/usr/bin/env bash
# Host-JVM comparison using the packaged note banks and Android's frame mixer.
set -euo pipefail
out=${1:?Usage: bash tools/audio/retro.sh output_directory [--measure]}
mkdir -p "$out"
out=$(cd "$out" && pwd)
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
javac -d "$work" android/src/main/java/fr/corbetq/plaza/{HomeMix,RetroScore}.java tools/audio/RetroPreview.java
for name in nes snes gb vb n64; do
    echo "$name"
    player=(java -cp "$work" fr.corbetq.plaza.RetroPreview "android/src/main/res/raw/retro_$name.bin" "$work/current.pcm")
    "${player[@]}" reel
    head -c 1152000 "$work/current.pcm" >> "$work/accueil.pcm"
    cat "$work/current.pcm" >> "$work/parcours.pcm"
    "${player[@]}" compare
    cat "$work/current.pcm" >> "$work/chasse.pcm"
    if [[ "${2:-}" == "--measure" ]]; then
        "${player[@]}" loops
        for mode in full settings ramps; do
            "${player[@]}" "$mode"
            ffmpeg -hide_banner -nostats -f s16le -ar 48000 -ac 2 -i "$work/current.pcm" \
                -af ebur128=peak=true:framelog=verbose -f null - 2>&1 | grep -E '^    (I|Peak):'
        done
    fi
done
for name in accueil parcours chasse; do
    ffmpeg -loglevel error -y -f s16le -ar 48000 -ac 2 -i "$work/$name.pcm" \
        -codec:a libmp3lame -b:a 192k "$out/retro-$name.mp3"
done
