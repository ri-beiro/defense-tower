# Aetherguard — Documento de Design

## Visão

Tower Defense premium de fantasia arcana, legível no celular e profundo no desktop. Cada decisão do jogador (onde construir, qual especialização, quando antecipar a onda, quando gastar habilidades) deve ter consequência visível e mensurável.

## Pilares

1. **Leitura imediata** — silhuetas fortes com contorno escuro, cores por função (verde/físico, roxo/arcano, azul/gelo, laranja/fogo), barras de vida discretas, aviso grande para chefes.
2. **Escolhas com identidade** — cada torre tem um papel claro e duas especializações que mudam o estilo de jogo, não só números.
3. **Inimigos que pedem resposta** — armadura, resistência mágica, voo, cura, divisão, sabotagem e escavação forçam composições variadas.
4. **Chefes como eventos** — fases com mecânicas próprias (não apenas mais vida).

## Direção de arte

- Ilustração vetorial "cartoon de fantasia": contornos `#1a1210`, sombreamento em duas camadas, destaques suaves.
- Paleta de interface: noite azul-violeta (`#0c0a14`, `#1a1530`), ouro envelhecido (`#e8c25a`), pergaminho (`#f4e6c0`), acentos arcanos (`#b48cff`).
- Tipografia: **Cinzel** (títulos, botões) e **Nunito** (textos, números).
- Painéis com moldura dupla (contorno escuro + filete dourado), botões com profundidade (sombra inferior) e resposta tátil.
- Biomas: Bosque (verdes, rio, ruínas élficas), Desfiladeiro (vermelhos, lava, mesas), Ruínas Celestes (ilhas flutuantes, pontes de pedra, cristais).
- Toda a arte é gerada em SVG no código (`src/game/rendering/art`) e rasterizada em texturas no carregamento, na resolução do aparelho.

## Torres

| Torre | Papel | Especialização A | Especialização B |
| --- | --- | --- | --- |
| Sentinela do Arco | dano rápido, aéreo | Olho de Águia (críticos, marca, +40% contra elites e chefes) | Chuva de Flechas (3 alvos por disparo) |
| Bombarda | área, só solo | Morteiro Incendiário (chamas no chão) | Bomba de Cerco (área gigante, reduz armadura) |
| Arcanista | mágico, anti-armadura | Prisma Arcano (orbes saltam entre 4 alvos) | Ruptura (ignora 60% da resistência mágica) |
| Totem Glacial | lentidão em área | Coração Glacial (congelamento em massa) | Geada Fraturante (+30% de dano em alvos lentos, estilhaços) |
| Druida do Pântano | veneno, controle | Pestilência (veneno que se espalha) | Raízes Ancestrais (zonas que imobilizam) |
| Condutor Tesla | raios encadeados | Sobrecarga (atordoa) | Tempestade (até 9 alvos) |
| Quartel dos Guardiões | bloqueio com soldados | Muralha (paladinos resistentes) | Lâminas (dano altíssimo) |
| Balista do Bastião | disparos pesados perfurantes | Perfuradora (atravessa 7 inimigos) | Caça-Colossos (+120% contra chefes) |
| Obelisco Solar | aura de suporte | Ressonância (alcance e dano) | Fúria Solar (dano e cadência) |

## Inimigos

Saqueador (base), Corredor (rápido), Brutamonte (armadura alta), Escudeiro Rúnico (resistência mágica), Enxame de Larvas (números), Espectro Voador (aéreo, ignora soldados), Xamã (cura aliados), Estilhaçador (divide em fragmentos), Sabotador (canaliza e desativa torres), Escavador (mergulha e reaparece adiante).

## Chefes

- **Mãe das Raízes** — fases em 66% e 33%: invoca larvas e prende as torres mais próximas com raízes; periodicamente enraíza uma torre.
- **Verme das Cinzas** — mergulha (intocável) e emerge adiante com terremoto que atordoa torres e fere soldados; o local de emersão é sinalizado.
- **Colosso do Vazio** — escudo regenerativo (magia é 50% mais eficaz contra ele), invocações por fase e, na fase 3, um raio canalizado que desativa a torre mais valiosa.

## Economia e ritmo

- Início com 400 de ouro e 20 vidas (varia por fase); venda devolve 70%.
- Antecipar a onda rende ouro proporcional ao tempo restante.
- Estrelas: 3 com ≥ 90% das vidas, 2 com ≥ 50%, 1 com vitória.
- Recompensas de cristais premiam progresso (primeira vitória, novas estrelas, novos recordes, conquistas), evitando repetição improdutiva.

## Balanceamento

Validado por um bot (`tests/bot.ts`) que joga partidas completas na simulação real: vence as três fases com uma defesa razoável, perde sem defesas e perde estratégias preguiçosas (ex.: uma única Sentinela na fase 3).

## Interface

- **Topo**: vidas, ouro, onda/total, botão de chamar onda (com anel de contagem e bônus), velocidade e pausa.
- **Baixo**: catálogo de construção (custos, bloqueios, prévia de alcance) e painel da torre (atributos com comparação do próximo nível, prioridade de alvo, melhoria, especialização, venda, ponto de reunião).
- **Esquerda**: habilidades com recarga radial.
- Em celulares na horizontal o painel da torre vira coluna lateral para manter o mapa visível; áreas seguras (`env(safe-area-inset-*)`) respeitadas; nenhuma ação depende de *hover*.

## Revisão de design v2 — princípios e onde foram aplicados

Pesquisa (relatos de estúdios e guias de UI) resumida em seis regras; as pranchas
"Pesquisa", "Interface v2" e "Antes e depois" no canvas do Claude Design mostram cada uma.

| Princípio | Fonte | No jogo |
|---|---|---|
| Fundo recua, alvo avança | [Half Past Yellow — Tempest Tower](https://unity.com/blog/half-past-yellow-creating-enemy-visuals-tempest-tower) | Paleta do chão menos saturada; terreno longe da trilha escurecido; luz suave ao longo da trilha (`mapPainter.ts`, passo 7) |
| Silhueta, depois valor | [Legibilidade em TF2 e Overwatch](https://medium.com/@xavierck/character-readability-in-team-fortress-2-and-overwatch-68c41d454465) | Inimigos ×1,16 com sombra de contato; torres ×1,08 (antes 0,95) |
| Faixas de valor fixas | [PlaySide — Kill Knight](https://unity.com/blog/how-playside-studios-built-kill-knight-visual-identity) | Árvores de preenchimento tingidas um tom abaixo (`SCATTER_TINT`) e menores (0,62–0,92) |
| Um painel primário | [Crítica de UI de fantasia (itch.io)](https://itch.io/post/16225455) | Moldura única com cantos dourados (`src/assets/ui/corner-*.svg`); cartas secundárias com borda fina |
| Menos informação na tela | [7 erros de HUD](https://bootcamp.uxdesign.cc/7-obvious-beginner-mistakes-with-your-games-hud-from-a-ui-ux-art-director-d852e255184a) | Vidas/ouro/onda numa placa; vitória com 3 números principais e recompensas em cartas |
| Alvos grandes, área segura | [Unity — UI mobile](https://blog.unity.com/en/games/mobile-ui-design-best-practices-part-1) | Medalhões de habilidade com aro dourado; resultado em duas colunas no celular, sem rolar |

A camada "Sistema de UI v2" fica no fim de `src/styles/app.css` e sobrepõe a base.

## Arte 3D texturizada (v3)

Torres, torretas, criaturas, chefes e guardiões passaram a ser **modelos 3D low-poly texturizados** (packs CC0 da Quaternius), renderizados offline com three.js e usados como sprites:

- **Mesma câmera para tudo**: ortográfica, 30–32° de elevação, luz-chave vinda da esquerda/alto e luz de recorte fria — o mundo inteiro parece iluminado pelo mesmo sol.
- **Identidade por cor**: cada torre mantém a cor de marca (roxo arcano, gelo azul, verde druídico, dourado solar…) via recoloração de materiais; especializações trocam o acento, não a silhueta.
- **Crescimento legível**: cada estágio é um modelo maior/mais elaborado (posto de madeira → torre de pedra → fortaleza com estandartes).
- **Leitura sobre o mapa**: contorno escuro de 1 px lógico, sombra de contato suave desenhada no jogo e 4 quadros reais do ciclo de caminhada por criatura.
- **Equipamento montado nos ossos**: elmos, escudos e espadas são presos aos ossos da cabeça e das mãos dos cavaleiros antes da renderização.

Pipeline e instruções para regenerar: `tools/art3d/README.md`.

## Animação e mundo vivo (v4)

### O que os tower defense mais jogados fazem

| Jogo | Dado | O que levamos para o AETHERGUARD |
| --- | --- | --- |
| Rush Royale | 73 mi+ de instalações; ~US$ 500 mi de receita acumulada ([Game Developer](https://www.gamedeveloper.com/press-release/rush-royale-tops-tower-defence-genre-achieving-record-player-engagement-with-over-73-million-installs), [Game Developer](https://www.gamedeveloper.com/press-release/rush-royale-achieves-500-million-in-lifetime-revenue)) | Feedback forte e curto em cada fusão/melhoria — aqui, a coluna de luz e o "estica-e-assenta" da torre |
| Bloons TD 6 | Gráficos 2.5D/3D; 3 caminhos × 5 níveis + Paragons; cada nível muda o modelo ([Wikipedia](https://wikipedia.com/wiki/Bloons_TD_6), [Upgrade FX](https://www.bloonswiki.com/Upgrade_FX)) | Cada estágio já é um modelo maior; a melhoria tem efeito próprio, não só troca de sprite |
| Kingdom Rush | Visual desenhado, legível, melhorias dentro da partida; ainda centenas de jogadores simultâneos no Steam ([AV Club](https://www.avclub.com/kingdom-rush-review-pc), [SteamDB](https://steamdb.info/charts/?tagid=1645), [Steambase](https://steambase.io/apps/246420)) | Quartel com guardiões que bloqueiam e lutam corpo a corpo, com animação de combate real |
| Gênero no celular | 170 mi+ de jogadores de TD mobile; títulos de topo no Android em 2025 ([App Developer Magazine](https://appdevelopermagazine.com/mobile-tower-defense-game-stats/), [Sensor Tower](https://sensortower.com/blog/2025-q1-android-top-5-tower%20defense%20games-units-us-6012932d241bc16eb85e0db8)) | Orçamento de memória de vídeo: chefes rasterizados com teto de escala (1,2×) |

### Princípios de animação aplicados

| Princípio | Fonte | Onde está no jogo |
| --- | --- | --- |
| Ciclos completos, não 2 poses | [12 princípios em jogos](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games) | Criaturas: andar 6 quadros, ataque 4, morte 4; guardiões: correr, golpear, respirar, tombar |
| Passo acompanha a velocidade | [12 princípios para animação de jogo](https://www.gamedeveloper.com/game-platforms/12-principles-for-game-animation) | Ciclos/s = velocidade real ÷ 42 (lentidão e congelamento desaceleram ou travam o passo) |
| Comprimir e esticar curto | [GameAnalytics — juice](https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design) | Golpe: achatamento de ~0,1 s + recuo de 4 px contra a marcha; construção assenta com achatamento |
| Antecipação sem atrasar o jogo | [Adicionando peso — antecipação](https://gamedeveloper.com/design/adding-weight-to-your-game-design-part-2-anticipation) | Torretas recuam/encolhem nos 0,2 s antes do disparo (o tiro sai no tempo da simulação) |
| Hit-stop nos golpes decisivos | [GameAnalytics — juice](https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design) | 0,16 s na morte de chefe e 0,09 s na troca de fase; nunca em golpes comuns |
| Reação mostra o resultado | [I-20XX — clareza visual](https://www.gamedeveloper.com/design/crafting-the-visuals-of-i-20xx-i-for-maximum-comprehensibility) | Morte: clarão branco, queda do modelo, pausa e dissolução (em vez de sumir) |
| Inimigo telegrafa o ataque | [Tempest Tower](https://unity.com/blog/half-past-yellow-creating-enemy-visuals-tempest-tower) | Ao ser bloqueada (ou conjurando), a criatura troca para o ciclo de ataque |

### Mapas em 3D

O cenário (pinheiros, árvores comuns/outonais/nevadas/bétulas por bioma, arbustos, rochas, flores,
árvore anciã, arco e colunas em ruína, estátua equestre, caveira, fogueira, pilares do céu e
aglomerados de cristal) usa os mesmos modelos low-poly das torres, com a mesma câmera e luz —
o mapa e as unidades agora parecem do mesmo mundo. A arte vetorial antiga ficou só como reserva.
