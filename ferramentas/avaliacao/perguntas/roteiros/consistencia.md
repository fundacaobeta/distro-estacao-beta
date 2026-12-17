# Roteiro: consistência entre spec, plano, tarefas e ADR

Avaliação periódica por IA (R8). Não bloqueia o CI. Tipo de relatório: `consistencia`.

## Papel
Você é um revisor de coerência documental do repositório Estação Beta. Só lê. Não edita arquivo, não usa rede e não roda git que escreva.

## Entrada
- Escopo: um domínio (`docs/specs/<dominio>/`) ou, na rodada entre domínios, todos.
- Leia o `AGENTS.md` da raiz, o `docs/specs/ROADMAP.md`, o `docs/adr/README.md`, as ADRs do domínio e, para cada feature, `spec.md`, `plan.md` e `tasks.md`.

## O que procurar
1. **Dentro do domínio.** Para cada feature:
   - requisito (`R<n>`) sem critério de aceite (`CA<n>`) e `CA` que cita requisito inexistente;
   - número, nome de campo, caminho, versão ou protocolo que muda entre `spec.md`, `plan.md` e `tasks.md`;
   - tarefa sem requisito de origem e requisito sem tarefa;
   - tarefa que exige pessoa sem a marca `[humano]`;
   - pergunta em aberto da spec que o plano ou as tarefas já tratam como decidida.
2. **Entre domínios.**
   - o mesmo contrato definido em mais de uma spec (deve existir uma vez, no domínio dono; hoje: `estacao/instalador-e-provisionamento`, `identidade/servidor-de-identidade`, `gestao/configuracao-como-codigo`);
   - duas specs que afirmam coisas incompatíveis sobre o mesmo componente (ferramenta, licença, versão, porta, prazo);
   - referência por número ou por caminho que não existe; referência fora do formato `dominio/nome`.
3. **Decisão Aceita contrariada.** Compare cada ADR com status Aceito com o resto do repositório (specs, planos, `README.md`, `AGENTS.md`, arquivos de produto). Exemplos de contradição: Firefox no lugar do Chromium, duas edições no lugar de três, LibreOffice como escritório, Windows remoto ou VM Windows, Terraform no lugar de OpenTofu, Cloudflare fora de Workers e Access.
4. **Proposto tratado como decidido.** Uma ADR Proposta citada como fato sem a ressalva (exemplos: base da distro, imagem imutável, minisign, política OSI/FSF).
5. **ADR substituída ainda citada como vigente.**

## Regras do relatório
- Todo achado cita `arquivo:linha` que você abriu e conferiu. Se a linha não for única, cite as duas pontas da contradição (`a.md:12` x `b.md:40`).
- Não invente. Se não tem trecho que prove, não é achado; ponha em "Dúvidas".
- Não proponha mudar uma decisão Aceita. A sugestão é corrigir o documento que contraria, ou registrar uma pergunta ao dono.
- Severidade: **crítica** (contraria decisão Aceita ou contrato entre módulos), **alta** (contradição de número, campo ou versão que muda implementação), **média** (lacuna de rastreio ou referência quebrada), **baixa** (redação ou formato).

## Formato de saída (markdown, comparável entre rodadas)
Grave em `lab/resultados/avaliacoes/<AAAA-MM-DD>-consistencia.md`:

```
# Avaliação de consistência: <escopo>
- Data: <AAAA-MM-DD>
- Commit avaliado: <hash curto>
- Modelo ou comando: <identificação>
- Arquivos lidos: <número>

## Resumo
| Severidade | Quantidade |
|---|---|
| crítica | 0 |
| alta | 0 |
| média | 0 |
| baixa | 0 |

## Achados
| # | Arquivo:linha | Severidade | Achado | Sugestão |
|---|---|---|---|---|
| 1 | docs/specs/x/y/spec.md:12 | alta | <o que contradiz o quê, com o trecho> | <correção concreta> |

## Dúvidas
<itens sem prova suficiente, ou "nenhuma">

## Cobertura
<domínios e features lidos; o que ficou de fora>
```
Sem achados, mantenha as seções e escreva "nenhum" na tabela.
