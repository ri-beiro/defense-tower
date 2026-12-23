# O que você precisa fazer e o que me enviar

Eu não tenho acesso às suas contas (GitHub nas configurações, Google Play Console, AdMob).
Por isso, algumas etapas **só você** consegue fazer. Este documento separa tudo em:

- **Parte A — você faz sozinho** e só me avisa “feito”.
- **Parte B — você copia e me manda** aqui no chat.
- **Parte C — nunca mande** para ninguém (nem para mim).

Faça pelo **navegador do computador** sempre que possível. No celular, abra o site no Chrome e ative
“Site para computador” (o app do GitHub não tem as telas de configurações).

---

## Ordem recomendada (resumo)

| Dia | Você faz | Me manda | Eu faço |
|---|---|---|---|
| 1 | A1 (segredos no GitHub) e A2 (página da política) | “A1 e A2 feitos” | Confiro se o AAB assinado saiu |
| 1–3 | A3 (conta Play Console, a verificação demora) e A4 (conta AdMob) | B1 e B2 (IDs do AdMob) | Coloco os IDs no jogo e gero novo AAB |
| depois da verificação | A5 (criar o app) e A6 (teste interno) | — | — |
| mesmo dia | A7 (produtos de diamantes) | B3 (chave de licenciamento) | Coloco a chave e gero novo AAB |
| mesmo dia | A8 (formulários) e A9 (ficha da loja) | Se quiser, as imagens do Gemini (B4) | Recorto, ajusto e publico as artes |
| 14 dias | A10 (teste fechado com 12 pessoas) | — | Correções que aparecerem nos testes |
| fim | A11 (produção) | — | — |
| depois de publicado | A12 (`app-ads.txt`, exigido pelo AdMob) | “A12 feito” | Confiro o endereço |

**Não precisa de nenhum conector**: não existe conector do Play Console nem do AdMob, e o do GitHub já basta para mim.

---

# Parte A — você faz

## A1. Criar os 3 segredos da chave no GitHub (5 minutos)

Serve para o GitHub assinar o arquivo `.aab` que vai para a Play Store. Você recebeu 3 arquivos no chat:
`cosmoracers-upload.jks`, `ANDROID_UPLOAD_KEYSTORE_BASE64.txt` e `segredos.txt`.

1. **Antes de tudo, guarde os 3 arquivos em 2 lugares seguros** (ex.: Google Drive pessoal e um pendrive).
   Eles só existem nessa conversa. Se a sessão acabar e você não tiver guardado, a chave se perde.
2. Abra `https://github.com/ri-beiro/defense-tower/settings/secrets/actions`
   (ou: repositório › **Settings** › menu da esquerda **Secrets and variables** › **Actions**).
3. Clique no botão verde **New repository secret**.
4. Crie o primeiro:
   - **Name:** `ANDROID_UPLOAD_KEYSTORE_BASE64`
   - **Secret:** abra `ANDROID_UPLOAD_KEYSTORE_BASE64.txt`, selecione **tudo** (é um texto longo, uma linha só)
     e cole aqui.
   - Clique **Add secret**.
5. Clique de novo em **New repository secret** e crie o segundo:
   - **Name:** `ANDROID_UPLOAD_KEY_ALIAS`
   - **Secret:** `cosmoracers`
6. Terceiro:
   - **Name:** `ANDROID_UPLOAD_KEYSTORE_PASSWORD`
   - **Secret:** a senha que está em `segredos.txt` (só a senha, o texto depois do `=`, sem espaços).
7. Pronto. A lista deve mostrar os 3 nomes. **Não precisa me mandar a senha**: me diga só “A1 feito”.
   Eu disparo um build novo e confiro se o `cosmoracers.aab` apareceu na página de Releases.

## A2. Colocar a política de privacidade no ar (2 minutos)

A Play Store e o AdMob exigem um link público da política de privacidade. Ela já está escrita.

1. Abra `https://github.com/ri-beiro/defense-tower/settings/pages`
   (ou: **Settings** › menu da esquerda **Pages**).
2. Em **Build and deployment › Source**, escolha **Deploy from a branch**.
3. Em **Branch**, escolha `claude/trusting-turing-n7lv2g` e, ao lado, a pasta **`/docs`**. Clique **Save**.
4. Espere 1–2 minutos e abra: `https://ri-beiro.github.io/defense-tower/privacidade.html`
   Se a página abrir, me diga “A2 feito”.

## A3. Criar a conta de desenvolvedor na Google Play (a verificação leva de 1 a vários dias)

1. Acesse `https://play.google.com/console/signup` com a conta Google que será dona do jogo.
2. Escolha o tipo de conta:
   - **Pessoal (“Para mim”)**: mais simples. Exige depois o **teste fechado com 12 pessoas por 14 dias** (A10).
   - **Organização**: precisa de CNPJ e número D-U-N-S (gratuito, mas demora). Não tem a regra dos 12 testadores.
   - Se não tiver empresa, escolha **Pessoal**.
3. Preencha nome do desenvolvedor (aparece na loja, ex.: “Cosmo Racers Games” ou o seu nome),
   e-mail de contato e telefone. **Dica:** crie um e-mail só para o jogo, porque o e-mail de contato fica **público**
   na página da loja (e a política de privacidade manda as pessoas usarem esse e-mail).
4. Pague a taxa única de **US$ 25** (cartão).
5. Faça a **verificação de identidade** (foto do documento) e a **verificação de um celular Android**
   (instalar o app Play Console no celular e entrar com a mesma conta).
6. Aguarde o e-mail de “conta verificada”. Enquanto isso, faça A4.

## A4. Criar a conta do AdMob e o anúncio premiado (15 minutos)

1. Acesse `https://admob.google.com` com a **mesma** conta Google e clique em **Primeiros passos**.
   Preencha país (Brasil), fuso horário e moeda (BRL). Aceite os termos.
2. Menu da esquerda › **Apps** › **Adicionar app**:
   - Plataforma: **Android**.
   - “O app está listado em uma loja de apps compatível?” → **Não**.
   - Nome do app: `COSMO RACERS`.
   - Clique **Adicionar app**.
3. Na tela seguinte aparece o **ID do app**, no formato `ca-app-pub-1234567890123456~1234567890`
   (tem um **til ~**). **Copie e guarde → é o B1.**
4. Clique **Adicionar bloco de anúncios** (ou: **Apps** › COSMO RACERS › **Blocos de anúncios** › **Adicionar**)
   e escolha **Premiado** (“Rewarded”, NÃO escolha “Intersticial premiado”).
   - Nome do bloco: `Diamantes`.
   - Configurações da recompensa: quantidade **2**, item da recompensa **diamantes**.
   - Não precisa ativar “verificação do lado do servidor”.
   - Clique **Criar bloco de anúncios**.
5. Aparece o **ID do bloco**, no formato `ca-app-pub-1234567890123456/1234567890` (tem uma **barra /**).
   **Copie e guarde → é o B2.**
6. Formulário de consentimento (obrigatório para jogadores da Europa):
   menu da esquerda › **Privacidade e mensagens** › **Regulamentações europeias** (GDPR) ›
   **Criar mensagem** › selecione o app COSMO RACERS › idioma Português e Inglês ›
   em “Opções de consentimento” deixe o padrão › **Publicar**.
   Se pedir o link da política, use `https://ri-beiro.github.io/defense-tower/privacidade.html`.
7. Mais tarde o AdMob vai pedir dados de pagamento (para você receber o dinheiro dos anúncios):
   menu **Pagamentos**. Pode fazer quando quiser.

> Contas novas do AdMob podem levar **algumas horas ou dias** para começar a mostrar anúncios reais.
> Até lá o botão “Assistir” pode ficar em “CARREGANDO”: é normal.

## A5. Criar o app no Play Console (5 minutos, depois da conta verificada)

1. Play Console › **Criar app**.
2. Nome: `COSMO RACERS` · Idioma padrão: **Português (Brasil) – pt-BR** · **Jogo** · **Gratuito**.
3. Marque as duas declarações (políticas e leis de exportação) › **Criar app**.

## A6. Enviar a primeira versão para o teste interno (10 minutos)

1. Baixe o `cosmoracers.aab` da Release mais recente:
   `https://github.com/ri-beiro/defense-tower/releases` (o arquivo só aparece depois do A1).
2. Play Console › seu app › **Testar e lançar** › **Teste** › **Teste interno** › **Criar nova versão**.
3. Se perguntar sobre a assinatura do app, escolha **Usar a assinatura de apps do Google Play** (recomendado).
4. Arraste o `cosmoracers.aab` › Nome da versão (deixe o sugerido) › Notas: “Primeira versão de teste”.
5. **Avançar** › **Salvar e publicar** (no teste interno sai em minutos, sem revisão longa).
6. Aba **Testadores** › **Criar lista de e-mails** › coloque o seu e-mail › salve.
   Copie o **link de participação**, abra no celular, aceite e instale pela Play Store.

## A7. Criar os 6 pacotes de diamantes e o Passe Premium (15 minutos, depois do A6)

1. Play Console › **Monetizar com o Google Play** › **Produtos** › **Produtos no app**
   (em algumas contas aparece como “Produtos de compra única”).
   Se pedir, configure antes o **perfil de pagamentos** (conta bancária para receber).
2. **Criar produto**, um para cada linha. O **ID precisa ser exatamente igual** (minúsculas, com `_`):

   | ID do produto | Nome | Descrição | Preço |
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

   - Tipo/compra: **consumível** (pode comprar várias vezes). Se o console pedir uma “opção de compra”,
     crie uma do tipo **Comprar** com o preço da tabela.
   - Em preço, use “Converter para outros países automaticamente”.
   - Salve e clique **Ativar** em cada um.
3. **Chave de licenciamento → é o B3:** **Monetizar com o Google Play** › **Configuração da monetização** ›
   seção **Licenciamento** › copie a “Chave pública codificada em Base64” inteira
   (um texto bem longo que começa com `MIIBIjANBgkq`).
4. **Para testar compras sem pagar:** menu principal do Play Console (fora do app) › **Configurações** ›
   **Teste de licença** › adicione o seu e-mail (e o de quem for testar) › Salvar.
   Essas contas compram com “cartão de teste, sempre aprovado”, sem cobrança.

## A8. Preencher os formulários “Conteúdo do app” (20 minutos)

Play Console › seu app › **Política e programas** › **Conteúdo do app**. As respostas prontas estão em:
- `GUIA.md` (passo 7): política, anúncios, acesso ao app, público-alvo, ID de publicidade.
- `SEGURANCA_DADOS.md`: o formulário de Segurança dos dados, tipo por tipo.
- `CLASSIFICACAO.md`: o questionário de classificação indicativa.

## A9. Ficha da loja (15 minutos)

Play Console › seu app › **Crescer** › **Presença na loja** › **Ficha principal da loja**:
- Textos: copie de `FICHA.md`.
- Ícone: `graficos/icone_512.png` · Gráfico de recursos: `graficos/destaque_1024x500.png`.
- Capturas de tela do telefone: as 8 de `graficos/prints/`, na ordem dos números.
- Categoria (em **Configurações da loja**): Jogo › **Corrida**. E-mail de contato: o e-mail público do jogo.

Os arquivos estão em `https://github.com/ri-beiro/defense-tower/tree/claude/trusting-turing-n7lv2g/docs/play-store/graficos`
(clique no arquivo › botão de download).

## A10. Teste fechado com 12 pessoas por 14 dias (só conta pessoal)

1. **Testar e lançar** › **Teste** › **Teste fechado** › **Criar faixa** (ou use a faixa “Alpha”).
2. **Criar nova versão** › envie o mesmo `.aab` › publicar (essa passa por revisão, pode levar 1–3 dias).
3. **Testadores** › lista de e-mails com **pelo menos 12 contas Google** (amigos, família) — peça para todos
   abrirem o link de participação, aceitarem e **instalarem**. Eles precisam ficar inscritos **14 dias seguidos**.
   Dica: chame 15–20 pessoas para sobrar margem.
4. Peça para jogarem algumas vezes. O Google pergunta depois como foi o teste.

## A11. Produção

Depois dos 14 dias, o painel libera **Solicitar acesso à produção**. Responda o questionário (o que foi testado,
quantas pessoas, o que mudou). Aprovado: **Produção** › **Criar nova versão** › envie o `.aab` mais recente ›
**Enviar para revisão**.

---

## A12. Publicar o `app-ads.txt` (5 minutos, assim que tiver a conta do AdMob)

Sem ele o AdMob limita os anúncios de um app novo.

1. Abra `https://github.com/new` e crie um repositório **Public** com o nome exato `ri-beiro.github.io`.
2. No AdMob: **Apps** › **Ver todos os apps** › aba **app-ads.txt** › **Como configurar o app-ads.txt** › copie a linha,
   parecida com `google.com, pub-1234567890123456, DIRECT, f08c47fec0942fa0`.
3. No repositório novo: **Add file** › **Create new file** › nome `app-ads.txt` › cole a linha › **Commit changes**.
4. Abra `https://ri-beiro.github.io/app-ads.txt`: deve mostrar só aquela linha. Depois, no AdMob, clique em **Verificar atualizações**.

---

# Parte B — o que você me manda aqui no chat

Pode colar direto na conversa. **Nenhum desses é senha**: são identificadores que já ficam dentro do jogo.

| # | O que | Formato | Onde pega |
|---|---|---|---|
| B1 | **ID do app no AdMob** | `ca-app-pub-0000000000000000~0000000000` (com **~**) | A4, passo 3 |
| B2 | **ID do bloco premiado** | `ca-app-pub-0000000000000000/0000000000` (com **/**) | A4, passo 5 |
| B3 | **Chave de licenciamento** | texto longo começando com `MIIBIjANBgkq...` | A7, passo 3 |
| B4 | **Imagens do Gemini** (opcional) | arquivos de imagem | `PROMPTS_GEMINI.md` |

E os avisos: “**A1 feito**”, “**A2 feito**” e “**A12 feito**”.

Com B1 + B2 eu ligo os anúncios reais. Com B3 eu ligo a verificação das compras.
Cada vez eu faço o commit e o GitHub gera um `.aab` novo — aí você envia esse novo arquivo para o teste.

# Parte C — nunca mande (nem para mim)

- A **senha da chave** (`segredos.txt`) e o arquivo **`.jks`** — eles vão só nos segredos do GitHub (A1).
- Senha da sua conta Google, códigos de verificação por SMS, dados do cartão ou do banco.
- Foto do seu documento.
