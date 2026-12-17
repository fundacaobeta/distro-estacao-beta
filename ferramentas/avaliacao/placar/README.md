# Placar do produto (R10, CA9)

`gerar.py` lê os resultados versionados e escreve `docs/PLACAR.md`. Nada é digitado à mão. Cada linha traz métrica, valor, meta (com a spec que a define), data, arquivo de origem e versão (commit curto do HEAD).

- Sem arquivo ou sem dado, a linha diz "sem dado". Sem número fixado em spec ou ADR, a meta diz "sem meta definida".
- Fontes: `lab/resultados/rodada-1`, `lab/dns/dns/results`, `lab/wine/resultados`, `lab/deteccao/resultados`, `estacao/politicas/rede/testes/resultados`, `estacao/politicas/eventos/bateria/resultados`, `estacao/instalador/decisao/exemplos`, `ci/cadeia/scorecard-linha-de-base.json` e `ferramentas/avaliacao/saida/mutacao.json` (este não é versionado).
- `gerar.sh` grava `docs/PLACAR.md` (é o que `make placar` deve chamar).
- `avaliar.sh` só avisa quando o arquivo está desatualizado (`gerar.py --verificar`; a versão não conta na comparação).
- `testar.sh` prova o gerador com fixtures.

Para acrescentar uma métrica, escreva um coletor em `gerar.py` que devolva linhas `(métrica, valor, meta, data, origem)` e inclua-o em `SECOES`.
