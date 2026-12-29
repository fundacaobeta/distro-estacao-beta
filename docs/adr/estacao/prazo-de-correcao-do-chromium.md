# Prazo de correção do Chromium gerenciado: 7 dias, 48 horas se explorada, 30 dias sem correção de segurança

- **Domínio:** estacao
- **Data:** 2026-12-28
- **Status:** Aceito (delegado)
- **Fontes:** `pesquisa/estado-da-arte/desktop-e-navegador.md` (seção Chromium com políticas gerenciadas); spec `estacao/navegador-gerenciado` (R2); ADRs `estacao/chromium-navegador-padrao`, `estacao/navegador-personalizado-sem-fork`, `estacao/base-da-distro`

## Contexto
O Chromium é o único navegador da Estação e recebe correções de segurança várias vezes por mês. A pesquisa registra que o Chromium do Debian 13 está na série 156 contra a 159 do upstream, e que os digests fixos dos `Containerfile` congelam o navegador até alguém trocá-los. A pesquisa também diz que o prazo de atualização não estava definido no repositório. A spec `estacao/navegador-gerenciado` (R2) remetia a um SLA que ninguém havia fixado.

## Decisão
1. **Correção de segurança publicada pelo upstream:** a imagem com o Chromium corrigido chega ao canal piloto da Beta em até **7 dias corridos** da publicação.
2. **Vulnerabilidade explorada ativamente** (aviso do upstream de que existe exploração): até **48 horas**.
3. **Versão sem correção de segurança:** até **30 dias**.
4. **A base pode atrasar a série.** O prazo conta da publicação do upstream, não da série da base. Se o pacote da base não entrega a correção em 7 dias, a TI recebe aviso no painel e o gate de CI falha até a imagem ser atualizada ou a exceção ser registrada. A Beta não faz rebuild do Chromium (`estacao/navegador-personalizado-sem-fork`).
5. Atraso recorrente da base é motivo para reabrir `estacao/base-da-distro` e o plano de saída para o Firefox ESR descrito na pesquisa.

## Status
Aceito (delegado), por delegação expressa do dono de 17/12/2026, revisável por ele a qualquer momento.

## Consequências
- O gate de CI precisa comparar a versão do Chromium da imagem com a do upstream. Isso é tarefa nova na spec `estacao/navegador-gerenciado`, sem rede no `testar.sh` (a consulta fica no fluxo agendado).
- O painel da TI ganha o aviso de atraso, via `gestao/agente-beta`. O desenho do aviso fica para a spec do painel.
- Os digests fixos precisam ser trocados dentro do prazo, o que aumenta a frequência de reconstrução das imagens.
- O prazo vale para o pacote do Chromium. O restante da base segue o SLA de `estacao/base-e-build`.
