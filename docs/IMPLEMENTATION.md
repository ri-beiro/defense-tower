# Checklist de implementação — Aetherguard

Estado de cada item do briefing. ✅ feito e testado · 🟡 feito, com ressalva.

## Jogabilidade
- ✅ 3 regiões × 10 ondas (Bosque de Âmbar, Desfiladeiro Rubro, Ruínas Celestes) — `src/game/data/maps.ts`, `waves.ts`
- ✅ Chefes na onda 10 com fases: Mãe das Raízes (enraíza torres, invoca crias), Verme das Cinzas (mergulho + onda de choque), Colosso do Vazio (escudo regenerativo, raios na fase 3) — `systems/bosses.ts`
- ✅ 9 torres, 4 níveis + 2 especializações exclusivas com mudança visual — `data/towers.ts`, `rendering/art/towers.ts`
- ✅ 10 inimigos (+ fragmento do Estilhaçador): voadores, curandeiro, sabotador, escavador, divisível, blindados, resistentes a magia
- ✅ Dano centralizado: armadura, resistência mágica, penetração, críticos, marca, vulnerabilidade, bônus contra chefes/elites — `core/damage.ts`
- ✅ Estados: lentidão, congelamento, veneno, queimadura, raízes, atordoamento, redução de armadura
- ✅ Prioridades de alvo (primeiro, último, mais forte, mais próximo); terrestre × aéreo
- ✅ Quartel com soldados que bloqueiam, ponto de reunião ajustável
- ✅ Pooling de projéteis/efeitos/textos flutuantes
- ✅ Economia: 400 ouro, 20 vidas, venda a 70%, bônus por chamar onda cedo, velocidades 1x/2x/3x, pausa (Esc)
- ✅ 3 habilidades: Chuva de Meteoros, Reforços, Pulso Temporal (com recarga)
- ✅ Simulação determinística em passo fixo (1/60 s), independente da renderização

## Telas e interface (PT-BR)
- ✅ Menu animado, mapa-múndi com estrelas, batalha, vitória/derrota
- ✅ Enciclopédia (torres e inimigos), conquistas, melhorias permanentes (3 linhas), configurações
- ✅ HUD completo: ouro, vidas, onda, prévia da próxima onda, barra de chefe, habilidades, velocidade
- ✅ Tutorial no primeiro mapa
- ✅ Responsivo: computador e celular em paisagem, toque, pinça para zoom, arrastar para mover, áreas seguras

## Progressão e salvamento
- ✅ Estrelas (1–3), cristais, conquistas, estatísticas e recordes
- ✅ Save local versionado com migrações e backup de save corrompido — `persistence/save.ts`
- ✅ Estrutura pronta para nuvem (SaveStore isolado), sem serviços pagos nem chaves

## Áudio e visual
- ✅ Áudio sintetizado (Web Audio) com volumes separados, liberado após o primeiro toque
- ✅ Arte vetorial original gerada em código e rasterizada em texturas nítidas (dpr)
- ✅ Direção de arte documentada no canvas do Claude Design e em `DESIGN.md`

## Plataformas
- ✅ PWA (manifesto, ícones, service worker) e configuração para Vercel (`vercel.json`)
- ✅ Android via Capacitor: tela cheia imersiva, paisagem, botão voltar, pausa ao minimizar
- ✅ APK gerado pelo GitHub Actions (`.github/workflows/android.yml`) e anexado a uma release
- 🟡 O APK é de depuração (assinado com a chave de debug): instala direto no celular, mas para a Play Store é preciso gerar um AAB assinado com chave própria

## Qualidade
- ✅ TypeScript estrito (`npx tsc --noEmit`)
- ✅ 49 testes Vitest (núcleo, partidas completas simuladas, progressão/save)
- ✅ E2E com Playwright em computador e celular (`node scripts/e2e.mjs`)
