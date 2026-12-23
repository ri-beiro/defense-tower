# COSMO RACERS — PROJECT_STATUS

Atualizado: 2026-12-23 · Godot 4.8-stable · GDScript tipado · renderizador Mobile · retrato 720×1280 (expande para qualquer proporção)

## Situação por fase

| Fase | Conteúdo | Estado |
|---|---|---|
| 0 | Auditoria, remoção do jogo antigo (Aetherguard), esqueleto Godot, dados, CI de APK | ✅ concluída |
| 1 | Corrida 3D jogável: pista, 3 faixas, câmera, troca de faixa, turbo de largada, HUD | ✅ concluída |
| 2 | 8 competidores, IA, ultrapassagens, colisões, portões e cartas (revisadas: 6 tipos × 4 raridades) | ✅ concluída |
| 3 | Garagem 3D, 5 categorias, merge até 13, 5 visuais por categoria | ✅ concluída |
| 4 | 20 pilotos, maestria, condição, recrutamento | ✅ concluída |
| 5 | 30 etapas / 7 ligas, 24 circuitos, Cosmos Prix 16 | ✅ concluída |
| 6 | Economia, Racing Pass, missões diárias, conquistas, save versionado | ✅ concluída |
| 7 | Polimento visual/áudio, qualidade gráfica, vibração | 🟡 base pronta; arte/áudio provisórios listados abaixo |
| 8 | APK Android + verificação | 🟡 CI configurado (`.github/workflows/android.yml`); validar instalação em aparelho real |

## Arquitetura

```
project.godot            autoloads: Events, Save, Audio, GameManager
scenes/main.tscn         MainMenu (showroom 3D + telas)      scenes/race.tscn  RaceScene
data/*.json              cartas, pilotos, ligas/GP, circuitos, passe/missões/conquistas (gerados por tools/)
src/core                 DataDB (dados em cache), Events (sinais globais), GameManager (fluxo menu↔corrida, aplica resultados), QAAutoplay,
                         Play (faixa etária e avaliação da Play Store), AutoQuality (resolução/qualidade pela fluidez medida)
src/racing               TrackData (Curve3D, curvatura), TrackBuilder (malhas da pista), EnvironmentBuilder (céu, luz, terreno, cenário),
                         RaceSim (simulação 60 Hz determinística), Racer, AIBrain, RaceSetup (grid/rivais), ChaseCamera, RaceVFX, RaceScene
src/skills               CardSystem (ofertas, efeitos, mísseis/escudos, impulso, escolha da IA)
src/vehicles             CarStats (níveis → atributos → física: fonte única), CarVisual (GLB por peça/tier, animação)
src/upgrades             PartInventory (inventário, merge, equipar, vender, histórico)
src/drivers              DriverSystem (atributos, maestria, condição, habilidades, recrutar)
src/economy              Economy (moedas, recompensas, oficina, peças escolhidas), ShopSystem, Billing, Ads
src/progression          LeagueSystem (etapas, estrelas, desbloqueio), PassSystem (temporadas, níveis, desafios)
src/missions             MissionSystem (diárias com proteção de relógio, conquistas)
src/grandprix            GrandPrix (campo fixo de 16, rodadas, pontos, classificação)
src/save                 Profile (estrutura/migração), SaveCodec (envelope+checksum, escrita atômica), SaveSystem (autosave, backup)
src/audio                AudioManager (pool de SFX, música, volumes independentes)
src/ui                   UI (paleta/fábricas), MainMenu, Screen + 9 telas, RaceHUD, DriverPortrait, TrackMinimap, ícones desenhados
tests/                   run_tests.gd + test_track / test_race / test_progression
tools/                   geradores (dados, circuitos, nave e cenário Blender, texturas espaciais, áudio) e sondas (GLB, balanceamento)
```

## Interface (revisão 2 — referência visual enviada pelo usuário)

- Paleta azul-marinho + amarelo (ação principal), painéis arredondados.
- Corrida: posição grande, painel volta/tempo, classificação ao vivo (8 linhas, diferença para o líder,
  jogador em amarelo), minimapa com portões e naves, nome do circuito, velocidade central com barra
  colorida, etiquetas de nome sobre os rivais, câmera mais alta e afastada.
- Controle: toque em qualquer lugar da metade esquerda/direita (ou deslize) troca de faixa; toques
  durante uma troca ficam guardados por 0,5 s; troca mais rápida (0,24–0,46 s, recarga 0,15 s).
- Menu: nave parada no grid do setor da próxima etapa; atalhos redondos (Missões, Cosmos Prix, Passe
  com anel de progresso, Circuitos); cartão da liga com emblema; botão "Iniciar corrida"; Garagem/Pilotos/Ligas.
- Preparação da corrida: carrossel de circuitos ilustrados que para no circuito da corrida + lista dos
  competidores com potência.
- Não foram copiados nomes, traçados reais, marcas, ofertas pagas nem anúncios da referência.

## Tema espacial (revisão 3 — COSMO RACERS)

- Carros → naves cartoon (`ShipVisual`): 5 peças GLB por tier, materiais toon com contorno (casco
  invertido), flutuação, inclinação nas trocas de faixa, chamas dos propulsores (shader) que crescem
  com a velocidade e ficam azuis no turbo, sombra suave + brilho de levitação.
- Peças: Propulsor (velocidade/aceleração), Casco (resistência/estabilidade), Asas (curvas/agilidade),
  Escudo defletor (estabilidade/defesa), Reator (energia: potência da largada turbo, agilidade).
  Save v3 migra as categorias antigas (motor→propulsor, carroceria→casco, pneus→asas,
  asa dianteira→escudo, asa traseira→reator) preservando níveis, equipamento e histórico.
- Pista flutuante (`TrackBuilder`): deque de painéis com setas e linhas luminosas, trilhos com faixa de
  luz, casco inferior com emissores, setas holográficas nas curvas, painéis com marcas fictícias,
  arco de largada em anel com semáforo e aros de energia nos portões.
- Ambiente (`EnvironmentBuilder`): céu panorâmico por tema (8 gerados), planetas com anéis e halo,
  sol gigante (Sol vermelho), buraco negro (Buraco negro), asteroides, ilhas flutuantes, cristais,
  estações e boias em MultiMesh; névoa leve e bloom.
- Textos: 24 setores, 32 cartas, planetas de origem dos pilotos, etapas e conquistas com tema espacial;
  Garagem → Hangar. Ícone e cartões de setor novos. Som do propulsor sintetizado de novo.
- O id do pacote Android foi mantido para a atualização instalar por cima e migrar o progresso.

## Revisão 4 — telas no estilo das novas referências

- **Hangar**: nave numa plataforma holográfica, 5 etiquetas das peças equipadas (nível + efeito real em %,
  calculado por `ShipStats.part_bonus`) ligadas à nave por linhas; inventário em grade (20 vagas, +5 por
  20 materiais, até 40) com selo ↑ quando a peça é melhor ou pode fundir; fundir tocando em duas peças
  iguais, arrastando uma sobre a outra ou com "Fundir tudo"; equipar tocando na etiqueta ou arrastando;
  **Sortear peça** (créditos, categoria aleatória, nível base = nível da Oficina com chance de +1/+2 que
  cresce com o *nível de sorteio* 1–10), pop-up de probabilidades e de novo nível de sorteio; caixa de
  fragmentos mantida.
- **Cartas**: 3 cartas verticais lado a lado sobre a corrida pausada (selo raridade · categoria, ícone,
  nome, descrição, duração e barrinhas do progresso de sinergia da categoria).
- **Resultado em 2 telas**: classificação com pódio (retratos, coroa, blocos 1-2-3, confete) e lista
  com diferenças; depois recompensas em cartões (créditos, fragmentos, materiais, XP, maestria, passe,
  peça nova).
- **Tela de carregamento** com arte do jogo (abertura do app e trocas menu ↔ corrida) e splash nativo.
- Corrida: naves rivais que passam colado na câmera somem por um instante (não cobrem a tela); mensagens
  viraram "pílulas" discretas (no máximo 2) e a classificação some durante a escolha de cartas.

## Revisão 5 — chegada, traçados e power-ups (feedback do usuário)

- **Travamento na linha de chegada corrigido**: quando o jogador era o último a cruzar, a simulação entrava em
  FINISHED, o relógio da corrida parava e a tela de resultado nunca abria. Agora a espera usa um contador de
  quadros reais (resultado em ≤2,5 s). Verificado com `--qa-jump=200` (leva o pelotão a 200 m da chegada).
- **Traçados novos e variados** (`tools/tracks/gen_circuits.py`): cada circuito é montado como sequência de
  elementos — retas, curvas de 90°, curvas longas, grampos de 180°, chicanes, "S" e curvas ao contrário
  (trechos côncavos) — e fechado ajustando as retas. Cada estilo tem sua receita (velocidade = retas enormes
  e grampos; técnico = grampos, chicanes e curvas ao contrário; montanha = zigue-zagues com desnível, etc.).
  Mesmos 24 ids/nomes; 8–22 curvas por volta (antes 3–14), raio mínimo 24–35 m.
- **Mais pontos de power-up**: 3 portões de cartas por volta (antes 2), posicionados no trecho mais reto perto
  de 20%, 47% e 74% da volta; e **placas de turbo** na pista (3–8 por volta, na saída das curvas, alternando a
  faixa): passar por cima dá +7% de máxima e aceleração por 1,6 s. A IA habilidosa também busca as placas.
  Minimapa mostra as placas (pontos laranja).
- Grande Final (etapa 30) no Labirinto de Cristal com largada em P3 (Revisão 6: ~48% de vitória com o carro
  recomendado em 60 simulações; P4 caiu para ~30% com mísseis e batidas).

## Revisão 7 — acabamento visual (menus, animações e sombras)

- **SkinBox** (`src/ui/skin_box.gd`): caixa vetorial em camadas usada em painéis e botões — sombra projetada,
  "lábio" 3D inferior nos botões (afunda ao tocar), brilho superior, sombreado na própria cor e friso de luz.
  Nítida em qualquer resolução (sem texturas).
- Botões: squash ao tocar + mola ao soltar; ações principais com faixa de brilho que varre (`Shine`).
- Fundo animado das telas internas (`space_backdrop.gdshader`): gradiente, nebulosas que derivam, estrelas com
  paralaxe e cintilação, vinheta. Barra superior em vidro com sombra, filete âmbar animado e título com contorno.
- Transições: a tela nova desliza do lado de onde veio; a antiga sai para o outro lado. Itens das listas entram em
  cascata. Tela inicial: painel sobe, atalhos entram pelas bordas e flutuam; selos de pendência pulsam.
  Moedas contam do valor antigo ao novo e o chip dá um pulo. Toasts com entrada/saída elásticas.
- Corrida: **sombras reais** das naves na pista também na qualidade Média (1 cascata curta, filtro suave);
  Alta usa 2 cascatas. Sombra de contato mais definida sob cada nave. **Rastros de fita** nas pontas das asas
  (aparecem com velocidade, turbo e curvas). Pódio com blocos 3D; cartas raras com brilho varrendo.



- **Corrida**: simulação fixa a 60 Hz separada da renderização (interpolação). 3 faixas de 3,5 m; troca suave com tempo
  dependente de Controle, recarga curta, limites de pista. Velocidade em curva = √(aderência·raio) com antecipação de frenagem;
  vácuo atrás de outra nave; contato lateral ao trocar de faixa faz a nave voltar e ambos perdem velocidade (armadura/escudo
  reduzem); bloqueio traseiro sem atravessar; anti-travamento.
- **Largada**: segurar durante 3-2-1 carrega o turbo; janela verde (≈72–90%, ajustada pelo piloto) = largada perfeita;
  passar de 100% superaquece (largada fraca). Sem turbo infinito.
- **Portões**: 3 por volta (~20%, 47% e 74%, deslocados para o trecho reto mais próximo). **Placas de turbo**: +7% de máxima por 1,6 s na faixa marcada. Tempo congela, 3 cartas por raridade ponderada, 1 escolhida; IA escolhe pela mesma regra.
  6 tipos de carta × 4 raridades (ver Revisão 6). IA e piloto automático escolhem reta/curva/saída pela
  fração de reta dos próximos ~12 s de pista. Configuração "sem ataques" remove o míssil para todos.
- **IA**: agressividade, consistência, estilo, preferência de faixa, leitura de corrida por liga, erros ocasionais.
  Mesma física e regras do jogador — sem bônus ocultos nem rubber-band.
- **Balanceamento**: rivais usam `ai_level` da etapa − 0,9 (± dispersão, + bônus de raridade). Simulação automatizada garante:
  com a nave recomendada o objetivo sai em ≥40% das tentativas; com 3 níveis a menos, raramente.
- **Peças**: 5 categorias × níveis 1–13; merge só de mesma categoria e nível; visual muda nos níveis 3, 6, 9 e 12.
- **Pilotos**: 26 originais, 6 raridades (com Mítico), 4 atributos, habilidade, 2 cartas favoritas, maestria 1–10 (XP por corrida + materiais),
  condição (−6%/corrida, +15%/hora; penalidade pequena só abaixo de 50%).
- **Economia** (desde a revisão 21): só três moedas — Moedas (`credits`: sorteio/compra de peças, recuperar condição), Peças de
  piloto (`tokens`: recrutar) e Diamantes (premium: caixa de peça, +5 vagas, maestria e Loja). Fragmentos/Materiais foram extintos.
  Recompensas por posição. Diamantes (premium, começam em 0): só por compra real na Play Store ou anúncios (máx. 10/dia).
- **Save**: `user://apexrush_profile.save` + `.bak`; envelope com assinatura e SHA-256; escrita atômica (tmp → verificação → rename);
  carrega principal → backup → perfil novo; migração por versão; autosave 1,5 s após mudanças e ao pausar/fechar o app.

## Revisão 8 — hangar-oficina e retratos dos pilotos (feedback do usuário)

- **Layout do Hangar em telas altas** (ex.: 720×1560): a janela 3D cresce com a altura da tela, as etiquetas
  de baixo descem junto e a câmera inclina para a nave cair no centro da janela (`screen_focus_y`), em qualquer proporção.
- **Hangar 3D de verdade** (`src/world/hangar_builder.gd`): oficina fechada com piso de chapas e faixa zebrada,
  elevador com anéis de luz, bancada com ferramentas na parede, armários, prateleiras com caixas, monitores animados,
  braço robótico, pôsteres, motor reserva e portão para o espaço com campo de força. Construído na primeira visita,
  longe da pista, e escondido nas outras telas.
- **Equipe trabalhando** (`src/world/mechanic_npc.gd`): soldador (faíscas e luz piscando), mecânico com chave,
  engenheira com tablet, um carregador andando pela oficina e um drone de inspeção. A equipe fica atrás da nave e a
  câmera automática faz um vaivém pelo 3/4 dianteiro (arrastar ainda gira livremente), então ninguém tapa a nave.
- **Retratos dos 16 pilotos** (estilo anime, revisão 9 — substituídos na revisão 11): personagens originais em SVG (`assets/portraits/`, gerados por
  `tools/portraits/gen_portraits.py`) com olhos grandes em degradê e brilhos, cabelo em mechas com contorno único,
  reflexo e sombra da franja, blush e roupas com sombra de cel, sobre fundo pastel com brilhos. Toques espaciais:
  alienígena de antenas, elfo estelar, androide, ciborgue, alienígena de chifrinhos, capuz de lobo e tiara de gata. Aparecem na escolha de pilotos, pódio e recompensas; na corrida todos seguem de capacete.
  Bloqueados ficam escurecidos com cadeado no canto. Sem cópia de personagens de terceiros.

- **Botões (revisão 10)**: `SkinBox` com lábio 3D vira botão chanfrado — contorno escuro, face em degradê
  vertical, faixa de brilho "vidro" que some até o meio, linha de luz interna, lábio mais alto e sombra projetada.
  Texto branco em fonte Black com contorno na cor escura do botão; brilho deslizante também nos verdes.

- **Retratos dos pilotos (revisão 11)**: ilustrações enviadas pelo usuário (feitas por ele no Google Gemini), recortadas
  em `assets/portraits/<id>.png` (384×384, importação WebP). Elenco ampliado para 20 pilotos com 4 novos:
  Tomás Ventura (incomum), Zeke Verdano (raro), AURA-7 (épico) e Ignis Brasa (lendário). Perfis antigos recebem os
  novos pilotos na migração. Nomes refeitos para combinar com cada ilustração (ids internos mantidos, saves
  compatíveis): ex. BIPO-9 (robô), Kit Raposo (raposa), Elarion Vey (elfo), Nyx Cometa. O gerador SVG (`tools/portraits/gen_portraits.py`) fica como alternativa.

- **Raridade Mítico (revisão 12)**: 6 pilotos (Barão Ferrugem, Capitão Halley, Soberano Zyx, Dr. Quasar & Pip,
  Orion Mascarado, Rico Turbina), atributos 82–90. Recrutar exige 20 etapas de liga concluídas e 60 tokens; não aparecem como
  rivais. Seção própria na tela de Pilotos; conquista "Panteão Mítico" (26 pilotos). Retratos: segunda
  prancha 3×2 enviada pelo usuário (personagens originais feitos no Gemini); a primeira, que reproduzia personagens
  de terceiros, não foi usada. Sem arte, o retrato cai no capacete procedural.

- **Hangar e ícones (revisão 13)**: cada nível de peça (1–13) tem cor própria na nave (prata → azul → verde →
  roxo → ouro, igual às etiquetas) e, entre as trocas de modelo, cada nível acrescenta detalhes (anéis nos bocais,
  aletas, winglets, canards, anéis de escudo giratórios, núcleo pulsante). Rivais mantêm a cor da equipe. Sem
  linhas ligando etiquetas e sem pop-ups ao sortear/fundir/equipar: a peça salta no lugar e um texto curto sobe.
  Moedas agrupadas numa barra única. Ícones de menu/moedas: Fluent Emoji 3D (MIT); peças e cartas: vetoriais
  próprios (IconArt: contorno, gradiente, brilho).
- **Áudio, ícones da corrida e submenus (revisão 14)**: todos os sons trocados por pacotes livres — Kenney
  Interface/Sci-Fi/Impact/Digital/Jingles (CC0) e músicas de Tanner Helland (CC BY 4.0: "Daybreak" no menu,
  "Syntheticity" e "Now or Never" sorteadas na corrida), com crédito em Ajustes. Áudio aceita .ogg e .wav (loops de
  motor sem emenda). Cartas, efeitos ativos e mensagens da corrida usam ícones Fluent Emoji 3D. Ligas (uma divisão por
  vez com setas e medalha), Missões (abas Diárias/Conquistas) e Passe (cabeçalho com nível + abas
  Recompensas/Desafios) foram redesenhados com `ListKit`: menos texto, recompensas em ícones, um botão por linha.
- **Painel de bordo e abertura (revisão 15)**: rodapé da corrida virou um painel horizontal (`RaceDash`) com
  velocidade digital, rampa de 28 segmentos verde→vermelho e barra de TURBO em células. Na contagem a barra mostra a
  carga da largada (colchetes na faixa verde, ponteiro, "SEGURE"/"SOLTE!"/"QUENTE!"); na corrida enche com placas,
  saídas de curva e impulsos... (revisão 16: removida a pedido) — depois da largada o painel mostra só o
  velocímetro, com rampa maior e escala em km/h; a barra de carga aparece apenas na contagem. "LARGADA!"
  some em menos de 1 s. Tela de abertura/carregamento usa a arte enviada pelo dono do projeto, com a barra mantida.

- **Economia, Cosmos Prix e Loja (revisão 17)**: o vencedor de cada corrida recebe exatamente o custo de um sorteio de
  peça no Hangar; 2º 75%, 3º 60%, 4º 48%, 5º 38%, 6º 30%, 7º 24%, 8º 18% (no Cosmos Prix, com 16 naves, a mesma escala
  esticada). O Grand Prix passou a se chamar **Cosmos Prix**. Nova **Loja** (botão na tela inicial), só com moedas do
  jogo — sem dinheiro real e sem anúncios: presente diário grátis, caixa de peça e peça do dia com 20% de desconto (uma
  compra por dia), pacotes de Fragmentos, Materiais e Tokens pagos com créditos (preço proporcional ao custo do
  sorteio) e atalho para recrutar pilotos (`ShopSystem`, `shop_screen.gd`).
- **Diamantes (revisão 18)**: nova moeda premium. Todos começam com **0** (saves antigos migram com 0). Na Loja tudo é
  comprado com diamantes (caixa 25, peça do dia 40, pacotes de Fragmentos/Materiais/Tokens 10–130); o presente diário
  continua grátis. Diamantes só entram por:
  - **dinheiro real**: 6 pacotes (`diamonds_30` … `diamonds_2600`, R$ 1,99–99,90 de referência) pelo autoload `Billing`,
    que usa o plugin oficial GodotGooglePlayBilling (credita uma vez por token de compra e consome; recupera compras
    pendentes ao conectar). Sem o plugin no APK (build de teste atual) a compra mostra que só funciona na Play Store;
  - **anúncios**: +2 por anúncio, no máximo **10 por dia**. Ainda sem rede de anúncios: a Loja mostra um anúncio de teste
    de 5 s. Para valer de verdade falta integrar o AdMob.
  Fragmentos ganharam ícone de peça de quebra-cabeça; o cristal agora é o diamante. Tocar nos diamantes da barra abre a Loja.
  Para cobrar de verdade: conta de desenvolvedor Google Play, app publicado (teste interno) com nome de pacote próprio,
  produtos consumíveis com os mesmos ids, keystore de release, build Gradle com o plugin em `addons/GodotGooglePlayBilling`.
- **Ícones e botões (revisão 19)**: ícones de menu e das peças trocados por ícones do game-icons.net (CC BY 3.0,
  Lorc/Delapouite/Sbed) estilizados num único padrão de jogo — degradê, relevo, contorno escuro e sombra
  (substituídos na revisão 20 pelos ícones 3D renderizados).
  Botões refeitos (`SkinBox`/`UI.button`): contorno na cor do botão (não preto), espessura 3D mais fina, face em degradê
  limpo sem faixa escura, brilho que some suave, sombra curta embaixo (sem auréola), texto escuro no amarelo e branco com
  contorno fino nos coloridos. Botões redondos da tela inicial viraram discos com aro, degradê e brilho de vidro.

- **Etapa 1 — interface premium (revisão 20)**: ícones renderizados em 3D no Blender/Cycles (luz de estúdio, metal,
  verniz, reflexos e sombra de contato): medalhões de menu com aro dourado, moedas sob medida (moeda de ouro com foguete,
  diamante lapidado, quebra-cabeça para Fragmentos, lingotes para Materiais, medalhão com capacete para Tokens) e peças
  da nave modeladas arredondadas (tingidas pela cor do nível). Fontes trocadas por Lilita One (títulos/botões/números) e
  Nunito (textos). Painéis com luz de cima para baixo sem faixas. Brilho passando pelos ícones (shader
  `icon_shine.gdshader`), botões redondos com mola ao toque e toque na moeda da barra explica para que ela serve.
  Próximas etapas: 2) corrida — feed de eventos ao lado, pista mais larga e direção contínua; 3) pistas e placas;
  4) pilotos, animações dos poderes e sons.
### Revisão 21 — só três moedas
- Pedido: as únicas moedas são a Moeda e o Diamante, mais as peças para ganhar pilotos; o que era pago com as outras passa a
  custar diamantes.
- `Economy.CURRENCIES` = credits ("Moedas"), tokens ("Peças de piloto", chave antiga mantida no save) e diamonds.
- Caixa de peça no Hangar: 25 diamantes (antes 25 fragmentos). +5 vagas: 10 diamantes (antes 20 materiais). Maestria:
  `DriverSystem.mastery_cost(m)` = 2 + 2m diamantes (antes materiais). Recuperar condição continua em Moedas.
- Corridas pagam só Moedas e XP. Recompensas de passe/missões/conquistas que davam Fragmentos/Materiais viraram Moedas
  (`Economy.LEGACY`: fragmento = 15, material = 40); `Economy.grant` converte qualquer recompensa antiga do mesmo jeito.
- Save v4: Fragmentos e Materiais guardados viram Moedas na migração.
- Loja: saíram os pacotes de Fragmentos e Materiais; ficam os de Peças de piloto (diamantes). Presente diário só em Moedas.
- Ícone novo da Peça de piloto: quebra-cabeça laranja com capacete em relevo (render 3D). Barra do topo com ícones maiores.

### Revisão 22 — Etapa 2: corrida (feed lateral, direção livre, pista larga)
- Pesquisa: jogos de corrida mobile usam metades da tela para virar (Asphalt "tap steer": segurar vira);
  "kill feed" de jogos competitivos = fila curta, limitada, perto das informações relacionadas.
- **Pista mais larga**: 5 faixas de 3,4 m (`TrackData.LANES`/`LANE_MAX`/`ROAD_HALF` = 8,5 m, `X_MAX`); shader do
  deque com divisórias para N faixas; arco de largada e portões escalados (`TrackBuilder.ARCH`); placas de turbo em
  −2..2. A IA continua em faixas (agora −2..2), com a mesma busca de faixa interna ±1 nas curvas.
- **Direção livre do jogador** (`Racer.free_steer`, `RaceSim.player_steer(dir, fresh)`, `_steer_move`): toque curto
  desloca ~1,7 m (meia faixa); segurar vira continuamente, de 6 a 14 m/s em 0,55 s; ao soltar a nave endireita
  rápido. Asas melhores e cartas de troca viram mais rápido. Bordas seguram a nave (evento `edge`). Contato lateral
  empurra de lado (`_steer_contact`) e só pune quem estava fechando o outro (`_steering_into`).
- HUD: sinal `steer(dir, fresh)` com vários dedos (vale o último; arrastar para a outra metade troca o lado), teclas
  ←/→ seguradas; dica "toque para desviar um pouco / segure para virar mais rápido". Nave inclina e aponta o nariz.
- **Feed lateral** (`RaceHUD.feed_event`): abaixo do nome do circuito, até 4 itens de 4 s que entram deslizando —
  ultrapassagens (feitas e sofridas), cartas que cada rival pega, mísseis, escudos, batidas, sinergias, placas e
  voltas. No centro da tela ficam só largada, última volta e bandeirada.
- Equilíbrio conferido com 150 corridas da etapa 30: 55/150 vitórias (antes 54/150). O teste de equilíbrio usa
  40 corridas nas etapas em que é preciso vencer.
- QA: `--qa-steer=t0,t1,dir` segura a direção na corrida de teste.

### Revisão 23 — Etapa 3: visual das pistas e placas
- Pesquisa: em WipEout a pista é o foco do jogador; textura com ranhuras e chevrons/placas bem cuidados reforçam
  a velocidade, e o ambiente é dividido em trechos com ritmo e peças grandes que viram marca da pista.
- **Deque** (`space_road.gdshader`): todas as linhas com borda suave por `fwidth` (sem serrilhado), emendas
  chanfradas entre painéis, ranhuras finas no sentido da pista, setas suaves no centro das faixas, divisórias em
  cápsula (pontas arredondadas) e pulsos de energia correndo nas bordas.
- **Trilhos arredondados**: perfil com normais suaves no topo (`_loft(..., hard)`) e faixa de luz com pulsos
  (`rail_glow.gdshader`).
- **Placas de curva 3D** (`_corner_signs`, `sign_chevron.gdshader`): corpo arredondado com espessura sobre um poste
  no trilho e face com três chevrons por SDF acendendo em sequência para o lado da curva. Substituem a seta em
  textura de 128 px. Duas MultiMesh para todas as placas.
- **Painéis de patrocinadores** (`holo_ad.gdshader`): cantos arredondados, moldura luminosa, brilho que varre o
  painel e corpo com espessura + braço de suporte (`AdFrames`).
- **Pilares de luz nas retas** (`_pylons`, `track_pylon.gdshader`): a cada 24 m nos dois trilhos, com uma onda de
  luz correndo no sentido da corrida (ritmo de velocidade). Uma MultiMesh.
- **Placas de turbo** (`boost_pad.gdshader`): base arredondada com moldura e quatro chevrons arredondados acendendo
  para a frente, numa malha só (antes eram duas).
- Ferramentas: `TrackBuilder.rounded_slab` e `TrackBuilder.cylinder` geram peças arredondadas com normais suaves.

### Revisão 24 — Etapa 4: animações dos poderes, sons e pilotos
- Pesquisa/princípios de efeitos de jogos de ação: camadas (antecipação → ação → impacto → dissipação),
  clarão curto antes da bola de fogo, brasas com gravidade, cor própria por poder e som próprio por evento.
- **Míssil**: clarão + anel ao sair, rastro de fita na cauda, mira vermelha (anel + três marcas arredondadas) presa
  no alvo que gira, fecha e pisca mais rápido conforme o míssil chega; explosão em camadas (`_explosion`: clarão,
  bola de fogo procedural `fireball.gdshader` que vira fumaça e se desfaz, brasas, onda de choque e faíscas).
- **Escudo**: surge com mola e onda hexagonal (`shield_up`); ao perder a última carga estilhaça em placas
  hexagonais que giram e somem (`shield_break`).
- **Impulso**: imagens fantasmas da própria nave ficam para trás (`_afterimages`, `ghost.gdshader`), túnel de riscos
  de luz em volta da nave (`speed_tunnel.gdshader`, só nas laterais/topo) e onda de choque.
- **Reta**: os rastros de fita das asas ficam dourados, largos e intensos (`ShipVisual.power_trail`).
- **Curva**: anéis com arcos tracejados girando (`gyro_ring.gdshader`). **Saída**: três pulsos de anel em sequência
  atrás da nave + brasas.
- **Sons novos** (CC0 Kenney, montados por `tools/audio/build_power_sfx.py`): `missile_launch`, `explosion`,
  `shield_up`, `shield_break`, `boost`, `exit_burst`, `lock_warn` (alerta quando um míssil mira você). Rivais
  próximos tocam mais baixo. `CardFX._sfx` usa o autoload em tempo de execução.
- **Pilotos**: retratos sem as iniciais por cima da arte; degradê na cor da raridade na base; brilho diagonal nos
  épicos/lendários/míticos; retrato em destaque "respira" (zoom/flutuação lenta); selo de raridade com estrelas;
  barras de atributos enchem em cascata.

### Revisão 25 — Etapa 5: vida e peças-assinatura em volta das pistas
- Pesquisa: a Vector Unit ([Making Tracks](https://www.vectorunit.com/blog-posts/2016/12/14/making-tracks)) monta
  cada pista em torno de "momentos-chave" — peças cenográficas únicas que guiam o olhar nas curvas; MX Nitro e
  WipEout tratam a identidade visual de cada pista como prioridade. Daí: **uma peça-assinatura animada por circuito,
  ligada ao nome**, posta à frente da entrada da curva mais forte (onde o jogador está olhando), mais vida no céu.
- `src/racing/track_life.gd` (`TrackLife`): monta tudo depois do `EnvironmentBuilder`. Animação quase toda por
  shader (TIME + `INSTANCE_CUSTOM` em MultiMesh, custo zero de CPU) em `assets/shaders/life/`; peças grandes giram
  com `SpinNode` (`src/racing/spinner.gd`). Quantidades caem em qualidade média/baixa.
- Em todo circuito: **arquibancadas com torcida** dos dois lados da largada (bonecos pulando, flashes de câmera;
  a torcida empolga na largada `set_hype` e solta **fogos na chegada** do jogador `celebrate`) e estrelas cadentes.
- Peças por circuito: Estação Rubra — estação em anel girando com janelas acesas + tráfego; Anéis Azulinos — anel de
  gelo com blocos em órbita + águas-vivas espaciais; Cinturão Condor — cinturão de asteroides sob a pista +
  cargueiros; Sol de Sahrim / Miragem Solar — coroa solar com labaredas (+ espelhos girando e torre com feixes);
  Arena Nebulosa / Velódromo Celeste — arquibancadas nas curvas, fogos, nebulosas, telões; Abismo de Lúmen / Rota do
  Vazio — discos do buraco negro girando, destroços espiralando e esquentando, lanternas, águas-vivas; Labirinto de
  Cristal — cristais gigantes pulsando; Corredor do Trovão — tempestade com relâmpagos; Anel Solaris — mundo-anel
  colossal girando; Baía dos Cometas — cometas cruzando o céu; Passagem Gelada — aurora + neve presa à câmera;
  Cânion Ferrugem-7 — paredões + sondas de mineração com feixes; Vórtice Neon — vórtice espiral no céu + fogos;
  Marina Estelar — farol com feixes girando, píer com naves; Engrenagem Lunar — engrenagens douradas engrenadas
  girando diante de uma lua; Doca Nova Albia — nave gigante em construção com faíscas de solda + tráfego intenso;
  Marés de Aquária — globos de água; Vale dos Meteoros — chuva de meteoros + clarões de impacto; Prisma Cósmico —
  prisma girando que abre a luz em feixes de arco-íris; Grampo de Quartzo — turbina de cristal + agulhas de quartzo;
  Anel de Mach — esquadrilhas de jatos em V com rastros.
- Teste novo `test_track_life_signatures`: todo circuito tem torcida, peça própria, fogos na chegada e as
  combinações não se repetem.

### Revisão 26 — pronto para a Google Play (compras, anúncios, AAB e ficha)
- **Compras:** plugin oficial GodotGooglePlayBilling 3.3.0 (Billing Library 9.1.0) em `addons/`. `Billing` agora confere
  a assinatura RSA de cada compra com a chave de licenciamento (`Billing.verify_signature`) antes de entregar diamantes.
- **Anúncios:** plugin AdMob v7.0 (Mobile Ads SDK 24.9) + autoload `Ads` (`src/economy/ads.gd`): consentimento UMP
  (formulário só onde a lei exige), anúncio premiado pré-carregado com novas tentativas, classificação máxima "T",
  diamantes só com a recompensa confirmada. Builds de depuração sempre usam os IDs de teste do Google.
  Configurações ganhou a seção PRIVACIDADE (política + "Privacidade dos anúncios").
- **Configuração única:** `config/monetizacao.cfg` (IDs do AdMob, chave de licenciamento, link da política), lida por
  `MonetizationConfig`; os testes recusam IDs com formato errado e o ID de teste em modo real.
- **Build:** pacote `com.cosmoracers.game`, versão 1.0.0, targetSdk 36 / minSdk 24, build Gradle. O CI instala o
  template Android, gera o APK de teste e, com os segredos `ANDROID_UPLOAD_*`, o **AAB assinado** para a Play Store.
- **Loja:** `docs/privacidade.html` + `docs/index.html` (GitHub Pages em `/docs`), `docs/play-store/` com GUIA passo a
  passo, FICHA (pt-BR/en), SEGURANCA_DADOS, CLASSIFICACAO e gráficos gerados por `tools/store/gen_store_art.py`.
- Testes novos: `test_monetization_config`, `test_purchase_signature`, `test_ads_fallback`.

### Revisão 27 — interface, sons e direção refeitos
- **Direção:** a nave responde no primeiro passo e acelera de lado sem degraus; toque curto usa mola criticamente
  amortecida, inverter o lado passa por zero sem tranco e a borda freia macio. Arrastar o dedo ~50 px já inverte.
  A nave inclina com mola, tem jatos laterais, e a câmera acompanha e antecipa a curva. Rastros mais finos.
- **Interface v4:** barra inferior com 5 abas (`Dock`), cabeçalho temático por tela (`HeaderBar`), texturas próprias
  (`tools/ui/gen_ui_tex.py`), fundo espacial com nebulosa e planeta na cor da tela, painéis/botões/barras novos
  (`SkinBox`, `BarBox`, `ToggleSwitch`, `ArtCard`). Todas as telas revistas.
- **Animações:** telas deslizam na direção da aba, também por gesto de arrastar; itens assentam com mola; pódio sobe
  3º → 2º → 1º, estrelas caem uma a uma, prêmios contam de 0; pré-corrida com roleta que estala.
- **Sons:** 10 efeitos novos e vento lateral em loop (`tools/audio/build_ui_sfx.py`); a música abaixa nas vinhetas.
- **Correções:** barras finas e botões em pílula às vezes não eram desenhados (triangulação do motor falhava →
  `SkinBox.fill_convex`); o feixe do farol da Marina Estelar cobria a tela.
- **Testes:** `test_steer_smooth`; `test_balance` dividido por etapa e o CI roda a suíte em 6 processos paralelos.

### Revisão 28 — corridas, pistas e mundos refeitos
- **24 mundos próprios** (`data/worlds.json`, `WorldData`): cada circuito tem céu panorâmico exclusivo
  (`tools/textures/gen_skies.py`), luz, névoa, planetas, paleta de pista, relevo, construções, arcos, túneis e clima.
- **Relevo de verdade** (`TerrainBuilder`): dunas, cânion, neve, crateras, ilhas com mar, lava, floresta luminosa, mar de
  nuvens ou vazio com asteroides. Um campo de distância garante que o chão nunca invade o vão da pista.
- **Cenário** (`SceneryBuilder` + `MeshKit`): 39 modelos procedurais de cantos arredondados, em MultiMesh por setor.
- **Pista nova** (`TrackBuilder`): deque com placas, juntas, marcas de uso e LED correndo; barreiras, pilares, 6 tipos de
  arco, 3 de túnel, portão de cartas com cortina de energia, zebra só nas curvas, inclinação suave nas curvas (só visual).
- **Corrida**: câmera dá a volta na nave na contagem e na chegada, deita com a curva; riscos de velocidade, faíscas e
  raspada na barreira novos; chuva com relâmpagos, neve, poeira, brasas, esporos e pétalas (`weather.gdshader`).
- **Cartões dos circuitos**: foto real de cada pista (`assets/ui/cards/<id>.jpg`, `tools/textures/gen_cards.py`).
- **Desempenho** (qualidade média): montagem do mundo em menos de 0,5 s, 55–105 draw calls, ~250 mil triângulos.
- **Testes**: `test_worlds_are_unique_and_clear` e `test_meshes_face_outward`.

### Revisão 29 — economia mais justa, Passe Premium e hangar refeito
- **Menos moedas** em todas as fontes: vencer paga até 45% de um sorteio (corrida livre, metade); peça no pódio é
  por chance (30/15/8%); começo com 600 moedas; missões, passe, conquistas, Cosmos Prix e venda de peças reduzidos.
  Na simulação de 30 etapas o jogador faz 35–39 sorteios (antes, cerca de 110).
- **Passe em duas trilhas**: grátis e **Premium** (produto `racing_pass`, R$ 14,90, consumível, vale a temporada em
  andamento): 30 prêmios maiores, +20% de XP do passe e entrega na hora dos níveis já alcançados.
- **"Fundir tudo" removido**: fundir é só tocando em duas peças iguais ou arrastando uma sobre a outra.
- **Hangar novo** (`HangarBuilder`, `HangarKit`): salão redondo com janela panorâmica, plataforma, braço robótico
  com cinemática, telas holográficas, tanques, bancadas e anel de luz. 138 draw calls, ~267 mil triângulos.
- **Equipe nova** (`MechanicNPC`): 4 mecânicos originais (solda, chave, prancheta, carrinho) e um robô ajudante;
  piscam, comemoram, acenam ao toque e saem da frente da câmera.
- **Foco da nave** (`main_menu.gd`): câmera amortecida com um enquadramento por peça (`PART_VIEW`); tocar na peça na
  nave ou no cartão foca; instalar aproxima, o braço trabalha e a equipe comemora; volta sozinha após 5 s.
- **Ícones das melhorias**: 65 modelos 3D (5 peças × 13 níveis) em `assets/icons/parts/`.
- **Luz**: `diffuse_burley` saiu dos shaders do mundo (dava difusa preta no renderizador de teste por software; em aparelho não foi medido).
- **Testes**: `test_hangar.gd` e `test_pass_premium`. QA: `--qa-call=inspect_<peça>|install_<peça>|tap_<x>_<y>`.

### Revisão 30 — começo zerado, ligas mais difíceis, naves dos rivais e ícones refeitos
- **Começo zerado**: 0 moedas, 0 peças de piloto, 0 diamantes, só o piloto Rafa e uma peça nível 1 por categoria.
- **Peças mais difíceis**: vencer paga 38% de um sorteio (8º, 4%); peça no pódio 15/8/4%; missões, passe, presente,
  subida de nível, conquistas e Cosmos Prix pagam menos. Na simulação a campanha leva 150–160 corridas e 60–63 sorteios (antes 80–90
  corridas), com no máximo 9 tentativas seguidas na mesma etapa.
- **Dificuldade por liga** (`tools/data/build_data.py`: `STAGE_LEVEL`, `STAGE_OFFSET`, `TIER_SPREAD`, `TIER_ACE`): com a nave no
  nível pedido, a chance de cumprir o objetivo cai de liga em liga: 80% (Bronze), 70, 62, 55, 48, 42 e 35% (Campeão). Cada
  etapa foi calibrada com corridas simuladas; uma peça a mais ajuda, 3 níveis a menos quase não passa.
- **Ás da liga**: em cada corrida um rival é mais forte que o pelotão; aparece marcado na tela de largada e com detalhes dourados na nave.
- **14 naves de rivais** (`tools/blender/build_rivals.py`, `data/ships.json`, `assets/models/rivals/`): arraia, besouro, catamarã,
  disco, agulha, tubarão, vespa, martelo, bumerangue, bigorna, anel, foguete, tridente e sidecar. Cada piloto tem a sua, na cor da
  equipe, e nenhuma se repete na mesma corrida; a luz e a chama mudam com a liga. A tela de largada mostra a nave de cada rival.
- **Ícones refeitos do zero** (`tools/blender/render_game_icons.py` + `finish_game_icons.py`): 43 modelos 3D próprios com contorno
  e luz únicos (menus, moedas, emblemas das 7 ligas, medalhas, cartas, efeitos, loja). Saíram os conjuntos de terceiros
  (Fluent e game-icons). As 65 peças foram renderizadas de novo no mesmo acabamento e o **ícone do app** é novo.
- **Cansaço do piloto**: 4% por corrida (era 6%) e recuperar cobra só a parte que falta.
- **Correções**: botão "+5 vagas" saía da tela com o inventário vazio; ficha de alguns pilotos estourava a largura; mensagem de largada cobria a classificação em telas 16:9; 6º e 7º lugares recebiam o mesmo prêmio.
- **Testes**: `test_difficulty_curve`, `test_rival_ships`, começo zerado em `test_progression`; `test_balance` mede cada etapa contra o alvo da liga.

### Revisão 31 — auditoria completa e exigências da Play Store
- **Nada pago é sorteado** (ECA Digital, Lei 15.211/2025, art. 20): saiu a caixa de peças de 25 diamantes. No lugar, **Escolher peça**
  (Hangar, mesma peça e nível que o jogador tocou), ofertas do dia com peça e nível à vista e trilha premium com cada peça definida.
  Diamantes não compram Moedas, então o sorteio do Hangar é só de quem joga. `test_nothing_paid_is_random` trava a regra.
- **Faixa etária** (`src/core/play_services.gd` + `addons/CosmoPlay`): Play Age Signals pela ponte Java do Godot; até 12 anos sem compras nem
  anúncios, 13–17 pede o responsável. Fica só na memória. Também traz a avaliação dentro do app (no máximo a cada 45 dias, após vitória).
- **Anúncios** não personalizados e até PG. **Compras**: restaurar, recibos nos Ajustes, compra pendente avisada uma vez, nova consulta ao voltar ao app.
  **Apagar progresso mantém** diamantes, recibos e passe comprados (`Profile.keep_purchases`).
- **Celular**: botão voltar em toda tela (janela → tela anterior → “Sair?”), pausa ao sair do app com contagem 3-2-1 na volta, recuo da câmera e da barra de
  gestos (`SafeArea`), qualidade automática que mede a fluidez da corrida e ajusta a resolução (`AutoQuality`), backup do Android, ícone temático.
- **Tutorial** (`Coach`, `RaceCoach`): a Nadia ensina com holofote e mãozinha: turbo na largada, virar, não bater atrás, placa de turbo (com destaque na nave e na
  placa de verdade), carta, e depois sortear, instalar e fundir no Hangar. Dá para pular; quem já jogava não vê.
- **Recompensas** mostram o que a corrida aproximou (próximo sorteio, passe, missão) e uma dica quando o objetivo não foi cumprido.
- **Início** com luz de vitrine na nave; perguntas de sair/apagar destacam a opção que não perde nada.
- **Correção**: dois pórticos e túneis tinham pontos inválidos (NaN) na malha, que alguns celulares mostram como triângulos piscando.
- **CI**: hangar e passeio completo pela interface (`tests/smoke_ui.gd`), AAB conferido em toda versão (`tools/ci/conferir_play.sh`: targetSdk, 16 KB, tamanho
  por aparelho, permissões, classes do Google) e o jogo aberto e jogado num emulador Android (`tools/ci/emulador.sh`).
  O roteiro só aprova uma etapa quando o próprio jogo registra que chegou nela (`DeviceLog`: tela, tutorial, largada, tempo de corrida, pausa). As fotos saem
  no release (`fotos-android16.zip`). O emulador desenha por software: serve para achar erros, não para medir fluidez.
- **Dicas do tutorial** com holofote: qualquer toque segue em frente (antes só o botão ENTENDI respondia).
- **Botão voltar** (`Back`, autoload): com a barra de três botões o Android avisa duas vezes o mesmo toque (apertar e soltar); a janela de saída e a pausa abriam e
  fechavam no mesmo instante. Agora cada toque vale uma vez. Achado no emulador, coberto por teste.
- **Voltar durante a lição**: a pergunta de saída abre por cima da instrutora (antes ficava escondida atrás dela e travava a tela).
- **APK de teste com o motor otimizado** (antes era o de depuração, maior e mais lento), mesma assinatura e sempre com anúncios de teste (recurso `apk_teste`).
- **Testes** novos: idade, avaliação, recuo de tela, qualidade automática, tutorial, compras após apagar o progresso, malhas sem pontos inválidos.

## Testes

`godot --headless --path . -s res://tests/run_tests.gd` (≈2630 asserções; `-- <filtro> <parte>/<total>` roda só uma parte): pista/curvatura, troca de faixa, limites, turbo e
superaquecimento, portões/cartas (6 tipos × 4 raridades)/mísseis/escudos/impulso/saída de curva, batida traseira, IA, colisões, ultrapassagens, determinismo, corrida completa,
merge (válido, 12+12=13, nível 13 não funde, categorias diferentes, mesma peça), pilotos/maestria/condição, economia, desbloqueios,
save/load, save corrompido → backup, variedade dos traçados, portões e placas de turbo, migração, GP completo, passe, missões e relógio voltando, conquistas, e simulação de
taxa de vitória por etapa.

QA visual: `-- --qa-shots=<dir> --qa-times=1,4 --qa-quit=6 [--qa-screen=garage]` tira capturas e pilota a nave sozinha (`--qa-circuit=<id>` escolhe o setor).
Extras: `--qa-give=escudo_lendario,missil_raro,rear,target --qa-giveat=<s>` aplica cartas/monta batida para prints, `--qa-cardhold=<s>` segura a tela de cartas, `--qa-finish=<s>` + `--qa-rewards=<s>` mostram as duas telas de resultado,
`--qa-nav=tela@s` troca de tela, `--qa-swipe=x0,y0,x1,y1@s` simula um arrasto, `--qa-pause=s` abre a pausa, `--qa-noui` esconde a interface, `--qa-yaw=<rad>` fixa o ângulo da câmera do menu, `--qa-call=select_first|_do_draw|_odds_modal|levelup` abre pop-ups do Hangar, `--qa-nohud --qa-hero=x,y,z` faz a câmera de pôster
usada na arte de carregamento (`tools/textures/gen_splash.py`).

## Assets provisórios (registrados)

Ver `ASSET_CREDITS.md`: áudio sintetizado é provisório e podem ser trocados
por material licenciado sem mudar código (mesmos nomes de arquivo).

## Pendências / próximos passos

- Play Store: seguir `docs/play-store/GUIA.md` (segredos da chave de upload, IDs do AdMob, produtos, chave de licenciamento, GitHub Pages).
- Validar o APK em aparelhos reais (desempenho do renderizador Mobile, fallback para OpenGL em aparelhos sem Vulkan).
- Substituir áudio sintetizado por gravações licenciadas; arte pintada para cartões.
- LOD extra para cenário em aparelhos fracos (hoje: a qualidade automática baixa a resolução em até 38% e, no último degrau, sombras, brilho e densidade).
- Tradução para o inglês (hoje o jogo é só em português; a ficha em inglês já está escrita).
