# Cobertura de critérios de aceite e avaliações do repositório (2026-12-23)

Comando: `make avaliar PULAR=mutacao` (log em `/tmp/beta-log/avaliar.log`, saída código 0), no commit `f0ddce3`. Sem rede. A bateria de mutação foi pulada por pedido; os números dela vêm do `docs/PLACAR.md` regenerado (`make placar`, mutação de 22/12/2026).

## Perguntas de referência (`ferramentas/avaliacao/perguntas`)
- Conjunto: 80 perguntas, 0 erros de formato.
- Última nota medida: **93,75% (75 de 80)** em 18/12/2026, com contrato 5/5, decisão 53/56, número 7/7 e processo 10/12 ([golden-nota](2026-12-18-golden-nota.md)). Esta rodada **não foi repetida** hoje, porque a nota exige um agente que responda sem acesso ao gabarito; o número vale para o repositório de 18/12.

## Rastreio de critérios de aceite (`ferramentas/avaliacao/rastreio`)
Os 448 critérios de aceite de 39 specs, classificados pela evidência que o repositório tem para cada um:

| Classe | Critérios | Parcela |
|---|---|---|
| automático (teste que roda) | 63 | 14,1% |
| contêiner (teste de ambiente) | 3 | 0,7% |
| humano (depende de pessoa) | 49 | 10,9% |
| descoberto (sem teste nem marca) | 333 | 74,3% |
| **Total** | 448 | 100% |

Specs sem nenhum critério coberto por teste automático: 25 de 39 (por exemplo `aplicativos/beta-apps-artcraft`, `estacao/base-e-build`, `produto/site-da-estacao`, `produto/site-do-alicerce`, `produto/release-0-1-0`). Melhor cobertura automática: `estacao/kit-windows` (9 de 14), `gestao/extensao-navegador` (9 de 13), `estacao/navegador-gerenciado` e `estacao/travas-shadow-ti` (7 de 14).
Leitura honesta: "descoberto" significa que o rastreio não encontrou marca ligando o critério a um teste, e não prova que o critério falha. Os critérios de laboratório e de produto dependem de ambiente externo.

Números com evidência no texto das specs: 75 marcas conferidas, 75 batem, 0 divergem; 6 números principais sem evidência versionada (`ram-lxqt-122`, `ram-beta-agente`, `victorialogs-bytes-por-consulta`, `opentofu-tempos` e `artcraft-81-de-99`, mais `artcraft-layout-mediana-30` e a citação do `ram-osquery`, que não está mais no texto, como avisos). Fatos externos com mais de 90 dias sem verificação: 7 de 53 (AWX, MicroMDM, NanoMDM, WireGuard, RustDesk Server, DFIR-IRIS e PacketFence), mais 9 sem data.

## Regras (`ferramentas/avaliacao/regras`)
- Termos proibidos: 0 bloqueios, 0 avisos, 44 exceções registradas, 1 exceção sem uso (`fleet-pago`, `alicerce/control/poc/ferramentas/conferir-premium.sh`).
- Testes pulados: 0 bloqueios, 44 scripts com pulos dentro da linha de base. Aviso: `apps/alicerce/testar.sh` caiu de 3 pulos para 0, e vale travar o ganho com `--atualizar-base`.
- Testes por área (ok / falhou / pulado): alicerce 310/0/2, apps 83/0/1, ci 42/0/0, config 166/0/36, estacao 841/0/6, ferramentas 123/0/10, lab 39/0/1, pesquisa 1/0/0. Total 1.605 testes ok, 0 falhas.

## Placar
`docs/PLACAR.md` estava desatualizado; foi regenerado com `make placar`. Mudanças de conteúdo: as baterias de mutação aparecem com dados de 22/12/2026 (`politicas-estatico` 37 de 37, `rede-nftables` 18 de 18, `eventos-estatico` 8 de 8, `config-travas` 5 de 5, `workstation-estatico` 18 de 18, `escolar` 19 de 19; todas 100% mortas, 0 sobreviventes). A bateria `config-travas`, que antes não media nada, agora mede.

## Validações exigidas pela tarefa
- `python3 ferramentas/docs/validar.py`: código 0 (39 specs, 74 ADRs, 0 erros, 0 avisos).
- `make avaliar PULAR=mutacao`: código 0.
- `make test-docs`: **falha** (código 2). `ferramentas/docs/mermaid.mjs` reprova `apps/estacao/test/fixtures/mermaid.md:4` com "Element is not defined" (diagrama com `accTitle` em `flowchart`), de 14 diagramas válidos e 1 com erro. A fixture e o validador vêm da frente de Mermaid (outro agente); não foram alterados aqui. Em um checkout limpo de `HEAD` anterior, sem os diagramas, o teste passou 6 de 6.
