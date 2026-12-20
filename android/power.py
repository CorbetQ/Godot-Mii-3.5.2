"""Measure a foreground session via authorized ADB, without root or device changes."""
import argparse
import json
import re
import subprocess
import time

PACKAGE = "fr.corbetq.plaza"


def field(pattern, body):
    match = re.search(pattern, body, re.M)
    return int(match.group(1).replace(",", "")) if match else None


def battery(text):
    powered = re.findall(r"^\s*\w+ powered:\s*(true|false)", text, re.M | re.I)
    plugged = any(item.lower() == "true" for item in powered) if powered else None
    return {
        "plugged": plugged,
        "temperature_tenths_C": field(r"^\s*temperature:\s*(-?\d+)", text),
        "charge_uAh": field(r"^\s*Charge counter:\s*(\d+)", text),
    }


def snapshot():
    def shell(*args):
        return subprocess.check_output(["adb", "shell", *args], timeout=30, text=True)
    windows = shell("dumpsys", "window", "windows")
    if not any(PACKAGE in line and "mCurrentFocus" in line for line in windows.splitlines()):
        focus = shell("dumpsys", "activity", "activities")
        if not any(PACKAGE in line and "ResumedActivity" in line for line in focus.splitlines()):
            raise SystemExit("Garde Mii Plaza au premier plan sur le même écran.")
    memory = shell("dumpsys", "meminfo", PACKAGE)
    result = battery(shell("dumpsys", "battery"))
    result["pss_KiB"] = field(r"^\s*TOTAL(?: PSS:)?\s+([0-9,]+)", memory)
    result["pid"] = shell("pidof", PACKAGE).strip()
    return result


def discharge(samples):
    if any(s["plugged"] is not False for s in samples):
        return None
    if len({s["pid"] for s in samples}) != 1:
        return None
    first, last = samples[0]["charge_uAh"], samples[-1]["charge_uAh"]
    if not first or not last or last >= first:
        return None
    return (first - last) / 1000


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seconds", type=int, default=600)
    args = parser.parse_args()
    if args.seconds < 30:
        parser.error("Le relevé doit durer au moins 30 secondes.")
    started = time.monotonic()
    samples = []
    while True:
        s = snapshot()
        elapsed = time.monotonic() - started
        s["elapsed_seconds"] = round(elapsed, 2)
        samples.append(s)
        if elapsed >= args.seconds:
            break
        time.sleep(min(60, args.seconds - elapsed))
    print(json.dumps({"device_discharge_mAh": discharge(samples), "samples": samples}, indent=2))


if __name__ == "__main__":
    main()
