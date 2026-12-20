#!/usr/bin/env bash
# Run only in a clean, disposable CI runner.
set -euo pipefail
: "${RUNNER_TEMP:?Use an ephemeral runner}"
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
echo "Installing Android 30 test image"
"$tools/sdkmanager" "system-images;android-30;default;x86_64" emulator platform-tools
echo no | "$tools/avdmanager" create avd --force --name plaza --package 'system-images;android-30;default;x86_64'
sdk="$ANDROID_HOME/build-tools/36.1.0"
keytool -genkeypair -keystore "$RUNNER_TEMP/test.p12" -storepass testonly -alias test -dname CN=CI -keyalg RSA -validity 2
"$sdk/apksigner" sign --ks "$RUNNER_TEMP/test.p12" --ks-pass pass:testonly --out "$RUNNER_TEMP/test.apk" android/build/outputs/apk/release/MiiPlaza-release-unsigned.apk
sudo chgrp "$(id -gn)" /dev/kvm
sudo chmod g+rw /dev/kvm
"$ANDROID_HOME/emulator/emulator" -avd plaza -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -skin 720x1480 -memory 2048 -no-metrics >"$RUNNER_TEMP/emu.log" 2>&1 &
trap 'adb emu kill || true' EXIT
timeout 240 adb wait-for-device
timeout 240 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1;do sleep 2;done'
adb shell wm density 320
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb install -r "$RUNNER_TEMP/test.apk"
python3 android/smoke.py "$RUNNER_TEMP/captures"
