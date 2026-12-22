#!/usr/bin/env bash
# اختبار الكنترول الحقيقي: نفس ملفات الأصل (base+splits) موقّعة بتوقيعنا
# وبتتثبّت كـsplit install — من غير أي دمج ولا تعديل.
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p out signed
S=out/SUMMARY.txt

keytool -genkeypair -keystore /tmp/c.jks -storepass test123 -keypass test123 -alias t \
  -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=Control" >/dev/null 2>&1 || true

for bundle in bundles/*.apks; do
  tag=$(basename "$bundle" .apks | tr ' ' '_')
  rm -rf /tmp/x && mkdir -p /tmp/x && unzip -q "$bundle" -d /tmp/x
  rm -rf signed/$tag && mkdir -p signed/$tag
  for a in /tmp/x/*.apk; do
    "$BT/zipalign" -f -p 4 "$a" "$a.al"
    "$BT/apksigner" sign --ks /tmp/c.jks --ks-pass pass:test123 --key-pass pass:test123 \
      --min-sdk-version 24 --out "signed/$tag/$(basename "$a")" "$a.al"
  done
  echo "════ [original splits] $tag" | tee -a "$S"
  adb install-multiple -r -g signed/$tag/*.apk > "out/$tag.install.log" 2>&1
  echo "   rc=$?" | tee -a "$S"; tail -3 "out/$tag.install.log" | tee -a "$S"
  pkg=$("$BT/aapt2" dump badging "signed/$tag/base.apk" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  echo "   pkg=$pkg" | tee -a "$S"
  adb logcat -c || true
  adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >> "out/$tag.install.log" 2>&1 || true
  sleep 30
  adb exec-out screencap -p > "out/$tag.png" || true
  adb logcat -d > "out/$tag.logcat.txt" || true
  pid=$(adb shell pidof "$pkg" | tr -d '\r')
  echo "   shghal=$pid" | tee -a "$S"
  grep -iE "FATAL|AndroidRuntime|Resources\\\$NotFound|UnsatisfiedLink|SIGABRT" "out/$tag.logcat.txt" | head -12 | tee -a "$S"
done
exit 0
