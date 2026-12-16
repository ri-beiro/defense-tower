# Aetherguard — O Último Bastião

Tower Defense de fantasia arcana para navegador, PWA e Android. Uma fenda se abriu nos céus e criaturas do Vazio marcham sobre os Núcleos do reino: construa, evolua e especialize torres, use os feitiços do Guardião e derrote três chefes com mecânicas próprias.

- **3 regiões**, 10 ondas cada, chefe na onda 10: Bosque de Âmbar (com tutorial), Desfiladeiro Rubro e Ruínas Celestes.
- **9 torres**, cada uma com 4 estágios e **2 especializações exclusivas** que mudam visual e comportamento.
- **10 inimigos + 3 chefes** com fases (invocação, raízes que prendem torres, escavação e terremoto, escudo regenerativo e raio que desativa torres).
- Dano centralizado com armadura, resistência mágica e estados (lentidão, congelamento, atordoamento, raízes, veneno, queimadura, redução de armadura, marcação, buffs).
- Economia, antecipação de ondas com bônus, velocidades 1x/2x/3x, pausa, 3 habilidades com recarga.
- Progressão: estrelas, cristais, 15 melhorias permanentes em 3 linhas, 18 conquistas, estatísticas, recordes, enciclopédia e modo Sobrevivência.
- Save local versionado com migrações (sem login); camada de armazenamento pronta para nuvem.
- Áudio 100% sintetizado (música procedural e efeitos), volumes independentes.
- Toda a arte é vetorial e original, gerada em código.

## Rodando

```bash
npm install
npm run dev        # desenvolvimento em http://localhost:5173
npm test           # testes unitários e de partida completa (vitest)
npm run build      # build de produção em dist/ (PWA)
npm run test:e2e   # roteiro Playwright no build (desktop + celular)
```

## APK Android

O workflow `.github/workflows/android.yml` compila o APK a cada push e o publica como pré-lançamento na aba *Releases* do repositório (`aetherguard.apk`) e como artefato da execução.

Localmente (requer Node 24, JDK 21 e Android SDK):

```bash
npm run apk:debug   # gera android/app/build/outputs/apk/debug/app-debug.apk
```

Para instalar: copie o APK para o celular, abra-o e permita "instalar apps desconhecidos".

## Deploy web (Vercel)

O projeto é um site estático do Vite: importe o repositório na Vercel; `vercel.json` já define comando de build e diretório de saída. Sem chaves, sem serviços pagos.

## Controles

| Ação | Toque | Teclado |
| --- | --- | --- |
| Construir | toque no local de pedra → toque duas vezes na torre | 1–9 com um local selecionado |
| Melhorar / vender | toque na torre | U / S |
| Chamar onda | botão vermelho no topo | N ou Enter |
| Velocidade | botão 1x/2x/3x | F |
| Pausa | botão de pausa | Espaço, P ou Esc |
| Habilidades | botões à esquerda | Q, W, E |
| Zoom / mover | pinça e arrastar | roda do mouse e arrastar |

## Estrutura

```
src/game/core        simulação determinística (passo fixo), dano, alvos, projéteis, soldados, chefes
src/game/data        torres, inimigos, mapas, ondas, melhorias
src/game/progression estrelas, recompensas, desbloqueios, conquistas
src/game/persistence save versionado com migrações e adaptadores de armazenamento
src/game/bridge      GameController: comandos tipados e snapshots para a interface
src/game/rendering   cena Phaser 4, pintor de mapas e arte SVG original
src/game/audio       motor Web Audio (música procedural e efeitos)
src/app              interface React (telas, HUD, painéis)
tests                testes do núcleo, progressão e partidas completas com bot
```

Veja também [DESIGN.md](DESIGN.md), [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md) e [ASSET_CREDITS.md](ASSET_CREDITS.md).
