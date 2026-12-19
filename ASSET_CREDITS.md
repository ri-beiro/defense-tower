# Créditos de assets — COSMO RACERS

Todos os assets são originais deste projeto ou de terceiros com licença livre (OFL, MIT, CC0, CC BY 3.0, CC BY 4.0).
Nenhum asset, modelo, nome, logotipo, traçado ou arquivo interno de *AutoRace: Idle Racing*
ou de qualquer marca/franquia real foi usado. Marcas nos painéis holográficos são fictícias.

| Asset | Origem | Licença | Situação |
|---|---|---|---|
| Nave cartoon (25 peças GLB: propulsor, casco, asas, escudo, reator × 5 visuais) — `assets/models/ship/` | Original, gerado por `tools/blender/build_ship.py` (Blender 5.3 bpy) | Próprio do projeto | Definitivo (pode ser refinado por artista) |
| Cenário espacial (asteroides, ilhas flutuantes, cristais, estação orbital, boia) — `assets/models/space/` | Original, gerado por `tools/blender/build_space_props.py` | Próprio do projeto | Definitivo |
| Céus panorâmicos (8 temas), planetas, anel, seta de curva, painéis holográficos — `assets/textures/space/` | Original, procedural (`tools/textures/gen_space.py`, numpy + PIL) | Próprio do projeto | Definitivo |
| Texturas xadrez e brilho — `assets/textures/` | Original, procedural (`tools/textures/gen_textures.py`) | Próprio do projeto | Definitivo |
| Shaders (deque da pista, chama dos propulsores) | Original | Próprio do projeto | Definitivo |
| Fonte Lilita One (títulos, botões, números) — `assets/fonts/LilitaOne-Regular.ttf` | Juan Montoreano / Google Fonts | SIL Open Font License 1.1 (`OFL-LilitaOne.txt`) | Definitivo |
| Fonte Nunito (textos; pesos SemiBold, Bold e ExtraBold gerados da versão variável) — `assets/fonts/Nunito-*.ttf` | Vernon Adams, Cyreal, Jacques Le Bailly / Google Fonts | SIL Open Font License 1.1 (`OFL-Nunito.txt`) | Definitivo |
| Marcas fictícias (NEBULITE, ASTROPOP, ORBIVA, ZIPZAP, LUMIKA, MOONMILK, KOMETA, VOIDEX, STARBUN) | Original | Próprio do projeto | Definitivo |
| Efeitos sonoros de interface (clique, voltar, erro, recompensa) — `assets/audio/{click,back,error,reward}.ogg` | [Kenney — Interface Sounds](https://kenney.nl/assets/interface-sounds) (via [Calinou/kenney-interface-sounds](https://github.com/Calinou/kenney-interface-sounds)), recortados e normalizados | CC0 1.0 (domínio público) | Definitivo |
| Efeitos da corrida (turbo, faixa, colisão, míssil, escudo, motor, carga) — `assets/audio/{turbo,lane,collision,attack,shield,engine_idle,engine_loop,charge}.*` | [Kenney — Sci-Fi Sounds](https://kenney.nl/assets/sci-fi-sounds) (via [Boyquotes/kenney-sci-fi-sounds-for-godot](https://github.com/Boyquotes/kenney-sci-fi-sounds-for-godot)), recortados; motores convertidos em loops sem emenda | CC0 1.0 | Definitivo |
| Sons dos poderes (lançamento de míssil, explosão, escudo ligando e quebrando, impulso, saída de curva, alerta de mira) — `assets/audio/{missile_launch,explosion,shield_up,shield_break,boost,exit_burst,lock_warn}.ogg` | Montados em camadas (corte, mudança de tom, envelope) por `tools/audio/build_power_sfx.py` a partir de [Kenney — Sci-Fi Sounds](https://kenney.nl/assets/sci-fi-sounds) e [Kenney — Impact Sounds](https://kenney.nl/assets/impact-sounds) (via os repositórios Boyquotes acima) | CC0 1.0 | Definitivo |
| Batida leve — `assets/audio/bump.ogg` | [Kenney — Impact Sounds](https://kenney.nl/assets/impact-sounds) (via [Boyquotes/kenney-impact-sounds-for-godot](https://github.com/Boyquotes/kenney-impact-sounds-for-godot)) | CC0 1.0 | Definitivo |
| Bipes e power-ups (contagem, largada, portão, carta, ultrapassagem, superaquecimento, fusão) — `assets/audio/{count,go,gate,card,overtake,overtaken,overheat,merge}.ogg` | [Kenney — Digital Audio](https://kenney.nl/assets/digital-audio) (via [Boyquotes/kenney-digital-audio-for-godot](https://github.com/Boyquotes/kenney-digital-audio-for-godot)) | CC0 1.0 | Definitivo |
| Vinhetas de vitória e derrota — `assets/audio/{win,lose}.ogg` | [Kenney — Music Jingles](https://kenney.nl/assets/music-jingles) (via [Boyquotes/kenney-music-jingles-for-godot](https://github.com/Boyquotes/kenney-music-jingles-for-godot)) | CC0 1.0 | Definitivo |
| Músicas — menu "Daybreak" (`music_menu.ogg`), corrida "Syntheticity" (`music_race.ogg`) e "Now or Never" (`music_race2.ogg`) | **Music by Tanner Helland** — [github.com/tannerhelland/free-music](https://github.com/tannerhelland/free-music), convertidas para Ogg Vorbis com volume normalizado | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (atribuição obrigatória; também exibida em Ajustes) | Definitivo |
| Ilustrações dos cartões de setor — `assets/ui/cards/*.png` (8 temas) | Original, procedural (`tools/textures/gen_cards.py`) | Próprio do projeto | Definitivo (pode ganhar arte pintada) |
| Ícone do app — `assets/ui/icon*.png` | Original (render da nave + `tools/textures/gen_icon.py`) | Próprio do projeto | Definitivo |
| Tela de carregamento / abertura — `assets/ui/splash.png` | Ilustração fornecida pelo dono do projeto (arte "COSMO RACERS — Corrida Espacial"), redimensionada para 720×1560 | Fornecido pelo usuário para uso no jogo | Definitivo |
| Retratos dos 20 pilotos — `assets/portraits/*.png` | Ilustrações fornecidas pelo dono do projeto (criadas por ele no Google Gemini), recortadas de uma prancha 5×4 | Fornecido pelo usuário para uso no jogo | Definitivo |
| Retratos dos 6 pilotos míticos — `assets/portraits/{barao,halley,gladiax,quasar,orion,gravitas}.png` | Ilustrações originais fornecidas pelo dono do projeto (criadas por ele no Google Gemini), recortadas de uma prancha 3×2 | Fornecido pelo usuário para uso no jogo | Definitivo |
| Ícones de menu, moedas, cadeado, estrelas, medalhas, cartas e loja (37 PNGs 128 px) — `assets/icons/fluent/` | [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) (estilo 3D), © Microsoft Corporation, reduzidos para 128 px | MIT (texto em `assets/icons/fluent/LICENSE.txt`) | Definitivo |
| Ícones premium 3D (18 PNGs 256 px: medalhões de menu, 3 moedas, 5 peças da nave) — `assets/icons/premium/` | Renderizados no Blender/Cycles por `tools/blender/render_icons.py` (+ `finish_icons.py`). Moedas, peças e medalhões são modelos próprios; as silhuetas dos medalhões e os relevos vêm do [game-icons.net](https://game-icons.net) — **Lorc**, **Delapouite** e **Skoll** | Próprio do projeto + [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) para as silhuetas (lista em `assets/icons/premium/LICENSE.txt` e em Ajustes) | Definitivo |
| Desenho vetorial reserva dos ícones (usado só se o PNG faltar) — `src/ui/menu_icon.gd`, `src/ui/card_icon.gd`, `src/ui/icon_art.gd` | Original, vetorial desenhado em código | Próprio do projeto | Reserva |
| Hangar 3D (oficina, mecânicos, drone) e shaders do piso/campo de força | Original, procedural (`src/world/hangar_builder.gd`, `mechanic_npc.gd`, `assets/shaders/hangar_floor.gdshader`, `force_field.gdshader`) | Próprio do projeto | Definitivo |
| Ícones das cartas e moedas | Desenhados em tempo real (`src/ui/card_icon.gd`, `currency_icon.gd`) | Próprio do projeto | Definitivo |
| 24 setores (traçados) | Originais, gerados por `tools/tracks/gen_circuits.py` (sem traçados reais) | Próprio do projeto | Definitivo |

Motor: Godot Engine 4.8 (MIT).
