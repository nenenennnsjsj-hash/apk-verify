#!/usr/bin/env bash
# مصفوفة الحالات الكاملة — أوفلاين/أونلاين، оригинала/المعدّل، تثبيت جديد/تحديث/تعارض
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
OUT=out; mkdir -p $OUT /tmp/splits
S=$OUT/MATRIX.txt; [ -f "$S" ] || : > "$S"
GPU=${GPU_LABEL:-unknown}
echo "════════ المصفوفة · GPU=$GPU · API $(adb shell getprop ro.build.version.sdk | tr -d '\r') ════════" | tee -a "$S"
echo "abis: $(adb shell getprop ro.product.cpu.abilist | tr -d '\r') · ram: $(adb shell cat /proc/meminfo | head -1 | tr -d '\r')" | tee -a "$S"

net_off () {
  adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1 || true
  adb shell svc wifi disable >/dev/null 2>&1 || true; adb shell svc data disable >/dev/null 2>&1 || true
  sleep 4
  if adb shell 'ping -c 1 -W 2 8.8.8.8' >/dev/null 2>&1; then echo "   ⚠️ الشبكة شغالة" | tee -a "$S"; else echo "   ✅ أوفلاين" | tee -a "$S"; fi
}
net_on () {
  adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1 || true
  adb shell svc wifi enable >/dev/null 2>&1 || true
  sleep 5
  if adb shell 'ping -c 1 -W 3 8.8.8.8' >/dev/null 2>&1; then echo "   ✅ أونلاين" | tee -a "$S"; else echo "   ⚠️ الشبكة مش راجعة" | tee -a "$S"; fi
}

# case_run <tag> <label> <pkg-hint> <install-cmd...>
case_run () {
  local tag=$1 label=$2 pkg=$3; shift 3
  local L=$OUT/$tag.log
  echo "──────── [$tag] $label" | tee -a "$S"
  adb uninstall "$pkg" >> "$L" 2>&1 || true
  adb uninstall "$pkg.mod" >> "$L" 2>&1 || true
  adb shell pm uninstall --user 0 "$pkg" >> "$L" 2>&1 || true
  "$@" >> "$L" 2>&1
  if ! grep -q Success "$L"; then
    echo "   ❌ تثبيت: $(grep -m1 -E 'Failure|Error' "$L" | head -c 160)" | tee -a "$S"; return
  fi
  echo "   ✅ تثبيت" | tee -a "$S"
  adb logcat -c >/dev/null 2>&1 || true
  adb shell am start -n "$pkg/com.unity3d.player.UnityPlayerActivity" >> "$L" 2>&1 || true
  sleep 20; adb exec-out screencap -p > $OUT/${tag}_20s.png 2>/dev/null || true
  local alive=1
  sleep 25
  adb shell pidof "$pkg" >/dev/null 2>&1 || alive=0
  adb exec-out screencap -p > $OUT/${tag}_45s.png 2>/dev/null || true
  adb logcat -d > $OUT/$tag.logcat.txt 2>/dev/null || true
  local nu; nu=$(grep -c 'Unity   :' $OUT/$tag.logcat.txt || true)
  echo "   حي45ث=$([ $alive -eq 1 ] && echo نعم || echo لأ) · سطورUnity=$nu" | tee -a "$S"
  grep -E "Unity   : (Company|Product|ApplicationInfo|SystemInfo CPU|Context)|EGL_BAD|ECL_BAD|Abort message|FATAL|AndroidRuntime: java|LicenseClient|no ES 3" $OUT/$tag.logcat.txt \
    | tail -8 | sed 's/^/      /' | tee -a "$S"
}

# تجهيز الأصل من الـbundles
prepare_raw () {
  [ -d /tmp/splits/ig ] || { mkdir -p /tmp/splits/ig /tmp/splits/sp
    unzip -q bundles/IdleGuy.apks -d /tmp/splits/ig 2>/dev/null || true
    unzip -q bundles/Spider.apks -d /tmp/splits/sp 2>/dev/null || true; }
}
install_v () { adb install -r -g "$1"; }
install_splits () { adb install-multiple -r -g "$1"/*.apk; }
prepare_raw

SP=$(ls apks/*Spider*.apk | head -1); IG=$(ls apks/*IdleGuy*.apk | head -1)

echo "═══ المرحلة ١: أوفلاين ═══" | tee -a "$S"; net_off
case_run "1_spider_ours_offline"   "سبرِت المعدّل · تثبيت جديد" com.rusergames.spiderfuser install_v "$SP"
case_run "2_spider_raw_offline"    "سبرِت الأصلي خام"           com.rusergames.spiderfuser install_splits /tmp/splits/sp
case_run "3_idle_ours_offline"     "Idle المعدّل"               com.heatherglade.idleguy  install_v "$IG"
case_run "4_idle_raw_offline"      "Idle الأصلي خام"            com.heatherglade.idleguy  install_splits /tmp/splits/ig
case_run "5_spider_update_offline" "سبرِت: تحديث فوق نسختنا"    com.rusergames.spiderfuser install_v "$SP"

echo "═══ المرحلة ٢: أونلاين ═══" | tee -a "$S"; net_on
case_run "6_spider_ours_online"    "سبرِت المعدّل · أونلاين"    com.rusergames.spiderfuser install_v "$SP"
case_run "7_idle_ours_online"      "Idle المعدّل · أونلاين"     com.heatherglade.idleguy  install_v "$IG"

echo "═══ المرحلة ٣: حالة التعارض ═══" | tee -a "$S"
adb uninstall com.rusergames.spiderfuser >/dev/null 2>&1 || true
adb install-multiple -r -g /tmp/splits/sp/*.apk >/dev/null 2>&1
adb install -r -g "$SP" > $OUT/8_conflict.log 2>&1
if grep -q Success $OUT/8_conflict.log; then echo "   8_تعارض: التحديث عدّى (نفس التوقيع)" | tee -a "$S"
else echo "   8_تعارض: $(grep -m1 Failure $OUT/8_conflict.log | head -c 150)" | tee -a "$S"; fi
exit 0
