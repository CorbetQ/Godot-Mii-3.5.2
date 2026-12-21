#!/usr/bin/env bash
# Run only in a clean, disposable CI runner.
set -euo pipefail
: "${RUNNER_TEMP:?Use an ephemeral runner}"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
echo "Installing Android 30 test image"
"$tools/sdkmanager" "system-images;android-30;default;x86_64" emulator platform-tools
# New SDK managers and the emulator may choose different XDG homes.
# Keep both files together in this job's private directory, independent of HOME.
export ANDROID_AVD_HOME="$RUNNER_TEMP/plaza-avd"
dir="$ANDROID_AVD_HOME/plaza.avd"
mkdir -p "$dir"
cat > "$ANDROID_AVD_HOME/plaza.ini" <<EOF
avd.ini.encoding=UTF-8
path=$dir
target=android-30
EOF
cat > "$dir/config.ini" <<EOF
AvdId = plaza
abi.type = x86_64
hw.cpu.arch = x86_64
hw.cpu.ncore = 2
hw.ramSize = 2048
hw.lcd.height = 1480
hw.lcd.width = 720
hw.lcd.density = 320
hw.keyboard = yes
hw.gpu.enabled = yes
hw.gpu.mode = swiftshader_indirect
image.sysdir.1 = system-images/android-30/default/x86_64/
disk.dataPartition.size = 5368709120
tag.id = default
showDeviceFrame = no
EOF
"$ANDROID_HOME/emulator/emulator" -list-avds | grep -Fx plaza
: "${SIGNED_APK:?Missing verified release APK}"
test -s "$SIGNED_APK"
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends python3-pil libpulse0 libx11-xcb1 libnss3 libgl1 libxkbcommon0 libxcomposite1 libxcursor1 libxi6 libxkbfile1
sudo chgrp "$(id -gn)" /dev/kvm
sudo chmod g+rw /dev/kvm
adb start-server
"$ANDROID_HOME/emulator/emulator" -accel-check
"$ANDROID_HOME/emulator/emulator" -avd plaza -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -skin 720x1480 -memory 2048 -no-metrics >"$RUNNER_TEMP/emu.log" 2>&1 &
emulator_pid=$!
report() {
    timeout 10 adb logcat -d -t 2000 2>/dev/null | grep -E "FATAL EXCEPTION| E AndroidRuntime|Fatal signal| E Plaza" | tail -40 || true
    timeout 10 adb emu kill || true
    tail -12 "$RUNNER_TEMP/emu.log" || true

}
trap report EXIT
echo "Waiting for Android"
for i in {1..100}; do
    kill -0 "$emulator_pid" || { tail -50 "$RUNNER_TEMP/emu.log"; exit 1; }
    if timeout 4 adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; then break; fi
    if ((i%10 == 0)); then tail -4 "$RUNNER_TEMP/emu.log"; fi
    sleep 2
done
timeout 8 adb shell getprop sys.boot_completed | grep -q 1
echo "Android ready"
timeout 20 adb root || true
timeout 30 adb wait-for-device
adb shell wm density 320
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
# Both APKs bear the original release certificate.
curl --max-time 120 --fail -L --retry 3 "https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v3.0.1/MiiPlaza-3.0.1.apk" -o "$RUNNER_TEMP/prior.apk"
echo "85e1b89bf0cf083bf02dbf35490b354ac30005411017139e2326235f2f0ea152  $RUNNER_TEMP/prior.apk" | sha256sum -c -
timeout 90 adb install --no-streaming -r "$RUNNER_TEMP/prior.apk"
mkdir -p "$RUNNER_TEMP/captures"
measure() {
    timeout 45 adb shell am start -W -n fr.corbetq.plaza/.MainActivity
    # The activity can be interactive before SwiftShader finishes compiling
    # a cold portrait. Only measure a complete frame in both versions.
    /usr/bin/python3 - "$RUNNER_TEMP/captures/$1.png" <<'PYTHON'
import io, pathlib, subprocess, sys, time
from PIL import Image
start = time.monotonic()
while time.monotonic() - start < 70:
    data = subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=15)
    pathlib.Path(sys.argv[1]).write_bytes(data)
    im = Image.open(io.BytesIO(data)).convert("RGB")
    im.thumbnail((180,370))
    if sum(1 for r,g,b in im.getdata() if r>g+15 and g>b+17 and g>84)>100:
        print(sys.argv[1], "portrait visible", round(time.monotonic()-start,1), "s après am start")
        break
    time.sleep(1)
else:
    raise RuntimeError("Premier portrait absent après 70 s")
PYTHON
    sleep 2
    adb shell dumpsys meminfo fr.corbetq.plaza > "$RUNNER_TEMP/captures/$1-memory.txt"
    adb shell dumpsys SurfaceFlinger --list | grep -i 'SurfaceView.*fr.corbetq.plaza' | head -1 > "$RUNNER_TEMP/layer" || true
    layer=$(tr -d '\r' < "$RUNNER_TEMP/layer")
    if [[ -n "$layer" ]]; then
        adb shell "dumpsys SurfaceFlinger --latency '$layer'" > "$RUNNER_TEMP/start-$1" || true
    fi
    adb shell 'pid=$(pidof fr.corbetq.plaza); for x in 1 2; do cat /proc/uptime; cat /proc/$pid/stat; test "$x" = 2 || sleep 10; done' > "$RUNNER_TEMP/captures/$1-cpu.txt" || true
    if [[ -n "$layer" ]]; then
        adb shell "dumpsys SurfaceFlinger --latency '$layer'" > "$RUNNER_TEMP/stop-$1" || true
        stamp=$(awk 'NF==3 && $1~/^[0-9]+$/ && $1>0 {if($1>t)t=$1} END{printf "%.0f", t+0}' "$RUNNER_TEMP/start-$1")
        awk -v since="$stamp" -v version="$1" 'NF==3 && $1~/^[0-9]+$/ && $1>since {n++} END{if(since>0)print version, "new SurfaceView timestamps in 10 s (128 max)", n+0}' "$RUNNER_TEMP/stop-$1"
    fi
    adb shell am force-stop fr.corbetq.plaza
}
measure baseline
timeout 90 adb install --no-streaming -r "$SIGNED_APK"
measure v3
bash android/test-cinema.sh
/usr/bin/python3 android/smoke.py "$RUNNER_TEMP/captures"
/usr/bin/python3 android/test-music.py "$RUNNER_TEMP/captures"
