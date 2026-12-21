# VSCodium é módulo opcional, ligado pela TI, e não padrão da Workstation

- **Domínio:** estacao
- **Data:** 2026-12-18
- **Status:** Aceito
- **Fontes:** decisão do dono de 18/12/2026; spec `estacao/edicao-workstation` (R3, R5, R12, R13); ADRs `estacao/edicao-workstation`, `estacao/nenhuma-instalacao-sem-ti`, `estacao/imutavel-preferido`

## Contexto
A primeira versão da Workstation trazia o VSCodium (MIT) na camada de aplicativos, nas três bases. O dono informou que os desenvolvedores não usam o VS Code. Eles usam o Orca, orquestrador de agentes e worktrees. Mesmo assim, algumas máquinas precisam do VSCodium. O VSCodium também não existe nos repositórios das bases, e por isso a imagem o baixava do release oficial, com sha256 fixado.

## Decisão
O VSCodium deixa de ser padrão da Workstation e vira o **módulo opcional `vscodium`**. A TI o liga por máquina ou por tenant, em `modulos_extra`, inclusive no perfil `desenvolvimento`. Nenhum perfil do catálogo o traz por padrão. O catálogo o marca com `opcional: true`, e o validador do tenant e o do manifesto do instalador recusam um perfil que o liste.

- O editor padrão da Workstation é o Kate.
- O módulo é instalável em `estacao/imagens/workstation/modulos/vscodium/`: o `instalar-vscodium.sh` baixa o `.deb` ou `.rpm` do release oficial, confere o sha256 fixado por arquitetura, remove `extensionsGallery` do `product.json` (sem marketplace) e confere o `chrome-sandbox` setuid. Não usa repositório de terceiros.
- Em imagem imutável (bootc), o módulo entra pelo Containerfile do tenant, numa camada própria (`Containerfile.vscodium`) sobre a imagem Workstation. Não se instala em runtime, porque isso contradiria `estacao/nenhuma-instalacao-sem-ti` e o `/usr` somente leitura.
- O `verificar-workstation` confere o VSCodium só quando o módulo está presente (marca `/etc/estacao-beta/modulos/vscodium` ou binário `codium`).

## Status
Aceito, decisão do dono (18/12/2026).

## Consequências
- A camada Workstation fica cerca de 640 MB menor (a camada do VSCodium medida em 18/12/2026 era de 642.629.632 B) e deixa de depender de um binário de terceiros.
- A máquina que precisa do VSCodium exige uma imagem de tenant a mais (a camada do módulo), construída pela TI. Em compensação a escolha fica registrada no repositório do tenant (`estacao/nenhuma-instalacao-sem-ti`, `gestao/tudo-como-codigo`).
- O catálogo de extensões da TI continua pendente (T9 da spec). Sem marketplace, a extensão só chega por arquivo com sha256 escolhido pela TI.
- O manifesto do instalador muda de hash quando o módulo é ligado (`catalogo_sha256` e `modulos`).
- **Orca:** não está na imagem e nada dele foi instalado. Fica como pergunta ao dono: o Orca entra nas máquinas de desenvolvimento? Antes é preciso conferir a licença e o custo zero (`produto/custo-zero-de-licenca`) na fonte. Nenhuma das duas coisas foi feita.
