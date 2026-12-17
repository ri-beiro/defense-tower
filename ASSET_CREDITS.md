# Créditos de recursos

## Arte
### Modelos 3D (torres, inimigos, chefes e soldados)
Os sprites em `public/art3d/` são renderizações próprias (iluminação, cores, composição, enquadramento e contorno feitos em `tools/art3d/`) de modelos 3D low-poly texturizados criados por **[Quaternius](https://quaternius.com)**, todos em domínio público — **CC0 1.0 Universal** (atribuição opcional; creditamos mesmo assim). Os arquivos glTF foram obtidos pelo espelho [trebeljahr/quaternius-showcase](https://github.com/trebeljahr/quaternius-showcase) (cuja tabela `LICENSES.md` confirma CC0 para cada pack). São versões dos packs publicadas sob CC0 — lançamentos mais novos da Quaternius usam outra licença (QAL), e nenhum deles é usado aqui.

| Pack (Quaternius, CC0) | Uso no jogo |
| --- | --- |
| [Ultimate Fantasy/RTS — Real Time Strategy Pack](https://quaternius.com/packs/ultimatefantasyrts.html) | Torres de vigia (Sentinela), casas-torre (Bombarda), templos (Arcanista e Druida), quartéis |
| [Modular Medieval Building Pack](https://quaternius.com/packs/modularmedievalbuildings.html) | Torres de pedra recoloridas (Totem Glacial, Tesla, Balista, Obelisco) |
| [Ultimate RPG Pack](https://quaternius.com/packs/ultimaterpg.html) | Cristais das torretas, Fragmento e aglomerados de cristal do cenário |
| [Modular Weapons Pack](https://quaternius.com/packs/medievalweapons.html) | Arco e flecha da balista, escudos e espada dourada |
| [Platformer Game Kit](https://quaternius.com/packs/ultimateplatformer.html) | Canhão da Bombarda, Sabotador |
| [Animated Knight Pack](https://quaternius.com/packs/knightcharacter.html) | Guardiões e Escudeiro Rúnico (correr, golpear, respirar, tombar), elmos e espadas |
| [Animated Dinosaur Pack](https://quaternius.com/packs/animateddinosaurs.html) | Saqueador, Brutamonte, Colosso do Vazio |
| [Ultimate Animated Animal Pack](https://quaternius.com/packs/ultimateanimatedanimals.html) | Corredor, Mãe das Raízes |
| [Easy Enemy Pack](https://quaternius.com/packs/easyenemy.html) | Enxame de Larvas, Escavador, Verme das Cinzas |
| [Ultimate Space Kit](https://quaternius.com/packs/ultimatespacekit.html) | Espectro Voador, Xamã, Estilhaçador |
| [Ultimate Nature Pack](https://quaternius.com/packs/ultimatenature.html) | Árvores por bioma (pinheiros, árvores comuns, outonais, nevadas, bétulas, secas), arbustos, rochas, flores |
| [Modular Dungeons Pack](https://quaternius.com/packs/modulardungeon.html) e [Modular Dungeon Pack](https://quaternius.com/packs/medievaldungeon.html) | Arco e colunas em ruínas, estátua equestre, caveira, fogueira, pilares do céu |

### Arte vetorial original
Cenários, mapa-múndi, projéteis, partículas, ícones de interface, ícone do aplicativo e telas de abertura são **originais**, criados em código como SVG neste repositório (`src/game/rendering/art`, `src/app/art`, `public/icon.svg`). A arte SVG antiga das torres e criaturas continua no código como reserva.

## Áudio
Toda a música e todos os efeitos sonoros são **sintetizados em tempo real** com a Web Audio API (`src/game/audio/audio.ts`). Não há arquivos de áudio de terceiros.

## Fontes
- **Cinzel** — Natanael Gama, SIL Open Font License 1.1 (via `@fontsource/cinzel`).
- **Nunito** — Vernon Adams, Cyreal, Jacques Le Bailly, SIL Open Font License 1.1 (via `@fontsource/nunito`).

## Bibliotecas
- Phaser 4 (MIT), React (MIT), Vite (MIT), vite-plugin-pwa (MIT), Capacitor (MIT), Vitest (MIT), Playwright (Apache-2.0, apenas testes).

## Referências
Jogos do gênero (Kingdom Rush, Bloons TD, Plants vs. Zombies) foram citados apenas como referência de qualidade. Nenhum nome, personagem, arte, música, mapa ou texto desses jogos foi copiado.
