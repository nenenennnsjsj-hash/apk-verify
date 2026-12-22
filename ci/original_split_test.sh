#!/usr/bin/env bash
# الاختبار الحاسم: الأصل الخام (بنفس توقيعه الأصلي، من غير أي إعادة توقيع)
# يتثبت كـsplit install على المحاكي — هل بيشتغل ولا بيموت؟
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p out signed
S=out/SUMMARY.txt
[ -f "$S" ] || echo "══════ الاختبار الحاسم: الأصل الخام ══════" > "$S"

for bundle in bundles/*.apks; do
  tag=$(basename "$bundle" .apks | tr ' ' '_')
  rm -rf /tmp/x && mkdir -p /tmp/x && unzip -q "$bundle" -d /tmp/x
  base=$(ls /tmp/x/base.apk 2>/dev/null | head -1)
  [ -z "$base" ] && { echo "مفيش base في $bundle" | tee -a "$S"; continue; }
  pkg=$("$BT/aapt2" dump badging "$base" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  echo "════ [خام] $tag → $pkg" | tee -a "$S"
  # ١) شيل أي نسخة متثبتة (توقيع مختلف) عشان UPDATE_INCOMPATIBLE
  adb uninstall "$pkg" >> "out/$tag.install.log" 2>&1 || true
  adb uninstall "$pkg.mod" >> "out/$tag.install.log" 2>&1 || true
  # ٢) تثبيت الأصل زي ما هو
  adb install-multiple -r -g /tmp/x/*.apk >> "out/$tag.install.log" 2>&1
  rc=$?
  echo "   تثبيت rc=$rc" | tee -a "$S"; tail -2 "out/$tag.install.log" | sed 's/^/   /' | tee -a "$S"
  # ٣) إطلاق + مراقبة 90 ثانية
  adb shell am force-stop "$pkg" >/dev/null 2>&1 || true
  adb logcat -c || true
  adb shell am start -n "$pkg/com.unity3d.player.UnityPlayerActivity" >> "out/$tag.install.log" 2>&1 || true
  for i in 1 2 3 4 5 6; do
    sleep 15
    if ! adb shell pidof "$pkg" >/dev/null 2>&1; then echo "   💀 العملية ماتت عند ${i}×15ث" | tee -a "$S"; break; fi
  done
  adb exec-out screencap -p > "out/$tag.png" 2>/dev/null || true
  adb logcat -d > "out/$tag.logcat.txt" || true
  pid=$(adb shell pidof "$pkg" | tr -d '\r')
  nu=$(grep -c " I Unity " "out/$tag.logcat.txt" || true)
  echo "   حي=$([ -n "$pid" ] && echo نعم || echo لأ) · سطور Unity=$nu" | tee -a "$S"
  grep -E "FATAL|SIGABRT|Unity   :|Resources\\\$NotFound" "out/$tag.logcat.txt" | tail -14 | sed 's/^/   /' | tee -a "$S"
done
exit 0
