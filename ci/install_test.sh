#!/usr/bin/env bash
# تثبيت + تشغيل + logcat + سكرين شوت على المحاكي
set -u
DIR=${1:-apks}
mkdir -p out
S=out/SUMMARY.txt; : >> "$S"
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)
adb shell settings put global verifier_verify_adb_installs 0 || true
echo "الجهاز: $(adb shell getprop ro.product.cpu.abilist | tr -d '\r')" | tee -a "$S"
echo "SDK: $(adb shell getprop ro.build.version.sdk | tr -d '\r')" | tee -a "$S"

for f in "$DIR"/*.apk; do
  name=$(basename "$f" .apk)
  pkg=$("$BT/aapt2" dump badging "$f" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  echo "════ [$DIR] $name → $pkg" | tee -a "$S"
  adb install -r -g "$f" > "out/$name.install.log" 2>&1
  rc=$?
  if [ $rc -ne 0 ]; then
    echo "   ❌ فشل التثبيت:" | tee -a "$S"
    cat "out/$name.install.log" | tee -a "$S"
    continue
  fi
  echo "   ✅ التثبيت نجح" | tee -a "$S"
  adb logcat -c || true
  adb shell am start -n "$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')" >> "out/$name.install.log" 2>&1 || \
    adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >> "out/$name.install.log" 2>&1 || true
  sleep 30
  adb exec-out screencap -p > "out/$name.png" || true
  adb logcat -d > "out/$name.logcat.txt" || true
  pid=$(adb shell pidof "$pkg" | tr -d '\r')
  if [ -n "$pid" ]; then echo "   ✅ شغّال (pid=$pid)" | tee -a "$S"; else echo "   ⚠️ مش شغّال" | tee -a "$S"; fi
  echo "   -- أهم اللوجات --" | tee -a "$S"
  grep -iE "FATAL|AndroidRuntime|UnsatisfiedLink|pairip|licen|SIGSEGV|crash" "out/$name.logcat.txt" | head -25 | tee -a "$S"
done
exit 0
