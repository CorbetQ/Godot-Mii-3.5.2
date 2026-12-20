"""One reproducible entry point. score.json and presets.json remain user-editable."""

import argparse, sys, subprocess
from pathlib import Path

p = argparse.ArgumentParser()
p.add_argument("--offline", action="store_true", help="Never download missing files")
args = p.parse_args()


def run(script, *params):
    subprocess.run([sys.executable, str(Path(__file__).with_name(script + ".py")), *params], check=True)


run("bank", *(["--offline"] if args.offline else []))
run("harmony")
run("cues")
run("render")
run("review")
run("check")
run("continuity")
run("takes")
run("tuning_test")
