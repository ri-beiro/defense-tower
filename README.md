# COSMO RACERS

Corrida espacial estratégica 3D para Android (retrato), feita em **Godot 4.8** (GDScript tipado,
renderizador Mobile). Naves cartoon fofinhas correm em pistas flutuantes no espaço, passando por
planetas com anéis, nebulosas, cinturões de asteroides, estações orbitais e até um buraco negro.
Inspirado na estrutura de jogos de corrida "idle" estratégicos, mas totalmente original:
naves, pilotos, setores, cartas, marcas e arte próprios.

- 3 faixas, toque esquerda/direita para trocar de faixa, segure na contagem para carregar o turbo
  da largada (janela verde, superaquecimento se passar do ponto).
- 8 competidores por etapa (16 no Cosmos Prix) com IA própria (agressividade, consistência,
  estilo, preferência de faixa, erros ocasionais) — **sem vantagens ocultas nem rubber-band**.
- Portões de habilidade: a corrida pausa, você escolhe 1 de 3 cartas espaciais (32 cartas, 5 categorias,
  sinergias — Hiperpropulsão, Escudo de Plasma, Laser, Míssil Teleguiado, Buraco de Minhoca…). Modo "sem ataques" nas configurações.
- Hangar 3D: 5 peças da nave (Propulsor, Casco, Asas, Escudo, Reator), fusão (merge) até o nível 13,
  5 visuais por peça que mudam a aparência da nave.
- 16 pilotos originais com raridade, atributos, habilidade, cartas, maestria e condição.
- 30 etapas em 7 ligas, 24 setores espaciais originais (8 temas, 6 iluminações), Cosmos Prix de 4 rodadas.
- Economia offline (créditos, fragmentos, materiais, tokens), Racing Pass gratuito, missões diárias
  com proteção contra mudança de relógio, 22 conquistas.
- Save local versionado com checksum, escrita atômica, backup e recuperação.

## Rodar

```bash
godot --path .                     # editor/jogo
godot --headless --path . -s res://tests/run_tests.gd   # testes automatizados
```

## APK

O workflow `.github/workflows/android.yml` roda os testes, exporta o APK (preset "Android",
`export_presets.cfg`) e o publica como pré-lançamento `apk-build-N` nas Releases do GitHub.
O keystore de depuração em `android_keys/` mantém a mesma assinatura entre builds (instalar por
cima preserva o progresso).

## Estrutura

Veja `PROJECT_STATUS.md` (arquitetura, sistemas, fases e pendências) e `ASSET_CREDITS.md`.
