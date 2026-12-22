#!/usr/bin/env bash
# الجولة النهائية: أوفلاين + ٣ لقطات لكل لعبة + تشخيص EGL/ANR
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p out; S=out/FINAL.txt; [ -f "$S" ] || : > "$S"
adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1 || true
adb shell svc wifi disable >/dev/null 2>&1 || true; adb shell svc data disable >/dev/null 2>&1 || true
sleep 4
adb shell 'ping -c 1 -W 3 8.8.8.8' >/dev/null 2>&1 && echo "⚠️ الشبكة شغالة" | tee -a "$S" || echo "✅ أوفلاين مؤكد" | tee -a "$S"
echo "GPU: $(adb shell dumpsys SurfaceFlinger 2>/dev/null | grep -m1 -i 'GLES' | tr -d '\r')" | tee -a "$S"

for f in apks/*.apk; do
  tag=$(basename "$f" .apk)
  pkg=$("$BT/aapt2" dump badging "$f" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  echo "════ $tag → $pkg" | tee -a "$S"
  adb uninstall "$pkg" > "out/$tag.log" 2>&1 || true
  adb install -r -g "$f" >> "out/$tag.log" 2>&1
  grep -q Success "out/$tag.log" && echo "   ✅ تثبيت أوفلاين" | tee -a "$S" || { echo "   ❌ تثبيت" | tee -a "$S"; continue; }
  adb logcat -c || true
  adb shell am start -n "$pkg/com.unity3d.player.UnityPlayerActivity" >> "out/$tag.log" 2>&1 || true
  for t in 25 50 75; do sleep 25; adb exec-out screencap -p > "out/${tag}_${t}s.png" 2>/dev/null || true; done
  adb logcat -d > "out/$tag.logcat.txt" || true
  echo "   سطور Unity=$(grep -c 'Unity   :' "out/$tag.logcat.txt" || true)" | tee -a "$S"
  grep -E "Unity   :|EGL|ANR in com|has died|FATAL|Abort message|LicenseClient" "out/$tag.logcat.txt" \
    | grep -v -E "Timeout \(2000" | tail -12 | sed 's/^/   /' | tee -a "$S"
done
exit 0
