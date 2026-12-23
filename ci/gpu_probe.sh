#!/usr/bin/env bash
# مسبار الريندرر: يطبع إصدار GLES الفعلي ويجرب اللعبة وياخد لقطات
set -u
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p out; S=out/GPU.txt; [ -f "$S" ] || : > "$S"
echo "════ GPU=${GPU_LABEL:-?} · API=$(adb shell getprop ro.build.version.sdk | tr -d "\r") ════" | tee -a "$S"
echo "-- AVD config:" | tee -a "$S"
grep -E "hw.gpu|hw.ramSize|image.sysdir" ~/.android/avd/*.avd/config.ini 2>/dev/null | sed 's/^/   /' | tee -a "$S"
echo "-- مكتبات الريندرر في الـSDK:" | tee -a "$S"
ls "$SDK"/emulator/lib64/gles_swiftshader 2>/dev/null | head -5 | sed 's/^/   swift: /' | tee -a "$S"
ls "$SDK"/emulator/lib64/gles_angle 2>/dev/null | head -3 | sed 's/^/   angle: /' | tee -a "$S"
echo "-- إصدار GLES الحقيقي:" | tee -a "$S"
adb shell dumpsys SurfaceFlinger 2>/dev/null | grep -i -m2 -E "GLES|OpenGL ES" | sed 's/^/   /' | tee -a "$S"
adb shell getprop ro.opengles.version | sed 's/^/   ro.opengles.version=/g' | tee -a "$S"
echo "-- إضافات GPU:" | tee -a "$S"
adb shell pm list features 2>/dev/null | grep -i -E "opengl|vulkan" | sed 's/^/   /' | tee -a "$S"

f=$(ls apks/*Spider*.apk | head -1)
pkg=$("$BT/aapt2" dump badging "$f" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
adb uninstall "$pkg" >/dev/null 2>&1 || true
adb uninstall "$pkg.mod" >/dev/null 2>&1 || true
adb install -r -g "$f" > out/gpu_install.log 2>&1
grep -q Success out/gpu_install.log && echo "-- تثبيت: ✅" | tee -a "$S" || echo "-- تثبيت: ❌" | tee -a "$S"
adb logcat -c >/dev/null 2>&1 || true
adb shell am start -n "$pkg/com.unity3d.player.UnityPlayerActivity" >/dev/null 2>&1 || true
sleep 25; adb exec-out screencap -p > out/gpu_25s.png 2>/dev/null || true
sleep 25; adb exec-out screencap -p > out/gpu_50s.png 2>/dev/null || true
adb logcat -d > out/gpu.logcat.txt 2>/dev/null || true
echo "-- سطور Unity: $(grep -c 'Unity   :' out/gpu.logcat.txt || true)" | tee -a "$S"
echo "-- EGL:" | tee -a "$S"
grep -E "EGL|GraphicsEnvironment|Vulkan" out/gpu.logcat.txt | grep -v app_time_stats | tail -8 | sed 's/^/   /' | tee -a "$S"
exit 0
