# Tarefas — estacao/edicao-workstation

## Fase 0: desenho (feito nesta rodada)

- [x] T1 Escrever spec, plano e as três ADRs em Proposto. Resultado: estes arquivos.
- [x] T2 Conferir a licença de cada componente na fonte. Resultado: tabela no plano, com "não verificado" onde cabe.
- [x] T3 `edicao: workstation` no esquema, em `padroes.yaml` e nos quatro perfis, com PERFIS.md regenerado e locks dos tenants de exemplo refeitos. Resultado: `make test-config` verde.

## Fase 1: imagem

- [x] T4 `Containerfile.workstation` nas três bases, com `construir.sh` e teste estático. Resultado: `sh estacao/imagens/testar.sh` verde.
- [x] T5 Construir a imagem Debian arm64 e medir tamanho e RAM em repouso. Resultado: `estacao/imagens/resultados/workstation-1.jsonl` e a seção de 18/12/2026 em `estacao/imagens/workstation/ESTUDO.md` (8,71 GB, camada Workstation 4,40 GB, `verificar` nos dois níveis ok). A RAM de 5,8 MB é de contêiner parado, sem desktop; CA9 segue na T14.
- [ ] T6 Construir Fedora e Alma (arm64 e x86-64-v2) e rodar `verificar-workstation` com `BETA_WS_AUSENTES_CONHECIDOS`. Resultado: log do build. Parcial em 18/12/2026: o build Fedora foi interrompido na instalação dos pacotes (disco livre abaixo de 20 GB) e não gerou imagem; Alma não tentada.
- [ ] T7 [humano] Decidir de onde vêm FreeCAD (Fedora) e os seis aplicativos que faltam na Alma, se a base for uma delas. Resultado: ADR de base atualizada.

## Fase 2: políticas

- [x] T8 Exceções por perfil em `estacao/politicas/desktop/workstation/`, com `instalar.sh --edicao workstation --perfil` e `testes/test_workstation.py`. Resultado: invariantes I1 a I5 verdes e mutações em `ferramentas/avaliacao/mutacao/baterias.json`.
- [ ] T9 Catálogo de extensões do VSCodium, agora no módulo opcional `vscodium`. Marketplace desligado: feito (o `instalar-vscodium.sh` remove `extensionsGallery` do `product.json` e o `verificar-workstation` confere, com teste estático em `estacao/imagens/testar.sh`). Falta o catálogo de extensões da TI (extensões entregues por arquivo com sha256, sem marketplace). Resultado: lista versionada e teste.
- [ ] T10 [humano] Aprovar os tetos de prazo de USB e a liberação de `/srv/dev`. Resultado: comentário "Decisão do dono" na #21.
- [ ] T11 Testar em contêiner privilegiado e em VM: `podman run` rootless, `bwrap`, binário em `/srv/dev` e negação em `/home` (CA8). Resultado: log.

## Fase 3: instalador e GPU

- [ ] T12 Ensinar o motor de decisão do instalador a escolher `workstation` pelo perfil e pelo hardware (16 GB e GPU), com o esquema `beta.instalacao.v1`. Resultado: teste na `estacao/instalador/decisao`. Hoje o motor trata `workstation` como preferência desconhecida e escolhe Comum ou Lite.
- [ ] T13 [humano] Medir nouveau/NVK contra o driver proprietário em máquina real (CA10) e decidir a exceção. Resultado: comentário "Decisão do dono" na #21 e ADR atualizada.
- [ ] T14 [humano] RAM em repouso e login da Workstation em máquina real de 16 GB (CA9). Resultado: linha no laboratório.
- [x] T16 Tornar o VSCodium módulo opcional (R13, decisão do dono de 18/12/2026): módulo `vscodium` no catálogo, aceito em `modulos_extra` pelo instalador, fora das três Containerfile.workstation, instalável por `estacao/imagens/workstation/modulos/vscodium/`. Resultado: `make test-config`, `make test-estacao` e a seção de 20/12/2026 do `ESTUDO.md`.
- [ ] T17 [humano] Responder se o Orca entra nas máquinas de desenvolvimento. Antes, conferir licença e custo zero na fonte (não feito). Resultado: comentário "Decisão do dono" na #21.
- [ ] T15 Adicionar `workstation` ao ROADMAP e as três ADRs ao índice `docs/adr/README.md`. Resultado: `ferramentas/docs/validar.py` sem erro.
