"""Regression test on the disposable Android 11 AVD created by emulator.sh.

Simulates a returning user who already chose a personal track. The fixture
uses the bundled bass stem in the same private file format as importTrack.
Use Android's actual reset controls and require real playback callbacks
rather than trusting a toast. No output device or microphone is needed.
"""
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET


PACKAGE = "fr.corbetq.plaza"
TRACK = f"/data/user/0/{PACKAGE}/files/personal.track"
TITLE = "PlazaCI-Basse"
TAG = "log.tag.PlazaAudio"


def adb(*args):
    return subprocess.check_output(["adb", *args], timeout=35).decode().strip()


def require(value, message):
    if not value:
        raise RuntimeError(message)


def nodes():
    raw = adb("exec-out", "uiautomator", "dump", "/dev/tty")
    if "<hierarchy" not in raw or "</hierarchy>" not in raw:
        return []
    tree = ET.fromstring(raw[raw.index("<hierarchy"):raw.index("</hierarchy>") + 12])
    return [node for node in tree.iter("node") if node.get("package") == PACKAGE]


def find(label, tap=False):
    for attempt in range(7):
        time.sleep(0.7)
        controls = nodes()
        for node in controls:
            name = node.get("content-desc", "") or node.get("text", "")
            if label.casefold() not in name.casefold():
                continue
            if not tap:
                return
            if node.get("clickable") == "true" and name.casefold().startswith(label.casefold()):
                left, top, right, bottom = map(int, re.findall(r"\d+", node.get("bounds")))
                adb("shell", "input", "tap", str((left+right)//2), str((top+bottom)//2))
                return
        if attempt in (2, 4) and controls and label not in ("Réglages", "Rétablir"):
            adb("shell", "input", "swipe", "360", "1060", "360", "510", "400")
    raise AssertionError(f"Commande introuvable — {label}")


def logs(pid):
    return adb("logcat", "-d", "--pid", pid, "-s", "PlazaAudio:D")


def playing(pid, pattern):
    for _ in range(24):
        if re.search(pattern, logs(pid)):
            return
        time.sleep(0.5)
    raise AssertionError("Aucune preuve de lecture pour " + pattern)


def snapshot(out, step, pid):
    # Keep only the test process's player state and the transport markers.
    state = adb("shell", "dumpsys", "audio")
    players = [line for line in state.splitlines() if f"/{pid} " in line]
    markers = [line for line in logs(pid).splitlines()
               if any(key in line for key in ("personal_playing", "home_playing reduced=", "score_playing mode="))]
    (out / f"musique-{step}.txt").write_text("\n".join(players + markers) + "\n")
    (out / f"musique-{step}.png").write_bytes(
        subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=35))


def run(out):
    require("RUNNER_TEMP" in os.environ, "Utiliser l’émulateur CI jetable.")
    require(Path(os.environ.get("ANDROID_AVD_HOME", "")).resolve()
            == (Path(os.environ["RUNNER_TEMP"]) / "plaza-avd").resolve(), "AVD de test requis.")
    require(adb("get-serialno").startswith("emulator-")
            and any(adb("shell", "getprop", key) == "1" for key in ("ro.kernel.qemu", "ro.boot.qemu"))
            and adb("shell", "getprop", "ro.build.version.sdk") == "30",
            "Android 11 sur émulateur requis.")
    require(adb("shell", "id", "-u") == "0", "L’émulateur CI nécessite adb root.")
    require(adb("shell", f"test ! -e {TRACK} && echo yes") == "yes",
            "Une piste est déjà présente. Arrêt sans modification.")
    out.mkdir(parents=True, exist_ok=True)
    asset = Path(__file__).resolve().parents[1] / "mobile/art/hand/share_bass.ogg"
    audio = asset.read_bytes()
    require(audio.startswith(b"OggS"), "Piste d’essai absente.")
    owner = adb("shell", f"stat -c %u:%g /data/user/0/{PACKAGE}")
    require(re.fullmatch(r"[1-9]\d{4,}:[1-9]\d{4,}", owner), "Compte Android de test absent.")
    previous = adb("shell", "getprop", TAG)
    adb("shell", "am", "force-stop", PACKAGE)
    try:
        adb("shell", "setprop", TAG, "D")
        with tempfile.TemporaryDirectory() as tmp:
            sample = Path(tmp) / "personal.track"
            sample.write_bytes(TITLE.encode() + b"\n" + audio)
            adb("push", str(sample), TRACK)
        adb("shell", f"chown {owner} {TRACK} && chmod 600 {TRACK} && restorecon {TRACK}")
        adb("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")
        pid = adb("shell", "pidof", PACKAGE)
        require(pid.isdigit(), "Processus Mii Plaza indisponible.")
        playing(pid, r"personal_playing")
        require("home_playing reduced=" not in logs(pid), "Deux sources musicales au démarrage.")
        # Test audio changes from a fully displayed home, as in the smoke test.
        subprocess.run([sys.executable, str(Path(__file__).with_name("await-portrait.py")),
                        str(out / "accueil-musique.png")], timeout=92, check=True)
        find("Réglages", tap=True)
        find("Musique et sons", tap=True)
        # Visit the room before scrolling to the personal track further down.
        find("Musiques de Mii Plaza", tap=True)
        find("Préparation", tap=True)
        playing(pid, r"score_playing mode=2 ")
        find("Visage", tap=True)
        playing(pid, r"score_playing mode=11 ")
        snapshot(out, "lecteur", pid)
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        playing(pid, r"score_playing mode=11 [\s\S]*personal_playing")
        find(TITLE)
        snapshot(out, "personnelle", pid)
        require(adb("shell", f"test -f {TRACK} && echo yes") == "yes",
                "La préécoute a supprimé la piste personnelle.")
        find("Reprendre la musique d’origine", tap=True)
        find("Rétablir", tap=True)
        playing(pid, r"home_playing reduced=true frame=480 ")
        find("Chassé-croisé")
        require(adb("shell", f"test ! -e {TRACK} && echo yes") == "yes",
                "La copie de la piste personnelle existe encore.")
        snapshot(out, "origine", pid)
        print("MUSIC_OK — MediaPlayer en lecture, rétablissement confirmé, lecture du socle sur AudioTrack.")
    finally:
        adb("shell", f'if [ -f {TRACK} ] && [ "$(head -n 1 {TRACK})" = "{TITLE}" ]; then rm {TRACK}; fi')
        adb("shell", f"setprop {TAG} {shlex.quote(previous)}")


if __name__ == "__main__":
    run(Path(sys.argv[1]))
