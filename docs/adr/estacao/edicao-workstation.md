# Workstation: desenho técnico (imagem própria, piso de 16 GB e GPU, camada de pacotes)

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Proposto
- **Fontes:** issue #21 (fundacaobeta/distro-estacao-beta); ADR `estacao/quarta-edicao-workstation` (a existência da edição, Aceito); spec `estacao/edicao-workstation`

## Contexto
O dono decidiu que passa a existir a versão **Workstation**, ao lado de Lite, Comum e Escolar (#21; ver `estacao/quarta-edicao-workstation`, Aceito). Esta ADR trata só do desenho técnico. Quatro perfis do catálogo (`engenharia-cad`, `geoprocessamento`, `audiovisual` e `desenvolvimento`, em `config/nucleo/perfis.yaml`) pedem 16 GB de RAM e GPU. Eles precisam de aplicativos pesados (FreeCAD, QGIS, Blender, Kdenlive) e, no caso do desenvolvimento, de contêineres. A ADR `estacao/edicoes-lite-comum-escolar` limita a distro a dois ambientes gráficos (D33) e não prevê essa edição.

## Decisão
A Workstation é uma edição **com imagem própria sobre o desktop da Comum (Plasma)**. Não traz ambiente gráfico novo, então continuam no máximo dois (D33). Piso: 16 GB de RAM e GPU com aceleração 3D (dedicada para CAD, geoprocessamento e audiovisual; a integrada basta para desenvolvimento). A imagem acrescenta à Comum, em camada própria, os aplicativos dos quatro perfis. O editor padrão é o Kate; o VSCodium é módulo opcional, ligado pela TI (`estacao/vscodium-modulo-opcional`, decisão do dono de 18/12/2026). O navegador gerenciado e o escritório só ArtCraft não mudam. As exceções às travas valem por perfil e estão em `estacao/workstation-excecoes-as-travas`. A regra de GPU está em `estacao/workstation-driver-nvidia`.

## Status
Proposto. A existência da edição é decisão do dono e está na ADR `estacao/quarta-edicao-workstation` (Aceito). Este desenho (imagem própria, pacotes, piso de 16 GB e GPU, camada) depende da medição em máquina real.

## Consequências
- A Workstation tem imagem própria, ao contrário da Escolar (que é rótulo de política). O custo de manutenção é uma imagem a mais por base, com a camada da Comum compartilhada. Pelo cálculo de dependências do apt, a camada Workstation soma cerca de 3,5 GB instalados sobre a Comum (5,7 GB contra 2,1 GB, sem a base) e 780 MB de download a mais (1.349 MB contra 570 MB). Isso é estimativa do apt no Debian 13 arm64, sem a imagem construída. O VSCodium (cerca de 0,4 GB) não está na camada: é módulo opcional (`estacao/vscodium-modulo-opcional`), e o editor padrão é o Kate.
- O instalador (`estacao/instalador-e-provisionamento`) precisa conhecer a edição. Hoje, uma preferência desconhecida cai na escolha por hardware (Comum ou Lite), sem erro.
- A ADR `estacao/edicoes-lite-comum-escolar` fala em três edições e já ganhou a nota de referência a `estacao/quarta-edicao-workstation`.
- Na consulta aos repositórios (aarch64, 17/12/2026), o AlmaLinux 10 com EPEL 10 e CRB trouxe o Kdenlive, mas não FreeCAD, LibreCAD, Inkscape, GIMP, QGIS nem Blender. O Fedora 43 trouxe todos, menos o FreeCAD. O Debian 13 trouxe todos. A base escolhida em `estacao/base-e-build` define se a Workstation fica completa.
