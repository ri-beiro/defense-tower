# Classificação do conteúdo (questionário IARC)

Caminho: **Política › Conteúdo do app › Classificação do conteúdo › Iniciar questionário**.

- **E-mail de contato:** um e-mail seu (recebe o certificado; não é exibido na loja).
- **Categoria:** **Jogo**.

| Pergunta | Resposta | Observação |
|---|---|---|
| Violência | **Sim — violência fantasiosa leve** | Mísseis e choques entre naves, sem sangue, sem pessoas feridas |
| Medo / terror | Não | |
| Sexualidade / nudez | Não | |
| Linguagem imprópria | Não | |
| Drogas, álcool, tabaco | Não | |
| Apostas / jogos de azar simulados | **Não** | Não há apostas nem cassino |
| Itens aleatórios comprados (loot box) | **Não** | Tudo que custa diamantes ou dinheiro mostra exatamente o item. O único sorteio (peças no Hangar) usa Moedas, que só se ganham jogando: não são vendidas nem trocadas por diamantes. As chances aparecem em Hangar › Probabilidades |
| Compras digitais | **Sim** | Pacotes de diamantes e Passe Premium da temporada |
| Usuários interagem / trocam conteúdo | **Não** | Não há chat nem perfis |
| Compartilha localização do usuário | **Não** | O app não pede localização (a aproximada por IP do AdMob não conta aqui) |
| Conteúdo gerado por usuários | Não | |

Resultado esperado: **Livre / 10+ (ClassInd)**, **PEGI 7**, **ESRB Everyone 10+**, com o aviso “Compras no app”.
O resultado exato é gerado pelo IARC.

## Por que a resposta de loot box é “Não” (e precisa continuar assim)

O **ECA Digital** (Lei 15.211/2025, em vigor desde 17/03/2026) proíbe, no artigo 20, caixas de recompensa pagas em
jogos que menores possam acessar. Por isso, desde a Revisão 31:

- a Loja vende a peça **pelo nome e pelo nível**, sem sorteio;
- o Passe Premium mostra cada peça da trilha antes da compra;
- diamantes não compram Moedas nem sorteios. O teste `test_nothing_paid_is_random` barra qualquer mudança que quebre isso.

Se um dia o jogo voltar a vender algo aleatório, esta resposta muda para “Sim”, a classificação vira **18+** no Brasil e a
Play Store esconde o jogo de menores.
