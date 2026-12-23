#!/usr/bin/env bash
# ينشئ AVD بـGPU مفعّل (السبب الجذري: config.ini بيطلع hw.gpu.enabled=no)
set -eu
GPU_MODE=${1:-swiftshader_indirect}
API=${2:-34}
IMG=${3:-google_apis}
NAME=${4:-testavd}
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
SDKM=$(ls -d "$SDK"/cmdline-tools/*/bin 2>/dev/null | head -1)
export PATH="$SDKM:$PATH"
echo yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager "system-images;android-${API};${IMG};x86_64" >/dev/null 2>&1 || true
echo no | avdmanager create avd -n "$NAME" -k "system-images;android-${API};${IMG};x86_64" -d pixel_6 --force >/dev/null 2>&1
CFG=$HOME/.android/avd/$NAME.avd/config.ini
sed -i 's/^hw.gpu.enabled=.*/hw.gpu.enabled=yes/' "$CFG" || true
grep -q '^hw.gpu.enabled' "$CFG" || echo 'hw.gpu.enabled=yes' >> "$CFG"
sed -i "s/^hw.gpu.mode=.*/hw.gpu.mode=${GPU_MODE}/" "$CFG" || true
grep -q '^hw.gpu.mode' "$CFG" || echo "hw.gpu.mode=${GPU_MODE}" >> "$CFG"
sed -i 's/^hw.ramSize=.*/hw.ramSize=4096/' "$CFG" || true
grep -q '^hw.ramSize' "$CFG" || echo 'hw.ramSize=4096' >> "$CFG"
echo "── AVD $NAME:"; grep -E "hw.gpu|hw.ramSize" "$CFG"
