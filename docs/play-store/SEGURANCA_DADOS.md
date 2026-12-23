# Segurança dos dados — respostas para o Play Console

Caminho: **Política › Conteúdo do app › Segurança dos dados**.
O próprio jogo não envia nada para servidores (não temos servidor; o save é local).
Os dados abaixo vêm dos SDKs do Google incluídos no app: **Google Mobile Ads (AdMob)** e **Play Billing**.
As respostas seguem a página oficial do Google
[“Google Play data disclosure” do Mobile Ads SDK](https://developers.google.com/admob/android/privacy/play-data-disclosure).
O jogo pede ao AdMob só anúncios **não personalizados** (`personalized=false` em `config/monetizacao.cfg`), mas o SDK
continua coletando os dados abaixo para limitar repetição, medir e evitar fraude; por isso eles são declarados.
Revise essa página antes de enviar: o desenvolvedor é o responsável final pelas respostas.

## Visão geral

| Pergunta | Resposta |
|---|---|
| O app coleta ou compartilha algum dos tipos de dados exigidos? | **Sim** |
| Todos os dados coletados são criptografados em trânsito? | **Sim** (o SDK usa TLS) |
| Você oferece uma forma de os usuários solicitarem a exclusão dos dados? | **Não** (não há conta; o progresso fica no aparelho e no backup da conta Google do próprio jogador) |

## Tipos de dados (marque estes)

| Categoria › Tipo | Coletado | Compartilhado | Opcional? | Finalidades |
|---|---|---|---|---|
| Local › **Local aproximado** (derivado do IP) | Sim | Sim | Obrigatório* | Publicidade ou marketing · Análise · Prevenção de fraudes, segurança e conformidade |
| Atividade no app › **Interações com o app** | Sim | Sim | Obrigatório* | Publicidade ou marketing · Análise · Prevenção de fraudes, segurança e conformidade |
| Informações e desempenho do app › **Registros de falhas** e **Diagnóstico** | Sim | Sim | Obrigatório* | Publicidade ou marketing · Análise · Prevenção de fraudes, segurança e conformidade |
| IDs do dispositivo ou outros IDs › **IDs do dispositivo ou outros IDs** (ID de publicidade) | Sim | Sim | Obrigatório* | Publicidade ou marketing · Análise · Prevenção de fraudes, segurança e conformidade |
| Informações financeiras › **Histórico de compras** | Sim | Não | Opcional | Funcionalidade do app (entregar os diamantes e o Passe Premium comprados) |

\* Os anúncios só aparecem quando o jogador toca em “Assistir”; mesmo assim o SDK do AdMob é inicializado
na abertura do jogo para carregar o anúncio, então é mais seguro declarar como coleta obrigatória.

**Não marque:** nome, e-mail, telefone, endereço, fotos, contatos, mensagens, áudio, arquivos, saúde,
local exato, informações de pagamento (cartão é tratado só pelo Google Play) e “Pesquisas na Web”.

## Faixa etária (Play Age Signals)

No Brasil, a partir de janeiro de 2027, a Play informa aos apps a faixa etária do jogador (ECA Digital). O jogo lê essa
informação **só na memória**, para desligar compras e anúncios até 12 anos e pedir o responsável de 13 a 17. Ela não é salva,
não sai do aparelho e não é usada em anúncios nem estatísticas, como a política da API exige. Pela regra do formulário,
dado processado apenas no aparelho **não conta como coletado**: não marque nada por causa dela.

## Backup do Android

O progresso entra no backup automático da conta Google do jogador (voltar a jogar num celular novo). Quem guarda é o
Android, na conta do próprio usuário; o desenvolvedor não tem acesso, então também não entra no formulário.
