#!/bin/bash
# Abre o jogo num Android de verdade (emulador da CI) e usa como uma pessoa: menu, botão voltar, tela
# apagada, primeira corrida com o tutorial, pausa ao sair do app. Uso: tools/ci/emulador.sh <apk> <pasta> [apk final]
# Com o apk final (motor otimizado, o que vai para o jogador), confere também que ele abre, corre e instala por cima.
set -u
APK=$1; OUT=$2; PKG=com.cosmoracers.game; mkdir -p "$OUT"; rc=0
W=540; H=1200
sh_(){ adb shell "$@" < /dev/null; }
shot(){ adb exec-out screencap -p > "$OUT/$1.png" < /dev/null; echo "foto $1"; }
tap(){ sh_ input tap $1 $2; }           # coordenadas na tela de 540x1200
alive(){ [ -n "$(sh_ pidof $PKG | tr -d '\r')" ] && echo "  ok    $1" || { echo "  FALHA $1: o jogo fechou"; rc=1; }; }

sh_ wm size ${W}x${H}; sh_ wm density 220
sh_ settings put global window_animation_scale 0
sh_ cmd overlay enable --user 0 com.android.internal.display.cutout.emulation.tall || true
adb install -r "$APK" | tail -1
adb logcat -c
sh_ monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
for i in $(seq 1 45); do
  sleep 2; adb logcat -d -s godot:V < /dev/null | grep -q "MENU PRONTO" && break
done
echo "menu pronto em ~$((i * 2)) s"; sleep 6
alive "abre até o menu"; shot 01_menu
sh_ input keyevent 4; sleep 2; alive "voltar no menu não fecha o jogo"; shot 02_voltar
sh_ input keyevent 4; sleep 2; shot 03_cancela
sh_ input keyevent 3; sleep 3; sh_ monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; sleep 4
alive "volta do segundo plano"; shot 04_retorno
tap 270 1020; sleep 6; shot 05_preparo
tap 270 1020; sleep 25; alive "abre a corrida"; shot 06_corrida
sh_ input swipe 270 800 270 801 9000 & sleep 5; shot 07_largada; wait
sleep 2; shot 08_correndo
sh_ input keyevent 3; sleep 3; sh_ monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; sleep 5
alive "volta para a corrida"; shot 09_pausa
adb logcat -d < /dev/null > "$OUT/logcat.txt"
echo "== Registro do jogo"; grep -E " godot +:| Godot +:|AndroidRuntime|FATAL|F DEBUG" "$OUT/logcat.txt" | cut -c1-240 | tail -120
echo "== Memória"; sh_ dumpsys meminfo $PKG | grep -E "TOTAL|Graphics|Native Heap" | head -5
if grep -qE "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" "$OUT/logcat.txt"; then echo "  FALHA erro no registro"; rc=1; fi
FINAL=${3:-}
if [ -s "$FINAL" ]; then
  echo "== Versão final (motor otimizado), instalada por cima"
  adb install -r "$FINAL" | tail -1
  adb logcat -c
  sh_ monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  for i in $(seq 1 45); do
    sleep 1; adb logcat -d < /dev/null | grep -q "MENU PRONTO" && break
  done
  echo "menu pronto em ~$i s"; sleep 5
  alive "versão final abre até o menu"; shot 10_final_menu
  tap 270 1020; sleep 6; tap 270 1020; sleep 22
  alive "versão final corre"; shot 11_final_corrida
  adb logcat -d < /dev/null > "$OUT/logcat_final.txt"
  grep -E " godot +:|FATAL|F DEBUG" "$OUT/logcat_final.txt" | cut -c1-240 | tail -40
  grep -q "MENU PRONTO" "$OUT/logcat_final.txt" || { echo "  FALHA versão final não chegou ao menu"; rc=1; }
  if grep -qE "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" "$OUT/logcat_final.txt"; then echo "  FALHA erro no registro da versão final"; rc=1; fi
fi
exit $rc
