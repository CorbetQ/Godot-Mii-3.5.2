#!/usr/bin/env bash
# Usage: bash edge-review.sh EDGES_DIR DESTINATION.wav
set -euo pipefail
source_dir=$(cd "$(dirname "$0")" && pwd)
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
javac --release 11 -d "$build" "$source_dir/../../../android/src/main/java/fr/corbetq/plaza/HomeMix.java" "$source_dir/EdgeReview.java"
java -cp "$build" fr.corbetq.plaza.EdgeReview "$1"/chasse_{base,theme}.ogg.edges.pcm "$build/wrap.pcm"
ffmpeg -v error -y -f s16le -ar 48000 -ac 2 -i "$build/wrap.pcm" -c:a pcm_s16le "$2"
