#!/bin/bash
# Confere no pacote .aab o que a Play Store exige, antes de alguém descobrir no envio.
# Uso: tools/ci/conferir_play.sh <arquivo.aab>
set -u
AAB=$1; T=$(mktemp -d); rc=0
ok(){ echo "  ok    $1"; }
bad(){ echo "  FALHA $1"; rc=1; }

BT_VER=1.18.1
curl -fsSL --retry 3 -o "$T/bundletool.jar" "https://github.com/google/bundletool/releases/download/$BT_VER/bundletool-all-$BT_VER.jar" || { echo "bundletool indisponível"; exit 1; }
BT="java -jar $T/bundletool.jar"

echo "== Pacote"
$BT validate --bundle "$AAB" > "$T/val.txt" 2>&1 && ok "bundletool aceita o pacote" || { bad "bundletool recusou"; tail -5 "$T/val.txt"; }
$BT dump manifest --bundle "$AAB" > "$T/man.xml"
tgt=$(grep -o 'targetSdkVersion="[0-9]*"' "$T/man.xml" | grep -o '[0-9]*'); min=$(grep -o 'minSdkVersion="[0-9]*"' "$T/man.xml" | grep -o '[0-9]*')
[ "${tgt:-0}" -ge 36 ] && ok "targetSdk $tgt (exigido: 36), minSdk $min" || bad "targetSdk ${tgt:-?} abaixo de 36"
grep -q 'debuggable="true"' "$T/man.xml" && bad "pacote de depuração" || ok "não é pacote de depuração"
grep -q 'allowBackup="true"' "$T/man.xml" && ok "progresso entra no backup da conta Google" || bad "backup desligado"
echo "== Permissões"; grep -o 'uses-permission android:name="[^"]*"' "$T/man.xml" | sed 's/.*name="/  /; s/"//' | sort -u

echo "== Bibliotecas nativas (páginas de 16 KB)"
unzip -q "$AAB" 'base/lib/*' 'base/dex/*' -d "$T/x" 2>/dev/null
python3 -I - "$T/x/base/lib" <<'PY' || rc=1
import os, struct, sys
bad = 0
for root, _, files in os.walk(sys.argv[1]):
    abi = os.path.basename(root)
    for f in sorted(files):
        if not f.endswith(".so") or abi not in ("arm64-v8a", "x86_64"):
            continue
        d = open(os.path.join(root, f), "rb").read(4096)
        off, size, n = struct.unpack_from("<Q", d, 32)[0], *struct.unpack_from("<HH", d, 54)
        al = min(struct.unpack_from("<Q", d, off + i * size + 48)[0] for i in range(n) if struct.unpack_from("<I", d, off + i * size)[0] == 1)
        print("  %s %s/%s alinhado em %d KB" % ("ok   " if al >= 16384 else "FALHA", abi, f, al // 1024))
        bad += al < 16384
sys.exit(1 if bad else 0)
PY
echo "== DEX: $(du -cb "$T"/x/base/dex/*.dex | tail -1 | awk '{printf "%.1f MB", $1/1048576}')"

echo "== Tamanho do download por aparelho (limite: 200 MB)"
keytool -genkeypair -keystore "$T/k.jks" -storepass android -keypass android -alias a -keyalg RSA -validity 2 -dname "CN=CI" > /dev/null 2>&1
$BT build-apks --bundle "$AAB" --output "$T/a.apks" --ks "$T/k.jks" --ks-pass pass:android --ks-key-alias a --key-pass pass:android > /dev/null 2>&1
max=$($BT get-size total --apks "$T/a.apks" | tr -d '\r' | tail -1 | cut -d, -f2)
if [ -n "$max" ]; then
  mb=$((max / 1048576)); [ "$mb" -lt 200 ] && ok "maior download: $mb MB" || bad "download de $mb MB passa do limite"
else bad "não deu para medir o tamanho"; fi

echo "== Classes usadas pela ponte com o Google Play"
cat "$T"/x/base/dex/*.dex > "$T/all.dex"
for c in com/google/android/play/agesignals/AgeSignalsManagerFactory com/google/android/play/agesignals/AgeSignalsRequest \
         com/google/android/play/agesignals/AgeSignalsAccessRequest com/google/android/play/agesignals/ApplicableAgeFeaturesRequest \
         com/google/android/play/core/review/ReviewManagerFactory com/android/billingclient com/google/android/gms/ads; do
  grep -aq "$c" "$T/all.dex" && ok "$c" || bad "$c não está no pacote"
done
rm -rf "$T"
exit $rc
