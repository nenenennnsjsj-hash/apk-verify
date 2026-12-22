#!/usr/bin/env bash
# تثبيت + تشغيل + مراقبة 90 ثانية + logcat + سكرين شوت
set -u
DIR=${1:-apks}
mkdir -p out
S=out/SUMMARY.txt; [ -f "$S" ] || : > "$S"
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)
adb shell settings put global verifier_verify_adb_installs 0 || true
echo "══ [$DIR] الجهاز: $(adb shell getprop ro.product.cpu.abilist | tr -d '\r') · SDK $(adb shell getprop ro.build.version.sdk | tr -d '\r')" | tee -a "$S"

for f in "$DIR"/*.apk; do
  name=$(basename "$f" .apk)
  pkg=$("$BT/aapt2" dump badging "$f" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  echo "════ [$DIR] $name → $pkg" | tee -a "$S"
  # شيل أي نسخة قديمة بتوقيع مختلف (ده كان بيعمل UPDATE_INCOMPATIBLE)
  adb uninstall "$pkg" >> "out/$name.install.log" 2>&1 || true
  adb uninstall "$pkg.mod" >> "out/$name.install.log" 2>&1 || true
  adb shell pm uninstall --user 0 "$pkg" >> "out/$name.install.log" 2>&1 || true
  adb install -r -g "$f" >> "out/$name.install.log" 2>&1
  if ! grep -q "Success" "out/$name.install.log"; then
    echo "   ❌ فشل التثبيت:" | tee -a "$S"
    tail -4 "out/$name.install.log" | sed 's/^/   /' | tee -a "$S"
    continue
  fi
  echo "   ✅ التثبيت نجح" | tee -a "$S"
  act=$(adb shell cmd package resolve-activity --brief "$pkg" 2>/dev/null | tail -1 | tr -d '\r')
  adb logcat -c || true
  if [ -n "$act" ]; then adb shell am start -n "$act" >> "out/$name.install.log" 2>&1 || true; fi
  alive=1
  for i in 1 2 3 4 5 6; do
    sleep 15
    if ! adb shell pidof "$pkg" >/dev/null 2>&1; then alive=0; echo "   💀 مات عند ${i}×15 ثانية" | tee -a "$S"; break; fi
  done
  adb exec-out screencap -p > "out/$name.png" 2>/dev/null || true
  adb logcat -d > "out/$name.logcat.txt" || true
  pid=$(adb shell pidof "$pkg" | tr -d '\r')
  nu=$(grep -c " I Unity " "out/$name.logcat.txt" || true)
  echo "   حي=$([ $alive -eq 1 ] && echo نعم || echo لأ) pid=${pid:-—} · سطور Unity=$nu" | tee -a "$S"
  grep -E "FATAL|SIGABRT|SIGSEGV|UnsatisfiedLink|Resources\\\$NotFound| I Unity | AndroidRuntime: java" \
    "out/$name.logcat.txt" | head -16 | sed 's/^/   /' | tee -a "$S"
done
exit 0
