#!/usr/bin/env bash
# فحص مستقل بأدوات Google الرسمية من SDK الراينر
set -uo pipefail
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)
echo "build-tools: $BT"
for f in apks/*.apk; do
  echo "════ $f"
  "$BT/aapt2" dump badging "$f" | head -6 || echo "aapt2 badging فشل"
  "$BT/aapt2" dump xmltree --file AndroidManifest.xml "$f" >/dev/null && echo "xmltree ✅"
  "$BT/apksigner" verify --print-certs -v "$f" 2>&1 | grep -E "Verified using|Signer #1 certificate SHA-256|DOES NOT VERIFY" | head -8
  "$BT/zipalign" -c -p -v 4 "$f" | tail -2
done
