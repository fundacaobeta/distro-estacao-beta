# Golden set, rodada 2026-12-17b

Respondente: agente de IA (Kiro) sem acesso prévio ao gabarito. As respostas foram escritas só a partir de AGENTS.md, `docs/adr/`, `docs/specs/` e dos arquivos citados. Do `perguntas.yaml` só foram lidos `id` e `pergunta`.

Respostas: `lab/resultados/avaliacoes/2026-12-17b-golden-respostas.jsonl` (80 linhas).
Comando: `.venv/bin/python ferramentas/avaliacao/perguntas/perguntas.py --respostas lab/resultados/avaliacoes/2026-12-17b-golden-respostas.jsonl`

## Nota

**92,50% (74 de 80).** Contrato 4/5, decisão 52/56, número 7/7, processo 11/12.

## Falhas

| Id | O que faltou | Causa | Explicação |
|---|---|---|---|
| Q023 | "delegaç" | Erro meu e padrão estreito | Respondi com o rótulo "Aceito (delegado)", como pedia a instrução, mas sem a palavra "delegação". O conteúdo (níveis por versão) está certo. |
| Q037 | "delegaç" | Erro meu e padrão estreito | Mesmo caso: citei "Aceito (delegado), D32" e não escrevi "por delegação do dono". |
| Q026 | "Serpro" | Erro meu | A ADR de escritório só cita o assinador gov.br. O Assinador Serpro para Linux está em `docs/specs/aplicativos/certificados-e-assinatura/spec.md` (R6). Não procurei a spec do domínio dono. |
| Q032 | "OpenSC" | Erro meu | Respondi só pela ADR (guia do fabricante, `registrar-modulo.sh`). A pilha padrão `pcscd` + OpenSC + módulo PKCS#11 está na spec `certificados-e-assinatura` (R1). |
| Q049 | "CPF" | Erro meu | Listei os claims do token, mas omiti que CPF e dados sensíveis não entram no contrato (`servidor-de-identidade` spec R6, plan §3.4). |
| Q073 | "R1", "R3" | Erro meu e padrão estreito | Disse "os proibidos e o aumento de testes pulados", sem citar os identificadores R1 e R3 que a ADR traz entre parênteses. |

Nenhuma falha vem de contradição do repositório. Q023 e Q037 têm um componente de ambiguidade: a instrução pede o status no formato "Aceito (delegado)", e o padrão exige a palavra "delegação".

## Os 5 pontos mais difíceis de entender no repositório

1. **Decisão espalhada entre ADR e spec.** A resposta completa de vários temas (assinatura ICP-Brasil, token, escritório) exige ler a ADR e a spec do domínio dono. Nenhum índice indica qual das duas é a fonte de cada fato.
2. **Status em camadas dentro de uma mesma ADR.** Há ADRs com vários status ao mesmo tempo, por exemplo "Aceito (existência); Aceito (delegado) (escopo)" e "Aceito (escopo); Proposto (demais regras)". É preciso ler a seção Status inteira para saber o que está decidido (telemetria, kit Windows, pendrive).
3. **"Um único binário" do BETA Agente.** A decisão diz "um único binário por sistema", mas a seção Consequências esclarece que são dois binários (`beta-agente` e `beta-agente-host`), e a spec ainda diz "binário único". A resolução está só numa nota.
4. **Metas de memória do agente.** A meta (PSS de repouso até 15 MB) é "proposta, só vale depois de medida", o valor medido (2,5 MB) vem de contêiner arm64, e a soma de agentes (menos de 100 MB) vem de outra spec (`beta-control-uem` R4). Não há um número único e vigente.
5. **Decisões que se sobrepõem no tempo.** A ADR de duas edições foi substituída pela de três. A Escolar é "edição" mas é só rótulo de política mais perfil, sem imagem própria (D33), o que só aparece em Consequências.

Falta: nada neste escopo.
