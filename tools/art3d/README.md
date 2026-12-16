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
OUT=../../public/art3d META=/tmp/meta-units.json node run.mjs jobs-units.mjs
```

Depois atualize `src/game/rendering/art3d.ts` (chaves, `TOWER_TOP` a partir de
`meta-towers.json` e `ENEMY_BOX` a partir de `meta-units.json`).

- Torres: 120×160 lógicos, base em (60, 140), câmera ortográfica a 32° de elevação.
- Inimigos: caixa `ENEMY_BOX`, 4 quadros do ciclo de caminhada, enquadramento pela
  união dos quadros com os pés alinhados à linha da âncora.
- Escala de renderização: 3 px por unidade lógica, contorno escuro para leitura sobre o mapa.
