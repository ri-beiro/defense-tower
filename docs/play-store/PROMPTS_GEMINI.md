# Prompts para o Gemini — artes da Play Store

O jogo **já tem** todas as imagens obrigatórias, geradas a partir do próprio jogo:
ícone 512, gráfico de recursos 1024×500 e 8 capturas de tela. Elas já servem para publicar.

Os prompts abaixo são **opcionais**: servem para ter um ícone e um gráfico de recursos com cara de ilustração
profissional. Os prints (capturas de tela) **devem continuar sendo do jogo de verdade**: a Google Play não deixa
mostrar nas capturas algo diferente do que o jogo é.

## Como usar

1. Abra o Gemini (gemini.google.com) e escolha o modo de **criar imagem**.
2. **Anexe a imagem de referência** `icone_512.png` (eu mandei no chat; também está em `docs/play-store/graficos/`).
   Assim o Gemini desenha a **mesma nave** do jogo.
3. Cole o prompt inteiro (em inglês, o Gemini segue melhor os detalhes; a explicação em português está acima de cada um).
4. Gere 3–4 versões, escolha a melhor e **me mande aqui no chat**.
   Eu recorto no tamanho exato, coloco o nome “COSMO RACERS” com a fonte do jogo e troco no projeto.
5. **Não peça texto na imagem** (o Gemini erra letras). O título eu coloco depois.

> Regras que os prompts já respeitam: nave original do jogo, sem personagens, logos ou naves de filmes/jogos
> existentes, sem texto, sem selos tipo “Nº 1” ou “Grátis” (a Play Store proíbe no ícone).

---

## 1. Ícone do app (quadrado)

**O que é:** o ícone que aparece no celular e na loja. A Play Store recorta os cantos sozinha, então a imagem precisa
ser um quadrado cheio, sem bordas e sem cantos arredondados, com a nave no centro e grande.
**Tamanho final:** 512×512 (eu redimensiono). Peça em formato quadrado 1:1.

```
Create a square 1:1 mobile game app icon, full-bleed artwork with no border, no rounded corners, no text, no letters, no logos.

Subject: the exact cartoon spaceship from the attached reference image, redrawn as a polished, glossy 3D toy-like render. Keep its design: coral-red and white body with a white racing stripe ending in a lightning-bolt shape on the nose, a light-blue glass bubble cockpit with a small yellow tip, short swept-back red wings with white tips, two white side thrusters with chrome rings, and a big round chrome engine at the back.

Composition: pose the ship in a dynamic three-quarter view, nose pointing toward the lower-right corner, slightly tilted as if banking into a turn. The ship fills about 75% of the square and stays fully inside the central 80% safe area (nothing important near the edges). Bright cyan and pink engine glow and a short speed trail behind it.

Background: deep space gradient from violet (top-left) to magenta-pink (bottom), soft nebula clouds in cyan and pink, a few twinkling stars, and one small golden planet with a thin ring in the upper-right corner, slightly blurred so the ship stands out.

Style: premium casual mobile game art, soft studio lighting with a warm key light and cyan rim light, clean thick shapes, high contrast, vibrant saturated colors, smooth gradients, crisp edges, no noise, readable even when tiny. Not pixel art, not realistic, not dark.
```

**Versão alternativa (fundo mais limpo, se a primeira ficar poluída):**

```
Square 1:1 app icon, full-bleed, no border, no text. The cartoon spaceship from the attached reference (coral-red and white glossy body, white lightning-bolt stripe on the nose, light-blue bubble cockpit, short red wings, white side thrusters, round chrome rear engine) shown large and centered in a three-quarter front view, nose toward the viewer's lower-right, with bright cyan engine flames. Simple background: smooth radial gradient from bright magenta at the center to deep violet at the edges, with a few soft white sparkles. Glossy 3D toy render, soft shadows, cyan rim light, vibrant colors, very readable at small sizes. No letters, no badges, no logos.
```

---

## 2. Gráfico de recursos (banner largo da loja)

**O que é:** o banner que aparece no topo da página do jogo na Play Store e em destaques.
**Tamanho final:** 1024×500. Peça em **16:9** (eu recorto as sobras de cima e de baixo).
**Importante:** o lado **esquerdo** fica vazio porque eu coloco o título “COSMO RACERS” ali.
Deixe também uma margem em cima e embaixo, porque o recorte tira um pedaço.

```
Create a wide 16:9 promotional banner illustration for a mobile space racing game. No text, no letters, no logos, no UI.

Layout: keep the LEFT 40% of the image calm and fairly empty (only soft nebula and stars) because a title will be placed there later. Put all the action in the RIGHT 60%. Keep important elements away from the top and bottom 12% because the image will be cropped to a 1024x500 banner.

Scene: a glowing translucent race track made of light-purple energy panels with white edge lines floats in outer space, curving from the lower-left toward the right side and into the distance. Racing along it, the hero spaceship from the attached reference image, large and in the foreground on the right: coral-red and white glossy cartoon body, white lightning-bolt stripe on the nose, light-blue bubble cockpit with a yellow tip, short red wings with white tips, white side thrusters with chrome rings and a round chrome rear engine, banking into the curve with bright cyan engine flames and speed streaks. Behind it, two smaller rival ships in different colors (one blue and white, one lime-green and white) with the same cute rounded cartoon style, chasing it.

Background: deep violet-to-magenta space with cyan and pink nebula clouds, many small stars, a big golden ringed planet in the upper-right, and a distant floating crystal asteroid.

Style: premium casual mobile game key art, glossy 3D toy-like render, soft studio lighting with cyan rim light, strong sense of speed, vibrant saturated colors, clean shapes, high detail, cinematic depth of field. Family-friendly, not realistic, not dark, not pixel art.
```

---

## 3. (Opcional) Fundo para a tela de abertura / divulgação vertical

**O que é:** uma arte vertical que podemos usar em redes sociais, no “vídeo promocional” ou como nova tela de carregamento.
**Formato:** 9:16 (vertical).

```
Create a vertical 9:16 illustration for a mobile space racing game. No text, no letters, no logos, no UI.

Scene seen from slightly behind and above: the hero spaceship from the attached reference image (coral-red and white glossy cartoon body, white lightning-bolt stripe on the nose, light-blue bubble cockpit, short red wings, white side thrusters, round chrome rear engine) races toward the viewer's horizon on a glowing floating track made of light-purple energy panels with white edge lines, which twists upward into the sky. Bright cyan engine flames and speed lines. Floating crystal asteroids, a big golden ringed planet near the top, cyan and pink nebulas, many stars. Leave the top 20% and the bottom 25% calmer (sky and track only) so a title and a loading bar can be placed there.

Style: premium casual mobile game key art, glossy 3D toy-like render, vibrant violet, magenta, cyan and gold palette, soft lighting with rim light, sense of speed and wonder, family-friendly.
```

---

## Se o Gemini errar

- **Mudou a nave:** escreva “Keep the spaceship exactly like the attached reference: same colors, cockpit, wings and stripe.”
- **Colocou texto ou letras:** “Remove all text and letters from the image.”
- **Ficou escuro:** “Make it brighter and more colorful, mobile game style.”
- **Nave pequena no ícone:** “Make the spaceship bigger, filling most of the square.”
- **Banner sem espaço para o título:** “Leave the left 40% of the image empty with only soft nebula.”
