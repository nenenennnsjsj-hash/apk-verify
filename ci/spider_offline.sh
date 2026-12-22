#!/usr/bin/env bash
# تركيز على سبرِت: تثبيت أوفلاين + ٣ لقطات (٢٠ث/٤٠ث/٦٠ث) + لوج مفلتر
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p out; S=out/SPIDER.txt; [ -f "$S" ] || : > "$S"
adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1 || true
adb shell svc wifi disable >/dev/null 2>&1 || true; adb shell svc data disable >/dev/null 2>&1 || true
sleep 4
adb shell 'ping -c 1 -W 3 8.8.8.8' >/dev/null 2>&1 && echo "⚠️ الشبكة شغالة" | tee -a "$S" || echo "✅ الشبكة مقطوعة" | tee -a "$S"
f=$(ls apks/*Spider*.apk 2>/dev/null | head -1)
pkg=$("$BT/aapt2" dump badging "$f" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
echo "الملف: $(basename "$f") → $pkg" | tee -a "$S"
adb uninstall "$pkg" > out/sp.log 2>&1 || true
adb install -r -g "$f" >> out/sp.log 2>&1; grep -q Success out/sp.log && echo "✅ تثبيت أوفلاين" | tee -a "$S" || { echo "❌ تثبيت" | tee -a "$S"; exit 0; }
adb logcat -c || true
adb shell am start -n "$pkg/com.unity3d.player.UnityPlayerActivity" >> out/sp.log 2>&1 || true
for t in 20 40 60; do
  sleep 20
  adb exec-out screencap -p > "out/spider_${t}s.png" 2>/dev/null || true
  alive=$(adb shell pidof "$pkg" | tr -d '\r')
  echo "t=${t}s حي=$([ -n "$alive" ] && echo نعم || echo لأ)" | tee -a "$S"
done
adb logcat -d > out/spider.logcat.txt || true
echo "-- سطور Unity: $(grep -c 'Unity   :' out/spider.logcat.txt || true)" | tee -a "$S"
echo "-- LicenseClient:" | tee -a "$S"
grep "LicenseClient" out/spider.logcat.txt | tail -5 | sed 's/^/   /' | tee -a "$S"
echo "-- أخطاء:" | tee -a "$S"
grep -E "FATAL|SIGABRT|AndroidRuntime: java|Exception" out/spider.logcat.txt | grep -v -E "TimeoutException|GoogleHttp|Icing|precheck" | head -8 | sed 's/^/   /' | tee -a "$S"
pkill -f qemu-system 2>/dev/null || true
exit 0
