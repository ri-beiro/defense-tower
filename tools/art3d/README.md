# Arte 3D pré-renderizada

As torres, torretas, inimigos e soldados do jogo são **modelos 3D texturizados** (glTF)
renderizados com three.js em Chromium headless e salvos como sprites `.webp` em
`public/art3d/`. O jogo carrega esses sprites no banco de texturas
(`src/game/rendering/textures.ts`); a arte SVG antiga fica como reserva.

Modelos: packs CC0 de [Quaternius](https://quaternius.com) — ver `ASSET_CREDITS.md`.

## Regenerar

```bash
git clone --depth 1 https://github.com/trebeljahr/quaternius-showcase .cache/quaternius
```

```bash
cd tools/art3d && npm i --no-save three@0.170.0
```

```bash
OUT=../../public/art3d META=/tmp/meta-towers.json node run.mjs jobs-towers.mjs
```

```bash
OUT=../../public/art3d node run.mjs jobs-units.mjs
```

```bash
OUT=../../public/art3d node run.mjs jobs-decor.mjs
```

```bash
node gen-index.mjs ../../public/art3d /tmp/meta-towers.json ../../src/game/rendering/art3d.ts
```

`gen-index.mjs` reescreve `src/game/rendering/art3d.ts`: chaves dos sprites, `TOWER_TOP`,
`ENEMY_BOX`, `ENEMY_CLIPS` (quadros por ciclo) e `DECOR_BOX`.

- Torres: 120×160 lógicos, base em (60, 140), câmera ortográfica a 32° de elevação.
- Inimigos: caixa `ENEMY_BOX` e três ciclos — andar (`w`, 6 quadros, loop), ataque
  (`a`, 4 quadros, loop) e morte (`d`, 4 quadros, mantém a pose final). O enquadramento
  (escala e linha do chão) vem sempre do ciclo de andar (`spec.fit`), então os ciclos não
  "pulam" de tamanho; ataque e morte usam uma tela com folga (1.6× largura, 1.5× altura,
  0.2·h abaixo do chão) — a mesma regra de `clipBox()` em `textures.ts`.
- Guardiões: correr (`r`, 6), ataque (`a`, 4), parado (`i`, 4) e morte (`d`, 4).
- Cenário: árvores por bioma, arbustos, rochas, ruínas, estátua e cristais, com as mesmas
  chaves da arte vetorial (`pine-forest-0`, `rock-1`, `ruinArch`…); âncora a 97% da altura.
- Escala de renderização: 3 px por unidade lógica, contorno escuro para leitura sobre o mapa.
