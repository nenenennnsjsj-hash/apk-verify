#!/usr/bin/env bash
# يفصل السبب: توقيع؟ ولا دمج/إعادة ضغط؟
#  A) الأصل الخام (توقيعه الأصلي) — مرجع
#  B) نفس الـsplits بس موقّعة بمفتاحنا — لو كراش ⇒ التوقيع هو السبب
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p out signed
S=out/SPLITS.txt; [ -f "$S" ] || : > "$S"
keytool -genkeypair -keystore /tmp/c.jks -storepass test123 -keypass test123 -alias t \
  -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=C" >/dev/null 2>&1 || true

run_case () {  # $1=tag  $2=dir
  local tag=$1 dir=$2 pkg act L=out/$tag.log
  pkg=$("$BT/aapt2" dump badging "$dir/base.apk" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  echo "════ $tag → $pkg" | tee -a "$S"
  adb uninstall "$pkg" >> "$L" 2>&1 || true
  adb install-multiple -r -g "$dir"/*.apk >> "$L" 2>&1
  grep -q Success "$L" && echo "   ✅ تثبيت" | tee -a "$S" || { echo "   ❌ تثبيت فشل" | tee -a "$S"; tail -2 "$L" | sed 's/^/   /' | tee -a "$S"; return; }
  act=$(adb shell cmd package resolve-activity --brief "$pkg" 2>/dev/null | tail -1 | tr -d '\r')
  adb logcat -c || true
  [ -n "$act" ] && adb shell am start -n "$act" >> "$L" 2>&1
  sleep 45
  adb logcat -d > "out/$tag.logcat.txt" || true
  if adb shell pidof "$pkg" >/dev/null 2>&1; then echo "   ✅ حي" | tee -a "$S"; else echo "   💀 مات" | tee -a "$S"; fi
  echo "   سطور Unity=$(grep -c 'Unity   :' "out/$tag.logcat.txt" || true)" | tee -a "$S"
  grep -E "Abort message|FATAL|SIGABRT" "out/$tag.logcat.txt" | head -3 | sed 's/^/   /' | tee -a "$S"
}

for bundle in bundles/*.apks; do
  tag=$(basename "$bundle" .apks | tr ' ' '_')
  rm -rf /tmp/o && mkdir -p /tmp/o/raw /tmp/o/signed && unzip -q "$bundle" -d /tmp/o/raw
  cp /tmp/o/raw/*.apk /tmp/o/signed/ 2>/dev/null
  for a in /tmp/o/signed/*.apk; do
    "$BT/zipalign" -f -p 4 "$a" "$a.al" >/dev/null 2>&1
    "$BT/apksigner" sign --ks /tmp/c.jks --ks-pass pass:test123 --key-pass pass:test123 \
      --min-sdk-version 24 --out "$a.new" "$a.al" >/dev/null 2>&1 && mv "$a.new" "$a"
  done
  run_case "${tag}-RAW" /tmp/o/raw
  run_case "${tag}-RESIGNED" /tmp/o/signed
done
exit 0
