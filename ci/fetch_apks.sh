#!/usr/bin/env bash
# ينزّل الـAPKs من اللينكات ويتأكد من الـsha256
set -euo pipefail
mkdir -p apks && cd apks
fetch () {
  code="$1"; apk="$2"; want="$3"
  echo "⬇️  $apk"
  curl -sf -c cj.txt -o /dev/null "https://qu.ax/$code"
  curl -sfL -b cj.txt -e "https://qu.ax/$code" -o "$apk.zip" "https://qu.ax/x/$code.zip"
  unzip -q -o "$apk.zip"
  got=$(sha256sum "$apk" | cut -d' ' -f1)
  echo "   sha256=$got"
  [ "$got" = "$want" ] && echo "   ✅ مطابق" || { echo "   ❌ sha مختلف"; exit 1; }
  rm -f "$apk.zip" cj.txt
}
fetch tiijO IdleGuy-MY-EDITION-v3.apk edd793df079daa2318e713988ef345652b80669271181fe6d3edbbecd0deb7b3
fetch z1hTq SpiderFuser-SANDBOX-v9.apk 27332882af066d14f55a34ea49007d368fa515939e714abbc16cb552e547d6ad
ls -l
