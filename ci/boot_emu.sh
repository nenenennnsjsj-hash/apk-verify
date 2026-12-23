#!/usr/bin/env bash
# إقلاع يدوي كامل: AVD بـGPU مفعّل + إيموليتور تحت سيطرتنا (مش الأكشن)
set -uo pipefail
GPU_MODE=${GPU_MODE:-angle_indirect}
API=${API:-34}
IMG=${IMG:-google_apis}
NAME=${AVD_NAME:-probe}
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
export PATH="$SDK/platform-tools:$SDK/emulator:$PATH"
mkdir -p out
echo "── SDK=$SDK"
command -v avdmanager || true
AVDM=$(command -v avdmanager 2>/dev/null || find "$SDK" -maxdepth 5 -name avdmanager -type f 2>/dev/null | head -1)
SDKM=$(command -v sdkmanager 2>/dev/null || find "$SDK" -maxdepth 5 -name sdkmanager -type f 2>/dev/null | head -1)
echo "── avdmanager=$AVDM"; echo "── sdkmanager=$SDKM"
[ -n "$AVDM" ] || { echo "❌ مفيش avdmanager"; exit 0; }
if [ -n "$SDKM" ]; then yes | "$SDKM" --licenses >/dev/null 2>&1 || true; "$SDKM" "system-images;android-${API};${IMG};x86_64" >/dev/null 2>&1 || true; fi
echo no | "$AVDM" create avd -n "$NAME" -k "system-images;android-${API};${IMG};x86_64" -d pixel_6 --force 2>&1 | tail -3
echo "── AVD home: ${ANDROID_AVD_HOME:-غير محدد} · SDK_HOME: ${ANDROID_SDK_HOME:-غير محدد}"
"$AVDM" list avd 2>&1 | head -12
CFG=$(find "$HOME" "${ANDROID_AVD_HOME:-/nonexistent}" "${ANDROID_SDK_HOME:-/nonexistent}" "$SDK" -maxdepth 7 -name config.ini -path "*avd*" 2>/dev/null | head -5 | grep -i "$NAME" | head -1)
[ -n "$CFG" ] || CFG=$("$AVDM" list avd 2>/dev/null | sed -n 's/.*Path: \(.*\)\/config.ini/\1\/config.ini/p' | head -1)
echo "── CFG=$CFG"
if [ -f "$CFG" ]; then
  sed -i 's/^hw.gpu.enabled=.*/hw.gpu.enabled=yes/' "$CFG"; grep -q '^hw.gpu.enabled' "$CFG" || echo 'hw.gpu.enabled=yes' >> "$CFG"
  sed -i "s/^hw.gpu.mode=.*/hw.gpu.mode=${GPU_MODE}/" "$CFG"; grep -q '^hw.gpu.mode' "$CFG" || echo "hw.gpu.mode=${GPU_MODE}" >> "$CFG"
  sed -i 's/^hw.ramSize=.*/hw.ramSize=4096/' "$CFG"; grep -q '^hw.ramSize' "$CFG" || echo 'hw.ramSize=4096' >> "$CFG"
  sed -i 's/^hw.lcd.density=.*/hw.lcd.density=420/' "$CFG" || true
  echo "── config:"; grep -E "hw.gpu|hw.ramSize|image.sysdir" "$CFG"
else
  echo "❌ مفيش config.ini"; exit 0
fi
echo "── إقلاع الإيموليتور ($GPU_MODE)..."
nohup "$SDK/emulator/emulator" -avd "$NAME" -no-window -no-audio -no-boot-anim -no-snapshot \
  -gpu "$GPU_MODE" -memory 4096 -cores 4 -accel on > out/emulator.log 2>&1 &
adb start-server >/dev/null 2>&1 || true
adb wait-for-device
for i in $(seq 1 90); do
  b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && { echo "── الإقلاع خلص بعد ${i}0 ثانية"; break; }
  sleep 10
done
echo "── حالة: $(adb shell getprop sys.boot_completed | tr -d '\r')"
sed -i "s|^#.*||" /dev/null 2>/dev/null || true
GPU_LABEL="${IMG}-API${API}-${GPU_MODE}-manual" bash ci/gpu_probe.sh || true
adb emu kill >/dev/null 2>&1 || true
exit 0
