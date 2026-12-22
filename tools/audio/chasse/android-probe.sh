#!/usr/bin/env bash
# Run only with a selected emulator. A temporary folder in /data/local/tmp
# holds one PCM file at a time. No install or access to app data.
# On software emulators, EDGES_ONLY=1 checks 62667 frames at either side
# of the wrap against FFmpeg. These partial results use the .edges.pcm suffix.
set -euo pipefail
out=${1:?Usage: ANDROID_SERIAL=emulator-5570 bash android-probe.sh output_directory [files...]}
shift
mkdir -p "$out"
out=$(cd "$out" && pwd)
cd "$(dirname "$0")/../../.."
sdk=${ANDROID_HOME:?Android SDK required}
adb="$sdk/platform-tools/adb"
[[ ${ANDROID_SERIAL:?Select a test emulator} == emulator-* ]]
[[ $("$adb" shell getprop ro.kernel.qemu | tr -d '\r') == 1 ]]
scratch=$(mktemp -d)
dest=/data/local/tmp/plaza-home-$$
"$adb" shell mkdir "$dest"
trap 'rm -rf "$scratch"; "$adb" shell rm -rf "$dest"' EXIT
source=android/src/main/java/fr/corbetq/plaza
android="$sdk/platforms/android-36/android.jar"
javac --release 11 -cp "$android" -d "$scratch" "$source"/{HomeDecoder,HomeMix,HomePackets}.java tools/audio/chasse/AndroidProbe.java
"$sdk/build-tools/36.1.0/d8" --min-api 26 --lib "$android" --output "$scratch/home.jar" "$scratch"/fr/corbetq/plaza/*.class
"$adb" push "$scratch/home.jar" "$dest/"
if [[ $# == 0 ]]; then set -- mobile/art/chasse/chasse_{base,theme}.ogg; fi
mode= marker=SEEK_WRAP_OK suffix=
if [[ ${EDGES_ONLY:-0} == 1 ]]; then
    mode=--edges marker=SEEK_WRAP_CAPTURED suffix=.edges
fi
for file in "$@"; do
    basename=$(basename "$file")$suffix
    "$adb" push "$file" "$dest/input.ogg"
    "$adb" shell "CLASSPATH=$dest/home.jar app_process /system/bin fr.corbetq.plaza.AndroidProbe $mode $dest/input.ogg" | tee "$out/$basename.log"
    grep -q "$marker" "$out/$basename.log"
    "$adb" pull "$dest/input.ogg.pcm" "$out/$basename.pcm"
    if [[ -n $mode ]]; then
        python3 - "$file" "$out/$basename.pcm" <<'PY'
import subprocess
import sys
import numpy as np

decoded = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', sys.argv[1], '-f', 's16le', '-'])
reference = np.frombuffer(decoded, '<i2').reshape(-1, 2)
assert len(reference) == 4_800_000
reference = np.concatenate((reference[-62_667:], reference[:62_667])).astype('int32')
android = np.fromfile(sys.argv[2], '<i2').reshape(-1, 2)
assert android.shape == reference.shape
error = np.max(np.abs(android - reference))
print(sys.argv[1], len(android), 'frames across wrap, maximum absolute PCM16 error:', error)
assert error <= 2, 'PCM differs by more than two quantisation steps'
PY
    fi
done
