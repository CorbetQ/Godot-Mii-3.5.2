#!/usr/bin/env bash
# Build time only. Standalone CPU runtime and models, no Play Services.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p libs
for module in litert litert-api; do
    file="$module-1.4.0.aar"
    if [[ ! -f "libs/$file" ]]; then
        curl -fsSL --retry 3 "https://dl.google.com/dl/android/maven2/com/google/ai/edge/litert/$module/1.4.0/$file" -o "libs/$file"
    fi
done
sha256sum -c <<'HASHES'
54b567572cb2d1295571c785198f87597809cbf22d6cb8acfeac23869041887d  libs/litert-1.4.0.aar
6308d3789d7905d36f7aa98111295dde3e57f094f16b76794d5c41f1e1919865  libs/litert-api-1.4.0.aar
b4578f35940bf5a1a655214a1cce5cab13eba73c1297cd78e1a04c2380b0152f  src/main/res/raw/face_detector.tflite
c7d54204ce0448474c7f3fa9af494787c0965cbdd6f20fc72867e43046bd43d5  src/main/res/raw/face_landmarks_detector.tflite
2628cf3ce5f695f604cbea2841e00befcaa3624bf80caf3664bef2656d59bf84  src/main/res/raw/hair_segmenter.tflite
HASHES
