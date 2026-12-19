# Créditos de assets — COSMO RACERS

Todos os assets são originais deste projeto ou de terceiros com licença livre (OFL, MIT).
Nenhum asset, modelo, nome, logotipo, traçado ou arquivo interno de *AutoRace: Idle Racing*
ou de qualquer marca/franquia real foi usado. Marcas nos painéis holográficos são fictícias.

| Asset | Origem | Licença | Situação |
|---|---|---|---|
| Nave cartoon (25 peças GLB: propulsor, casco, asas, escudo, reator × 5 visuais) — `assets/models/ship/` | Original, gerado por `tools/blender/build_ship.py` (Blender 5.3 bpy) | Próprio do projeto | Definitivo (pode ser refinado por artista) |
| Cenário espacial (asteroides, ilhas flutuantes, cristais, estação orbital, boia) — `assets/models/space/` | Original, gerado por `tools/blender/build_space_props.py` | Próprio do projeto | Definitivo |
| Céus panorâmicos (8 temas), planetas, anel, seta de curva, painéis holográficos — `assets/textures/space/` | Original, procedural (`tools/textures/gen_space.py`, numpy + PIL) | Próprio do projeto | Definitivo |
| Texturas xadrez e brilho — `assets/textures/` | Original, procedural (`tools/textures/gen_textures.py`) | Próprio do projeto | Definitivo |
| Shaders (deque da pista, chama dos propulsores) | Original | Próprio do projeto | Definitivo |
| Fonte Titillium Web (Regular, SemiBold, Bold, Black) — `assets/fonts/` | Accademia di Belle Arti di Urbino / Google Fonts | SIL Open Font License 1.1 (`OFL-TitilliumWeb.txt`) | Definitivo |
| Marcas fictícias (NEBULITE, ASTROPOP, ORBIVA, ZIPZAP, LUMIKA, MOONMILK, KOMETA, VOIDEX, STARBUN) | Original | Próprio do projeto | Definitivo |
| Efeitos sonoros e músicas — `assets/audio/*.wav` | Original, sintetizado (`tools/audio/gen_audio.py`, numpy) | Próprio do projeto | **Provisório** (sons sintetizados; recomendável trocar por gravações licenciadas) |
| Ilustrações dos cartões de setor — `assets/ui/cards/*.png` (8 temas) | Original, procedural (`tools/textures/gen_cards.py`) | Próprio do projeto | Definitivo (pode ganhar arte pintada) |
| Ícone do app — `assets/ui/icon*.png` | Original (render da nave + `tools/textures/gen_icon.py`) | Próprio do projeto | Definitivo |
| Tela de carregamento — `assets/ui/splash.png` | Original (captura do próprio jogo + logotipo em Titillium Web via `tools/textures/gen_splash.py`) | Próprio do projeto (fonte OFL) | Definitivo |
| Retratos dos 20 pilotos — `assets/portraits/*.png` | Ilustrações fornecidas pelo dono do projeto (criadas por ele no Google Gemini), recortadas de uma prancha 5×4 | Fornecido pelo usuário para uso no jogo | Definitivo |
| Retratos dos 6 pilotos míticos — `assets/portraits/{barao,halley,gladiax,quasar,orion,gravitas}.png` | Ilustrações originais fornecidas pelo dono do projeto (criadas por ele no Google Gemini), recortadas de uma prancha 3×2 | Fornecido pelo usuário para uso no jogo | Definitivo |
| Ícones de menu, moedas, cadeado, estrelas e medalhas (17 PNGs 128 px) — `assets/icons/fluent/` | [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) (estilo 3D), © Microsoft Corporation, reduzidos para 128 px | MIT (texto em `assets/icons/fluent/LICENSE.txt`) | Definitivo |
| Ícones das peças da nave e das cartas — `src/ui/menu_icon.gd`, `src/ui/card_icon.gd`, `src/ui/icon_art.gd` | Original, vetorial desenhado em código (recebem a cor do nível/tipo) | Próprio do projeto | Definitivo |
| Hangar 3D (oficina, mecânicos, drone) e shaders do piso/campo de força | Original, procedural (`src/world/hangar_builder.gd`, `mechanic_npc.gd`, `assets/shaders/hangar_floor.gdshader`, `force_field.gdshader`) | Próprio do projeto | Definitivo |
| Ícones das cartas e moedas | Desenhados em tempo real (`src/ui/card_icon.gd`, `currency_icon.gd`) | Próprio do projeto | Definitivo |
| 24 setores (traçados) | Originais, gerados por `tools/tracks/gen_circuits.py` (sem traçados reais) | Próprio do projeto | Definitivo |

Motor: Godot Engine 4.8 (MIT).
