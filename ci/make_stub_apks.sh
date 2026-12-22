#!/usr/bin/env bash
# نسخة "اختبار تثبيت": نفس المانيفست/الديكس/الموارد، والمكتبات تتبدّل بـstubs x86_64
# الهدف: التأكد إن النظام الحقيقي بيرفض أو بيقبل الحزمة نفسها (مانيفست+توقيع+zip).
set -euo pipefail
SDK=${ANDROID_SDK_ROOT:-$ANDROID_HOME}
BT=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
mkdir -p stubs

cat > /tmp/stub.c <<'C'
__attribute__((visibility("default"))) void *ExecuteProgram(void *a, void *b, void *c) { return 0; }
__attribute__((visibility("default"))) int JNI_OnLoad(void *vm, void *r) { return 0x00010006; }
__attribute__((visibility("default"))) void JNI_OnUnload(void *vm, void *r) { }
C
gcc -shared -fPIC -o /tmp/stub.so /tmp/stub.c
file /tmp/stub.so

keytool -genkeypair -keystore /tmp/test.jks -storepass test123 -keypass test123 \
  -alias t -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=Test" >/dev/null 2>&1 || true

for f in apks/*.apk; do
  name=$(basename "$f" .apk)
  raw="stubs/${name}-x86.raw.apk"
  out="stubs/${name}-x86-stub.apk"
  python3 - "$f" "$raw" <<'PY'
import sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
zs = zipfile.ZipFile(src)
stub = open('/tmp/stub.so', 'rb').read()
libs = sorted({n.split('/')[-1] for n in zs.namelist() if n.startswith('lib/') and n.endswith('.so')})
with zipfile.ZipFile(dst, 'w') as out:
    for i in zs.infolist():
        n = i.filename
        if n.startswith('lib/'):
            continue
        if n.startswith('META-INF/') and (n.upper().endswith(('.SF', '.RSA', '.DSA', '.EC')) or n == 'META-INF/MANIFEST.MF'):
            continue
        zi = zipfile.ZipInfo(n, date_time=i.date_time)
        zi.compress_type = i.compress_type
        zi.external_attr = i.external_attr
        out.writestr(zi, zs.read(n))
    for n in libs:
        zi = zipfile.ZipInfo('lib/x86_64/' + n, date_time=(2026, 1, 1, 0, 0, 0))
        zi.compress_type = zipfile.ZIP_DEFLATED
        out.writestr(zi, stub)
print('   stubs:', len(libs))
PY
  "$BT/zipalign" -f -p 4 "$raw" "$out"
  "$BT/apksigner" sign --ks /tmp/test.jks --ks-pass pass:test123 --key-pass pass:test123 \
     --min-sdk-version 24 --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true "$out"
  rm -f "$raw"
  echo "✅ $out ($(stat -c%s "$out") بايت)"
done
ls -l stubs
