# regras

Duas avaliações que bloqueiam (spec `laboratorio/avaliacao-de-qualidade`, R1 e R3).

## R1: decisões como regras (`proibidos.py`)
Lê [`config/proibidos.yaml`](../../../config/proibidos.yaml) e procura o que as ADRs proíbem nos arquivos de produto (Containerfile, Dockerfile, compose, `*.tf`, `*.sh`, workflows, políticas, listas de pacotes). Não varre `docs/`, `pesquisa/`, README, ESTUDO nem RESULTADOS.

- Cada item tem `id`, ADR de origem, padrão, `onde` e `excecoes` (caminho e motivo). Toda exceção usada aparece na saída.
- `nivel: aviso` não bloqueia. Hoje são avisos só a pinagem (ação sem SHA, `FROM` sem digest), até o dono decidir.
- Uma exceção sem motivo ou uma ADR inexistente é erro. Exceção que não casa com nada vira aviso.
- Para proibir algo novo, acrescente um item e rode `make avaliar`.

`config/nucleo/` entra no hash do `nucleo.lock` dos tenants. Mudar `proibidos.yaml` exige
`python config/ferramentas/compor.py --tenant config/tenants/exemplo-betim --atualizar-lock`.

## R3: testes pulados (`pulados.py`)
O `ci/testar.sh` captura a saída de cada `testar.sh`, mostra na tela e grava a contagem de ok, falhou e pulado em `ferramentas/avaliacao/saida/pulados.json` (`make test` zera o arquivo antes). `avaliar.sh` compara com [`base/pulados.json`](base/pulados.json).

- Falha se os pulados de um script subirem, ou se um script fora da base tiver pulados.
- Queda de pulados só avisa. Rode `python3 ferramentas/avaliacao/regras/pulados.py --atualizar-base` para travar o ganho, ou para aceitar uma subida justificada no mesmo PR.
- A base reflete o ambiente de quem a gerou (Docker, minisign e outras ferramentas presentes ou não). Regenere-a no ambiente do CI quando ele diferir.
- Formas de saída reconhecidas: veja o docstring de `pulados.py`. O ideal é o script imprimir `RESUMO ok=N falhou=N pulado=N`.

## Uso
```sh
make test && make avaliar        # tudo
sh ferramentas/avaliacao/regras/avaliar.sh
sh ferramentas/avaliacao/regras/testar.sh
```
