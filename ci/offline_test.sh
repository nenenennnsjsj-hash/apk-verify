#!/usr/bin/env bash
# اختبار أوفلاين: نطفي الشبكة تمامًا ونتأكد إنها مطفية، وبعدين نثبّت ونشغّل.
set -u
DIR=${1:-apks}
mkdir -p out
S=out/OFFLINE.txt; [ -f "$S" ] || : > "$S"
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)

echo "════════ اختبار الأوفلاين ════════" | tee -a "$S"
echo "-- تسريع/عتاد:" | tee -a "$S"
{ ls -l /dev/kvm 2>&1 | sed 's/^/   kvm: /'; } | tee -a "$S"
"$SDK"/emulator/emulator -accel-check 2>&1 | head -3 | sed 's/^/   accel: /' | tee -a "$S"
echo "   ram=$(adb shell cat /proc/meminfo | head -1 | tr -d '\r') · cores=$(adb shell nproc | tr -d '\r')" | tee -a "$S"
# ١) طفّي كل حاجة
adb shell cmd connectivity airplane-mode enable 2>/dev/null || adb shell settings put global airplane_mode_on 1 || true
adb shell svc wifi disable 2>/dev/null || true
adb shell svc data disable 2>/dev/null || true
adb shell settings put global wifi_on 0 2>/dev/null || true
adb shell settings put global mobile_data 0 2>/dev/null || true
sleep 5

# ٢) إثبات إن الشبكة مطفية فعلًا
echo "-- إثبات انقطاع الشبكة:" | tee -a "$S"
adb shell 'ping -c 1 -W 3 8.8.8.8' > /tmp/ping.txt 2>&1; prc=$?
echo "   ping 8.8.8.8 → rc=$prc (المتوقع ≠0)" | tee -a "$S"; tail -2 /tmp/ping.txt | sed 's/^/   /' | tee -a "$S"
adb shell 'ping -c 1 -W 3 example.com' > /tmp/ping2.txt 2>&1; prc2=$?
echo "   ping example.com → rc=$prc2 (المتوقع ≠0)" | tee -a "$S"
adb shell dumpsys connectivity 2>/dev/null | grep -m3 -E "NetworkAgentInfo|Active default network" | sed 's/^/   /' | tee -a "$S" || true
adb shell 'ip route' 2>/dev/null | sed 's/^/   route: /' | tee -a "$S" || true
if [ "$prc" -ne 0 ] && [ "$prc2" -ne 0 ]; then   echo "   ✅ الشبكة مقطوعة تمامًا" | tee -a "$S"; else echo "   ⚠️ الشبكة لسه شغالة جزئيًا" | tee -a "$S"; fi

# ٣) ثبّت وشغّل
for f in "$DIR"/*.apk; do
  name=$(basename "$f" .apk)
  pkg=$("$BT/aapt2" dump badging "$f" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  L="out/$name.offline.log"
  echo "════ [أوفلاين] $name → $pkg" | tee -a "$S"
  adb uninstall "$pkg" > "$L" 2>&1 || true
  adb install -r -g "$f" >> "$L" 2>&1
  grep -q Success "$L" && echo "   ✅ التثبيت نجح (من غير شبكة)" | tee -a "$S" || { echo "   ❌ فشل التثبيت" | tee -a "$S"; tail -3 "$L" | sed 's/^/   /' | tee -a "$S"; continue; }

  act=$(adb shell cmd package resolve-activity --brief "$pkg" 2>/dev/null | tail -1 | tr -d '\r')
  adb logcat -c || true
  [ -n "$act" ] && adb shell am start -n "$act" >> "$L" 2>&1 || true
  alive=1
  for i in 1 2 3 4 5 6 7 8; do
    sleep 15
    adb shell pidof "$pkg" >/dev/null 2>&1 || { alive=0; echo "   💀 مات عند ${i}×15 ثانية" | tee -a "$S"; break; }
  done
  adb exec-out screencap -p > "out/$name.offline.png" 2>/dev/null || true
  adb logcat -d > "out/$name.offline.logcat.txt" || true
  nu=$(grep -c "Unity   :" "out/$name.offline.logcat.txt" || true)
  pid=$(adb shell pidof "$pkg" | tr -d '\r')
  echo "   حي=$([ $alive -eq 1 ] && echo نعم || echo لأ) pid=${pid:-—} · سطور Unity=$nu" | tee -a "$S"
  grep -E " I Unity |FATAL|SIGABRT|UnknownHost|SocketException|ConnectException|licen|Licen|pairip|timeout|Timeout" \
    "out/$name.offline.logcat.txt" | head -18 | sed 's/^/   /' | tee -a "$S"
done

# ٤) رجّع الشبكة
adb shell cmd connectivity airplane-mode disable 2>/dev/null || true
exit 0
