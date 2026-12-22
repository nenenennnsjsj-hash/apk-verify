#!/usr/bin/env bash
# install_test.sh — يتشغّل جوه الـworkflow على محاكي أندرويد arm64
# بيثبّت كل APK، يفتحه، ياخد سكرين شوت وlogcat، ويكتب نتيجة PASS/FAIL
set -u
mkdir -p out
SUMMARY=out/SUMMARY.txt
: > "$SUMMARY"

adb shell settings put global verifier_verify_adb_installs 0 || true
adb shell settings put global package_verifier_enable 0 || true

for f in apks/*.apk; do
  name=$(basename "$f" .apk)
  echo "════════════════════════════════════════" | tee -a "$SUMMARY"
  echo "== $name  ($(stat -c%s "$f" 2>/dev/null || stat -f%z "$f") بايت)" | tee -a "$SUMMARY"

  adb install -r -g "$f" > "out/$name.install.log" 2>&1
  rc=$?
  if [ $rc -ne 0 ]; then
    echo "   ❌ التثبيت فشل (rc=$rc)" | tee -a "$SUMMARY"
    cat "out/$name.install.log" | tee -a "$SUMMARY"
    continue
  fi
  echo "   ✅ التثبيت نجح" | tee -a "$SUMMARY"

  pkg=$(adb shell pm list packages | sed 's/package://' | grep -i 'mod$' | head -1)
  echo "   الباكدج: $pkg" | tee -a "$SUMMARY"

  adb logcat -c || true
  adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >> "out/$name.install.log" 2>&1 || true
  sleep 25

  shot="out/$name.png"
  adb exec-out screencap -p > "$shot" || true
  adb logcat -d > "out/$name.logcat.txt" || true

  running=$(adb shell pidof "$pkg" || true)
  if [ -n "$running" ]; then
    echo "   ✅ التطبيق شغّال (pid=$running)" | tee -a "$SUMMARY"
  else
    echo "   ⚠️ التطبيق مش شغّال بعد ٢٥ ثانية — شوف logcat" | tee -a "$SUMMARY"
  fi

  # أهم أخطاء الاتش
  grep -iE "FATAL|AndroidRuntime|SIGSEGV|UnsatisfiedLink|ClassNotFound|pairip|licen" "out/$name.logcat.txt" \
      | head -40 | tee -a "$SUMMARY"
done

echo "════════════════════════════════════════" | tee -a "$SUMMARY"
adb shell pm list packages | grep -i mod | tee -a "$SUMMARY" || true
exit 0
