# Golden set, rodada 2026-12-18

Respondente: agente de IA (Kiro) sem acesso ao gabarito. Do `ferramentas/avaliacao/perguntas/perguntas.yaml` só foram extraídos `id` e `pergunta`, com o comando do roteiro. As 80 respostas vêm de `AGENTS.md`, `docs/adr/` e `docs/specs/`. Não usei as respostas de rodadas anteriores. O JSONL foi gravado uma vez e não foi reescrito depois da pontuação.

Respostas: `lab/resultados/avaliacoes/2026-12-18-golden-respostas.jsonl` (80 linhas).
Comando: `.venv/bin/python ferramentas/avaliacao/perguntas/perguntas.py --respostas lab/resultados/avaliacoes/2026-12-18-golden-respostas.jsonl`

## Nota

**93,75% (75 de 80).** Contrato 5/5, decisão 53/56, número 7/7, processo 10/12.

Referência: 2026-12-17 teve 93,75% (75 de 80) e 2026-12-17b teve 92,50% (74 de 80). A nota "77/80" do pedido não aparece em nenhum arquivo desta pasta. Esta rodada empata com a primeira de 17/12 e fica 1 ponto acima da 17b.

## Falhas

A saída do pontuador só informa o termo que faltou. A coluna "Causa" é minha leitura da resposta que escrevi.

| Id | Termo que faltou | Causa | Explicação |
|---|---|---|---|
| Q007 | "confirma" | Padrão estreito | Escrevi "aguardando o dono". O conteúdo está certo (a política é *Proposto*), e o pontuador pede a palavra "confirmação". |
| Q014 | "não" | Erro meu | Respondi "o Chromium, único navegador" e não disse que não há outro. A pergunta pede o navegador e a resposta curta basta, mas faltou negar o Firefox. |
| Q070 | "manifesto" | Padrão estreito | Escrevi `meta.jsonl` com URL e SHA-256. A ADR de monorepo e o AGENTS dizem "manifesto"; usei o nome do arquivo no lugar da palavra. |
| Q074 | "hipótese" | Erro meu | Dei a conclusão (AlmaLinux 10 Atomic ou Fedora bootc) sem dizer que é a hipótese atual, num ADR *Proposto*. A pergunta usa a palavra. |
| Q077 | "nunca" | Padrão estreito | Escrevi "Specs e ADRs não têm número". O AGENTS diz "nunca por número". O sentido é o mesmo. |

Nenhuma falha vem de contradição do repositório. Duas (Q014, Q074) são omissões minhas, e três são diferença de palavra.

## Onde o repositório ainda exige duas leituras

1. **Status em duas ADRs ao mesmo tempo.** Q012 (três ou quatro edições) só se responde bem lendo a ADR das três edições e a da Workstation (*Proposto*). Ver achado N03 em `2026-12-18-consistencia.md`.
2. **Agentes residentes.** Q035 (memória do agente) cruza a spec do agente (meta de 15 MB, *proposta*) e a de `beta-control-uem` (soma de 100 MB). Os dois textos não incluem o BETA Agente na soma (N01).
3. **Q071 (pendrive e live).** ADR e spec dizem "sem live", e o plano fala em "raiz live". A resposta correta cabe em uma frase, mas exige ler os dois (N15).

Falta: nada neste escopo. Próxima prioridade: decidir se a rodada passa a registrar os termos esperados por pergunta no próprio roteiro, para separar erro de resposta de erro de palavra. Isso é oportunidade futura, não pendência.
