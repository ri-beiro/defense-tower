# COSMO RACERS — Guia para publicar na Google Play

Este guia vai do zero até o jogo publicado, com compras e anúncios funcionando.
> **Comece por `O_QUE_ENVIAR.md`**: lista do que só você consegue fazer e do que me mandar. Prompts de arte opcionais em `PROMPTS_GEMINI.md`.

Faça na ordem. Cada etapa diz **onde clicar** e **o que colar**.

## O que já está pronto no projeto

| Item | Onde está |
|---|---|
| Compras com Google Play Faturamento (Billing Library 9.1, plugin oficial 3.3.0) | `addons/GodotGooglePlayBilling`, `src/economy/billing.gd` |
| Verificação da assinatura da compra (chave de licenciamento) | `Billing.verify_signature` |
| Anúncio premiado do AdMob + formulário de consentimento (UMP) | `addons/AdmobPlugin`, `src/economy/ads.gd` |
| Botão “Privacidade dos anúncios” e link da política | Ajustes › Privacidade e segurança |
| Nada pago é sorteado (ECA Digital, Lei 15.211/2025, art. 20) | Loja, Passe e “Escolher peça” mostram o item exato; teste `test_nothing_paid_is_random` |
| Faixa etária informada pela Play (obrigatória no Brasil a partir de janeiro de 2027) | `src/core/play_services.gd`, `addons/CosmoPlay` |
| Anúncios não personalizados, classificação até PG | `config/monetizacao.cfg` |
| Restaurar compras e recibos; compra pendente ou interrompida é entregue depois | Ajustes › Compras, `src/economy/billing.gd` |
| Backup do progresso na conta Google do jogador; ícone temático (Android 13+) | `export_presets.cfg` |
| Botão voltar, pausa ao sair do app, recorte da câmera, qualidade que se ajusta sozinha | `src/ui/safe_area.gd`, `src/core/auto_quality.gd` |
| Conferência automática das exigências da Play a cada versão (targetSdk, 16 KB, tamanho, permissões) e teste num Android de verdade | `tools/ci/`, `.github/workflows/android.yml` |
| targetSdk 36 (Android 16), minSdk 24, pacote `com.cosmoracers.game` | `export_presets.cfg` |
| Build AAB assinado para a Play Store, automático a cada push | `.github/workflows/android.yml` |
| Política de privacidade (pt-BR + inglês) | `docs/privacidade.html` |
| Ícone 512, imagem de destaque 1024×500 e 8 prints 1080×1920 | `docs/play-store/graficos/` |
| Textos da ficha, segurança dos dados e classificação | `FICHA.md`, `SEGURANCA_DADOS.md`, `CLASSIFICACAO.md` |

Tudo o que é configurável (IDs do AdMob, chave de licenciamento, link da política) fica em **um só arquivo**:
`config/monetizacao.cfg`. Os testes do CI recusam IDs com formato errado, então um erro de digitação aparece
no build em vez de chegar aos jogadores.

---

## 1. Conta de desenvolvedor

1. Acesse **play.google.com/console** e crie a conta de desenvolvedor (taxa única de US$ 25).
2. Conclua a verificação de identidade e de um aparelho Android.
3. **Atenção:** contas **pessoais** criadas depois de 13/11/2023 precisam fazer um **teste fechado com pelo menos
   12 testadores, inscritos por 14 dias seguidos**, antes de liberar a produção. Contas de organização não têm
   essa regra. Planeje cerca de 3 semanas para a primeira publicação.

## 2. Chave de upload (assinatura do AAB)

A Play Store só aceita AAB assinado. Você recebeu 3 arquivos nesta conversa:

- `cosmoracers-upload.jks` — a chave. **Guarde cópias em dois lugares seguros** (ex.: Google Drive pessoal + pendrive).
- `ANDROID_UPLOAD_KEYSTORE_BASE64.txt` — a mesma chave em texto.
- `segredos.txt` — o alias e a senha.

Nunca coloque esses arquivos no repositório (ele é público). Para o CI assinar sozinho:

1. No GitHub, abra o repositório › **Settings › Secrets and variables › Actions › New repository secret**.
2. Crie os 3 segredos (nome exato à esquerda, valor à direita):
   - `ANDROID_UPLOAD_KEYSTORE_BASE64` → todo o conteúdo de `ANDROID_UPLOAD_KEYSTORE_BASE64.txt`
   - `ANDROID_UPLOAD_KEY_ALIAS` → `cosmoracers`
   - `ANDROID_UPLOAD_KEYSTORE_PASSWORD` → a senha de `segredos.txt`
3. Abra **Actions**, escolha o último build e clique em **Re-run all jobs** (ou faça qualquer push).
4. Quando terminar, a página **Releases** terá dois arquivos: `cosmoracers.apk` (teste, anúncios de teste) e
   **`cosmoracers.aab`** (é este que vai para a Play Store).

> Se um dia perder a chave de upload, não é o fim: com o “Play App Signing” (passo 3) o Google guarda a chave
> final do app e você pode pedir a troca da chave de upload no Play Console.

## 3. Criar o app no Play Console

1. **Criar app** → Nome: `COSMO RACERS` · Idioma padrão: Português (Brasil) · **Jogo** · **Gratuito**.
2. Aceite as declarações. O “Play App Signing” vem ativado por padrão — mantenha.

## 4. AdMob (anúncio premiado)

1. Acesse **admob.google.com**, entre com a mesma conta Google e aceite os termos.
2. **Apps › Adicionar app** → Android → “O app está listado em uma loja?” **Não** (por enquanto) → nome `COSMO RACERS`.
3. Copie o **ID do app** (formato `ca-app-pub-1234567890123456~1234567890`).
4. **Blocos de anúncios › Adicionar › Premiado** → nome `Diamantes` → recompensa: quantidade `2`, item `diamantes`.
   Copie o **ID do bloco** (formato `ca-app-pub-1234567890123456/1234567890`).
5. **Privacidade e mensagens › Regulamentações europeias (GDPR)** → crie uma mensagem para o app e publique.
   É o formulário que o jogo mostra sozinho para jogadores da Europa/Reino Unido.
6. Abra `config/monetizacao.cfg` e preencha:

   ```ini
   [General]
   is_real=true
   [Release]
   app_id="ca-app-pub-SEU_NUMERO~SEU_APP"
   [Ads]
   rewarded_id="ca-app-pub-SEU_NUMERO/SEU_BLOCO"
   ```

   Faça commit e push. Os APKs de teste continuam usando anúncios de teste do Google (assim você nunca clica
   nos próprios anúncios reais, o que é proibido); só o AAB da Play Store usa os IDs reais.
7. Depois que o jogo estiver publicado, volte em **Apps › Configurações do app** e vincule à página da Play Store.

## 5. Produtos: diamantes e Passe Premium (compras)

O Play Console só libera a criação de produtos depois que um AAB com a permissão de faturamento foi enviado.
Então **primeiro faça o passo 8 (teste interno)** e depois volte aqui.

1. **Monetizar › Produtos › Produtos no app** (ou “Produtos de compra única”) › **Criar produto**.
2. Crie os 7 abaixo como **consumíveis**, com o **ID exatamente igual** (o jogo procura por esses nomes):

   | ID do produto | Nome | Descrição | Preço (BRL) |
   |---|---|---|---|
   | `diamonds_30` | 30 Diamantes | Diamantes para a loja do COSMO RACERS. | R$ 1,99 |
   | `diamonds_80` | 80 Diamantes | Diamantes para a loja do COSMO RACERS. | R$ 4,90 |
   | `diamonds_250` | 250 Diamantes | 250 diamantes (+15% de bônus). | R$ 12,90 |
   | `diamonds_550` | 550 Diamantes | 550 diamantes (+25% de bônus). | R$ 24,90 |
   | `diamonds_1200` | 1.200 Diamantes | 1.200 diamantes (+35% de bônus). | R$ 49,90 |
   | `diamonds_2600` | 2.600 Diamantes | 2.600 diamantes (+45% de bônus). | R$ 99,90 |
   | `racing_pass` | Passe Premium | Trilha premium de recompensas da temporada atual. | R$ 14,90 |

   O `racing_pass` também é **consumível**: cada compra vale só para a temporada em andamento, e o jogador pode
   comprar de novo na próxima.

   Use “Definir preços para outros países” para converter automaticamente. **Ative** cada produto.
3. **Chave de licenciamento:** **Monetizar › Configuração da monetização › Licenciamento** → copie a
   “Chave pública codificada em Base64” (um texto longo começando com `MIIB...`) para:

   ```ini
   [Billing]
   license_key="MIIBIjANBgkq..."
   ```

   Com ela o jogo confere a assinatura de cada compra antes de entregar os diamantes. Commit e push.
4. **Testar sem pagar:** **Configurações (do console) › Teste de licença** → adicione o seu e-mail e o dos testadores.
   Essas contas compram com “cartão de teste”, sem cobrança.

## 6. Política de privacidade (link público)

1. No GitHub: repositório › **Settings › Pages** → *Source*: **Deploy from a branch** → branch
   `claude/trusting-turing-n7lv2g`, pasta **`/docs`** → **Save**.
2. Em 1–2 minutos o endereço fica no ar:
   **https://ri-beiro.github.io/defense-tower/privacidade.html**
   (é o mesmo que já está em `config/monetizacao.cfg` e no botão dos Ajustes do jogo).
3. A política não mostra e-mail: ela orienta o jogador a usar o **e-mail de contato da página da Play Store**.
   Por isso, na ficha (passo 9), use um e-mail de contato que você queira tornar público (pode ser um e-mail
   criado só para o jogo).

## 7. Conteúdo do app (Política › Conteúdo do app)

Preencha cada cartão:

| Cartão | Resposta |
|---|---|
| Política de privacidade | o link do passo 6 |
| Anúncios | **Sim, o app contém anúncios** |
| Acesso ao app | **Todas as funcionalidades estão disponíveis sem restrições** (não há login) |
| Classificação do conteúdo | veja `CLASSIFICACAO.md` |
| Público-alvo | **13–15, 16–17 e 18+** (não marque menores de 13). “Pode atrair crianças sem querer?” → **Não** |
| Segurança dos dados | veja `SEGURANCA_DADOS.md` |
| ID de publicidade | **Sim**, usa o ID de publicidade → finalidade **Publicidade ou marketing** |
| Apps governamentais / Recursos financeiros / Saúde / Notícias | **Não** |

## 8. Primeiro envio: teste interno

1. **Testar e lançar › Teste › Teste interno › Criar nova versão**.
2. Envie o `cosmoracers.aab` da última página de Releases do GitHub.
3. Nome da versão: o próprio console sugere. Notas: “Primeira versão de teste”.
4. **Testadores** → crie uma lista com o seu e-mail → copie o link de participação e abra no celular.
5. Instale pela Play Store e teste: corrida, loja, compra de teste (passo 5.4) e o anúncio premiado.

> O app da Play Store é um app **diferente** dos APKs de teste antigos (o pacote mudou para
> `com.cosmoracers.game`). Desinstale o APK de teste se ele estiver no mesmo celular, para não confundir.

## 9. Ficha da loja (Crescimento › Presença na loja › Ficha principal)

- Textos: copie de `FICHA.md`.
- Ícone do app: `graficos/icone_512.png`
- Gráfico de recursos: `graficos/destaque_1024x500.png`
- Capturas de tela do telefone: as 8 imagens de `graficos/prints/` (na ordem dos números).
- Categoria: **Jogo › Corrida**. Tags sugeridas: Corrida, Arcade, Ficção científica, Casual.
- Detalhes de contato: e-mail público (veja passo 6.3). Site: `https://ri-beiro.github.io/defense-tower/`

## 10. Teste fechado e produção

1. **Teste fechado › Criar faixa** → envie o mesmo AAB → adicione **pelo menos 12 testadores** (amigos, família,
   grupos de testadores) e peça que entrem pelo link e **fiquem inscritos 14 dias**.
2. Depois de 14 dias, o painel libera **Solicitar acesso à produção**. Responda o questionário sobre o teste.
3. Aprovado: **Produção › Criar nova versão** → envie o AAB mais recente → **Enviar para revisão**.
   A primeira revisão costuma levar de alguns dias a uma semana.

## 11. Atualizações futuras

Cada push gera um novo AAB com o número de versão (`versionCode`) maior automaticamente.
Para publicar: baixe o `cosmoracers.aab` da Release mais nova e envie em uma nova versão da faixa desejada.
Para mudar o nome da versão mostrado na loja, altere `version/name` nos dois presets de `export_presets.cfg`
e `config/version` em `project.godot`.

## 12. app-ads.txt (o AdMob exige para liberar os anúncios de apps novos)

O AdMob procura o arquivo `app-ads.txt` na **raiz** do site informado na ficha da Play Store. O endereço do projeto
(`ri-beiro.github.io/defense-tower/`) não é raiz, então o arquivo precisa morar num segundo repositório:

1. No GitHub, crie um repositório **público** chamado exatamente `ri-beiro.github.io`.
2. No AdMob: **Apps › Ver todos os apps › app-ads.txt › Como configurar** → copie a linha
   (formato `google.com, pub-1234567890123456, DIRECT, f08c47fec0942fa0`).
3. No repositório novo: **Add file › Create new file** → nome `app-ads.txt` → cole a linha → **Commit**.
4. Confira em 2 minutos: `https://ri-beiro.github.io/app-ads.txt`. O AdMob leva até 24 h para reconhecer.

O site na ficha da Play Store precisa ser `https://ri-beiro.github.io/defense-tower/` (o AdMob usa só a parte `ri-beiro.github.io`).

## Instalar o APK de teste fora da Play Store

Desde 30/09/2026, no Brasil, o Android só instala direto apps de desenvolvedores verificados. O APK das Releases é assinado com
chave de teste, então o celular pode pedir o “fluxo avançado” (ativar nas opções do desenvolvedor e esperar 24 h).
**O caminho simples é o teste interno do Play Console (passo 8)**: instala e atualiza pela própria Play Store, sem aviso nenhum.

## Problemas comuns

| Sintoma | Causa provável |
|---|---|
| “Anúncios indisponíveis” / sempre “CARREGANDO” | Conta AdMob nova leva algumas horas para servir anúncios; confira os IDs em `monetizacao.cfg`. |
| Preço aparece fixo (R$ 1,99…) e a compra não abre | Jogo não instalado pela Play Store, ou produto não ativado / ID diferente. |
| “Não foi possível confirmar esta compra” | `license_key` copiada errada (precisa ser a chave inteira, sem espaços). |
| O AAB não aparece na Release | Os 3 segredos do passo 2 não foram criados ou têm nome diferente. |
