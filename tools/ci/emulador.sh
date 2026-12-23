#!/bin/bash
# Abre o jogo num Android de verdade (emulador da CI) e usa como uma pessoa: menu, botão voltar, sair e
# voltar, primeira corrida com o tutorial (segurar o turbo, virar), pausa ao sair do app.
# Cada etapa só vale quando o próprio jogo registra que chegou lá (linhas "JOGO ...", ver DeviceLog).
# Uso: tools/ci/emulador.sh <apk> <pasta> [apk final]
# Com o apk final (motor otimizado, o que vai para o jogador), confere que ele instala por cima, abre e larga.
set -u
APK=$1; OUT=$2; FINAL=${3:-}; PKG=com.cosmoracers.game; mkdir -p "$OUT"; rc=0
W=360; H=800      # o emulador desenha por software: tela menor, mesmo formato
sh_(){ adb shell "$@" < /dev/null; }
px(){ echo "$(($1 * W / 100)) $(($2 * H / 100))"; }      # posição em % da tela
tap(){ sh_ input tap $(px $1 $2); }
hold(){ sh_ input motionevent DOWN $(px $1 $2); }
release(){ sh_ input motionevent UP $(px $1 $2); }
shot(){ adb exec-out screencap -p > "$OUT/$1.png" < /dev/null; echo "foto $1"; }
passou(){ echo "  ok    $1"; }
falhou(){ echo "  FALHA $1"; rc=1; }
log_(){ adb logcat -d -v time < /dev/null; }
# espera "<texto do registro>" <segundos> "<o que significa>"
espera(){
  local t0=$SECONDS
  while [ $((SECONDS - t0)) -lt "$2" ]; do
    if log_ | grep -qE "$1"; then passou "$3 ($((SECONDS - t0)) s)"; return 0; fi
    sleep 2
  done
  falhou "$3: não aconteceu em $2 s"; return 1
}
# quantas vezes o jogo registrou "<texto>" desde a abertura, comparado com o esperado
conta(){
  local n; n=$(log_ | grep -cE "$1")
  if [ "$n" = "$2" ]; then passou "$3"; else falhou "$3: registrou $n vez(es), esperado $2"; fi
}
abre(){ sh_ monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; }
vivo(){ if [ -n "$(sh_ pidof $PKG | tr -d '\r')" ]; then passou "$1"; else falhou "$1: o jogo fechou"; fi; }
registro(){
  echo "== Registro do jogo"; grep -E "godot|AndroidRuntime.*(FATAL|Exception)|F DEBUG" "$1" | grep -E "JOGO|MENU|Play:|ERROR|WARNING|FATAL|Exception|DEBUG|Vulkan" | cut -c1-220 | tail -80
  if grep -qE "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" "$1"; then falhou "erro no registro"; fi
}

sh_ wm size ${W}x${H}; sh_ wm density 160
sh_ settings put global window_animation_scale 0
sh_ settings put secure immersive_mode_confirmations confirmed      # aviso "tela cheia" do Android por cima do jogo
sh_ cmd overlay enable --user 0 com.android.internal.display.cutout.emulation.tall || true
adb install -r "$APK" | tail -1
adb logcat -G 8M; adb logcat -c

abre
espera "JOGO TELA Main " 150 "abre até o menu"; sleep 4; shot 01_menu
sh_ input keyevent 4; espera "JOGO PERGUNTA SAIR" 40 "voltar no menu pergunta antes de sair"; sleep 6; shot 02_voltar
conta "JOGO VOLTAR" 1 "um toque em voltar vale uma vez"
sh_ input keyevent 4; sleep 6; conta "JOGO VOLTAR" 2 "voltar de novo fecha a pergunta"; conta "JOGO PERGUNTA SAIR" 1 "a pergunta não abre de novo"
sh_ input keyevent 3; sleep 3; abre; sleep 8; vivo "volta do segundo plano"; shot 03_retorno
tap 50 85; espera "JOGO TELA Race " 150 "abre a corrida"; shot 04_grid
if espera "JOGO TUTORIAL 1 " 150 "tutorial pede o turbo"; then
  sleep 2; shot 05_turbo
  hold 50 66; espera "JOGO LARGADA" 120 "segurar o dedo solta a largada"; release 50 66
  espera "JOGO TUTORIAL 3 " 120 "tutorial pede para virar"; sleep 2; shot 06_virar
  hold 80 60; espera "JOGO TUTORIAL 4 " 90 "vira para a direita"; release 80 60
  hold 20 60; espera "JOGO TUTORIAL 5 " 90 "vira para a esquerda"; release 20 60
  shot 07_correndo
  espera "JOGO TUTORIAL 6 " 90 "aviso da batida"; sleep 3; shot 08_aviso
  tap 50 50; sleep 1; tap 50 50
  espera "JOGO CORRIDA [0-9]+ s" 120 "corrida andando"; shot 09_corrida
fi
sh_ input keyevent 4; espera "JOGO PAUSA" 40 "voltar na corrida pausa"; sleep 6
conta "JOGO CONTINUA" 0 "e fica pausada"; shot 10_pausa_voltar
sh_ input keyevent 4; espera "JOGO CONTINUA" 60 "voltar de novo continua a corrida"
sh_ input keyevent 3; sleep 3; abre; sleep 8
conta "JOGO PAUSA" 2 "sair do app pausa a corrida"; vivo "volta para a corrida"; shot 11_pausa
log_ > "$OUT/logcat.txt"; registro "$OUT/logcat.txt"
echo "== Memória"; sh_ dumpsys meminfo $PKG | grep -E "TOTAL PSS|Native Heap" | head -2

if [ -s "$FINAL" ]; then
  echo "== Versão final (motor otimizado), instalada por cima"
  adb install -r "$FINAL" | tail -1; adb logcat -c
  abre
  espera "JOGO TELA Main " 120 "versão final abre até o menu"; sleep 4; shot 12_final_menu
  tap 50 85; espera "JOGO TELA Race " 120 "versão final abre a corrida"
  if espera "JOGO TUTORIAL 1 " 120 "versão final chega ao grid"; then
    hold 50 66; espera "JOGO LARGADA" 100 "versão final larga"; release 50 66; sleep 3; shot 13_final_corrida
  fi
  log_ > "$OUT/logcat_final.txt"; registro "$OUT/logcat_final.txt"
fi
exit $rc
