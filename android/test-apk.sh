#!/usr/bin/env bash
# Run UI tests against the exported project, without access to the editor's
# source folder or the developer's avatar library. Requires a GL display.
set -euo pipefail
cd "$(dirname "$0")"
engine="${GODOT:-godot}"
apk="${1:-build/outputs/apk/release/MiiPlaza-release-unsigned.apk}"
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
unzip -qo "$apk" 'assets/*' -d "$test_dir"
(cd "$test_dir/assets" && zip -n .pack -qr ../project.zip .)
export PLAZA_TEST=1
for suite in music share_music wardrobe smoke touch layout photos silhouettes library_updates plaza130 plaza139 arrivals friends keyframes preferences journeys vision evolution materials lighting profiles console_styles local_share plaza_lod accessories guide handbook technical lab storage model explorer; do
    XDG_DATA_HOME="$test_dir/$suite" timeout 180 "$engine" --audio-driver Dummy \
        --resolution 432x768 --main-pack "$test_dir/project.zip" --script "$PWD/../mobile/tests/$suite.gd"
done
