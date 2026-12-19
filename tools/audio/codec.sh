#!/usr/bin/env bash
# Run only on an explicitly selected test AVD.
set -euo pipefail
: "${ANDROID_SERIAL:?select your emulator with ANDROID_SERIAL}"
: "${PLAZA_BANK:?set the bank directory}"
cd "$(dirname "$0")"
sdk=$ANDROID_HOME/platforms/android-36/android.jar
probe="$PLAZA_BANK/probe"
mkdir -p "$probe"
javac -source 8 -target 8 -cp "$sdk" -d "$probe" CodecProbe.java
"$ANDROID_HOME/build-tools/36.1.0/d8" --min-api 26 --lib "$sdk" --output "$probe/probe.jar" "$probe/CodecProbe.class"
remote=$(adb shell mktemp -d /data/local/tmp/mii.XXXXXX | tr -d '\r')
[[ "$remote" == /data/local/tmp/mii.* ]]
adb push "$probe/probe.jar" "$PLAZA_BANK"/share_*-*.ogg "$remote/" >/dev/null
adb shell "cd $remote && CLASSPATH=$remote/probe.jar app_process /system/bin CodecProbe *.ogg" | tee "$probe/log"
for track in "$PLAZA_BANK"/share_*-*.ogg; do
 adb pull "$remote/$(basename "$track").pcm" "$probe/" >/dev/null
done
adb shell "rm -f $remote/*.ogg $remote/*.pcm $remote/probe.jar && rmdir $remote"
