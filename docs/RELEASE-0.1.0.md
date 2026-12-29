# Estação Beta e BETA Alicerce: notas da versão 0.1.0

## Resumo para quem não é da área técnica
A Estação Beta é uma distro Linux (sistema operacional gratuito) para computadores do setor público. O BETA Alicerce é o conjunto de servidores e ferramentas que gerencia esses computadores. A versão 0.1.0 é o **primeiro protótipo** dos dois, reunido num único repositório.

- **O que existe:** código, configurações, testes e documentação de quase todas as peças. Imagens da distro (três bases, edições Lite e Comum) foram construídas e verificadas em contêiner. Um pendrive de teste para máquinas x86 foi montado pelo CI do GitHub e deu boot numa máquina virtual (QEMU).
- **O que não existe:** nada foi provado em computador de verdade. Não há instalação em disco real, nem teste em máquina de prefeitura, nem boot em hardware físico, nem teste em Windows real.
- **O que não é:** não é um produto pronto para uso em produção, e não há imagem nem pendrive assinado para baixar. Nenhuma imagem foi publicada.
- **Para quem serve:** para quem avalia o desenho, reproduz os testes ou ajuda a levar o projeto à primeira máquina real.

Esta versão ainda não foi etiquetada nem publicada. A tag assinada, o GitHub Release, a chave de assinatura, a publicação das imagens e a dos sites dependem de pessoa e estão em [produto/release-0-1-0](specs/produto/release-0-1-0/tasks.md).

## Como ler as evidências
Cada item abaixo diz em que nível está, com quatro níveis separados:
- **Implementado:** o código ou o documento existe no repositório.
- **Testado:** um teste automático ou uma medição rodou, com o resultado registrado. O ambiente de cada teste está dito.
- **Publicado:** o artefato está disponível a terceiros. Nesta versão, nada está.
- **Validado em campo:** rodou em máquina, rede ou órgão reais. Nesta versão, nada está.

Os testes rodaram em três ambientes: contêiner Docker no Mac do dono (arm64, sem rede nos testes de unidade), CI do GitHub (x86-64, incluindo QEMU com UEFI) e scripts locais no Mac. Nenhum deles é máquina real do público-alvo. O estado por especificação está no [ROADMAP](specs/ROADMAP.md).

## O que a 0.1.0 inclui, por área

O desenho do conjunto está no [diagrama do README](../README.md#visão-geral-do-ecossistema).

### Estação (a distro)
- **Imagens** (`estacao/imagens/`): construção de imagens em Debian 13, Fedora bootc 43 e AlmaLinux 10 bootc. A edição Lite foi medida nas três bases e a Comum no Debian (a Escolar tem política e configuração, sem imagem própria medida). A imagem Debian não é bootc (é uma imagem de contêiner para comparação). Evidência: [estacao/imagens/RESULTADOS.md](../estacao/imagens/RESULTADOS.md), em contêiner arm64. A edição Workstation (para engenharia, GIS e design) tem desenho e políticas; a imagem Debian arm64 foi construída e verificada em contêiner (8,71 GB), sem boot e sem desktop. O desenho técnico da Workstation é *Proposto*. Fedora e Alma da Workstation não foram construídas. Ver [ESTUDO da Workstation](../estacao/imagens/workstation/ESTUDO.md).
- **Políticas** (`estacao/politicas/`): travas contra instalação sem a TI, regras de rede, auditoria, navegador Chromium gerenciado, certificados (ICP-Brasil, Kerberos, token simulado). Testadas em contêiner Debian 13 (por exemplo, 13 de 13 contornos de rede bloqueados na edição Comum). Nos testes de execução e elevação, 9 de 23 contornos passaram e estão registrados como lacuna ([PLACAR](PLACAR.md)).
- **Instalador por perfil de uso** (`estacao/instalador/`): motor de decisão e primeiro boot, testados em contêiner. Nenhuma instalação em disco real.
- **Kit Windows** (`estacao/windows/`): instalação e GPO para as máquinas Windows que convivem com a Estação. Só análise estática e funções puras em PowerShell. Nenhuma instalação em Windows.
- **Pacotes próprios** (`estacao/pacotes/`): fontes métricas e tema.

### BETA Alicerce (servidores e gestão)
Todas as peças abaixo são provas de conceito em contêiner (Docker no Mac, arm64). A 0.1.0 não tem instalação de servidor em máquina real.
- **Agente Beta** (`alicerce/agente/`, Rust, versão 0.1.0): coleta e envia telemetria no contrato `beta.telemetria/v1`. Testes em arm64. Nada em x86-64, Windows real nem máquina de 2 GB. Resultados em [RESULTADOS.md](../alicerce/agente/RESULTADOS.md).
- **Extensão de navegador** (`alicerce/extensao-navegador/`, 0.1.0): testada no Chromium 156 headless em Debian 13.
- **Gestão de dispositivos** (`alicerce/control/poc/`): Fleet Free e OpenUEM comparados em Docker. É estudo, e não há produto próprio ainda. Ver [ESTUDO](../alicerce/control/poc/ESTUDO.md).
- **Identidade** (`alicerce/identidade/`): laboratório com Samba AD e Keycloak, SSSD, login offline e revogação. Ver [ESTUDO](../alicerce/identidade/laboratorio-ad/ESTUDO.md). A prova de conceito do UCS não consta.
- **Servidor de aplicações, imagem do servidor, infraestrutura como código** (`alicerce/servidor/`, `alicerce/infra/`): Dokploy em contêiner, composição de imagem de servidor com verificação SCAP, módulos OpenTofu testados com `tofu test` e `apply` em laboratório.
- **Gerenciador de senhas e workspace** (`alicerce/senhas/`, `alicerce/workspace/`): Vaultwarden com SSO, Stalwart, Nextcloud e Jitsi em contêiner.
- **DNS e filtragem** (`alicerce/dns/`): só dimensionamento em `lab/dns/` e módulo de infraestrutura. O [README da pasta](../alicerce/dns/README.md) diz que ainda não há código próprio.

### Configuração como código (`config/`)
Contrato do tenant (a configuração de uma prefeitura), núcleo Beta com padrões e travas, quatro tenants de exemplo, composição, validação, geração de pacote e assinatura. Testado offline no Mac por `config/testar.sh`. O núcleo está na versão 1.0.0 do seu contrato, que é independente da versão do repositório (ver [produto/versao-0-1-0-e-versionamento](adr/produto/versao-0-1-0-e-versionamento.md)).

### Laboratório, pendrive e bancada (`lab/`)
- **Rodada 1** (`lab/resultados/rodada-1/`): medições de RAM por ambiente gráfico, fidelidade do ArtCraft contra a régua LibreOffice, agentes (osquery e Wazuh), em contêiner arm64. Exemplo: 67% dos DOCX com o mesmo número de páginas da régua com fontes métricas ([PLACAR](PLACAR.md)).
- **Pendrive de teste** (`lab/pendrive/`): gravador, menu GRUB, seis candidatas (três bases, duas edições). O CI do GitHub construiu as candidatas e rodou boot UEFI no QEMU, com Secure Boot no Debian (execução do workflow `pendrive` de 17/12/2026, concluída com sucesso). A imagem de 8 GB sai sem assinatura, em modo laboratório, como rascunho.
- **Bancada x86** (`lab/bancada-x86/`): módulos de inventário e medição para rodar numa máquina real. Provada em contêiner; nenhuma máquina real a executou ainda.
- **Outros laboratórios:** detecção (Wazuh e CrowdSec), antivírus (ClamAV), compatibilidade com Windows (Wine) e DNS.

### Qualidade, segurança e cadeia de software
- **Avaliações** (`ferramentas/avaliacao/`, `make avaliar`): mutação, perguntas de referência (golden set, 93,75% em 18/12/2026), consistência e outras, sem rede. Placar em [PLACAR.md](PLACAR.md).
- **Cadeia de software** (`ci/cadeia/`): varredura de segredos, CVE, Dockerfile, shell e workflows, com ferramentas em contêineres de digest fixado e uma linha de base de achados.
- **Ferramentas** (`ferramentas/`): inventário de hardware e validador de documentos. **Pesquisa e modelos:** `pesquisa/compras/` (dados públicos) e `modelos/compras/`.

### Documentação e sites
Specs e ADRs por domínio, ROADMAP e índice de decisões. Os dois sites públicos (`apps/estacao/` e `apps/alicerce/`) têm build e testes locais, mas **não estão publicados**.

## O que funciona, e com qual evidência

| Item | Implementado | Testado | Publicado | Validado em campo |
|---|---|---|---|---|
| Imagens Lite (3 bases) e Comum (Debian) | sim | contêiner arm64 | não | não |
| Imagem Workstation (Debian) | sim | construída e verificada em contêiner, sem boot | não | não |
| Pendrive x86 (seis candidatas) | sim | boot UEFI em QEMU no CI do GitHub | rascunho sem assinatura, não público | não |
| Políticas, travas e navegador | sim | contêiner Debian 13 | não | não |
| Instalador por perfil | sim | contêiner | não | não |
| Kit Windows | sim | análise estática e funções puras | não | não |
| Agente Beta e extensão | sim | arm64 e Chromium headless | não | não |
| Identidade, servidor, senhas, workspace, gestão | sim, como prova de conceito | contêiner | não | não |
| Configuração como código e assinatura | sim | offline no Mac (`make test-config`) | não | não |
| Bancada x86 | sim | contêiner | não | não |
| Avaliações de qualidade | sim | `make avaliar` | não | não |
| Sites da Estação e do Alicerce | sim | build, testes e HTTP 200 locais | não | não |

Os comandos de verificação da 0.1.0 estão em [produto/release-0-1-0](specs/produto/release-0-1-0/spec.md). O conjunto de testes do repositório prova que o código faz o que o teste afirma. Não prova benefício operacional.

## Evidências de qualidade da 0.1.0 (medidas em 23/12/2026)
Medições feitas sem alterar código de produto. Cada relatório diz o método, os limites e o que reprovou.

| Verificação | Resultado | Relatório |
|---|---|---|
| OpenSSF Scorecard | 5,7 de 10 (linha de base 4,0). 0 em proteção de branch, revisão de código, licença (o arquivo `LICENSE` entrou em 28/12/2026, depois da medição) e releases assinadas | [scorecard](../lab/resultados/avaliacoes/2026-12-23-scorecard.md) |
| Acessibilidade dos sites (axe-core, claro e escuro, 1280 e 390 px) | 0 críticas, 6 sérias (Estação), 116 moderadas; contraste sem violações; causa principal: `main` aninhado | [sites](../lab/resultados/avaliacoes/2026-12-23-sites.md) |
| Links dos sites | 0 internos quebrados em 264 páginas; 8 externos inconclusivos por bloqueio de robô | [sites](../lab/resultados/avaliacoes/2026-12-23-sites.md) |
| Peso e requisições externas dos sites | 1,4 a 1,8 MB por página; 0 requisições externas | [sites](../lab/resultados/avaliacoes/2026-12-23-sites.md) |
| Metadados dos sites | title, description, lang e og:title presentes; `og:image` só na página inicial e com domínio de exemplo | [sites](../lab/resultados/avaliacoes/2026-12-23-sites.md) |
| Avisos de segurança nas dependências dos sites | 0 críticas, 0 altas, 1 moderada (`terser`); `ferramentas/docs` com 2 altas e 12 outras (`mermaid`, `lodash-es`, `parse5`) | [dependências](../lab/resultados/avaliacoes/2026-12-23-dependencias-sites.md) |
| Licenças das dependências dos sites | 839 pacotes em cada site; nenhuma licença proprietária, Elastic, SSPL ou BUSL; os projetos próprios estavam `UNLICENSED` na medição e passaram a `MIT` depois (T9, decisão do dono em 28/12/2026) | [dependências](../lab/resultados/avaliacoes/2026-12-23-dependencias-sites.md) |
| Pendrive no CI | workflow `pendrive`, execução `50127270368` de 17/12/2026 (commit `d6de290`), sucesso; anterior à entrada Escolar e à Workstation no pendrive, então não vale para o commit da tag | [workflow](https://github.com/fundacaobeta/distro-estacao-beta/actions/runs/50127270368) |
| Critérios de aceite | 448 critérios em 39 specs: 63 com teste automático (14,1%), 333 sem marca de teste (74,3%) | [critérios](../lab/resultados/avaliacoes/2026-12-23-criterios-de-aceite.md) |
| Perguntas de referência | 80 perguntas, 0 erros; última nota 93,75% (18/12/2026) | [critérios](../lab/resultados/avaliacoes/2026-12-23-criterios-de-aceite.md) |
| `make avaliar PULAR=mutacao` e `validar.py` | código 0 nos dois | [critérios](../lab/resultados/avaliacoes/2026-12-23-criterios-de-aceite.md) |
| `make test-docs` | **falha** na fixture Mermaid dos sites (`apps/estacao/test/fixtures/mermaid.md:4`) | [critérios](../lab/resultados/avaliacoes/2026-12-23-criterios-de-aceite.md) |

Os sites foram medidos num build do commit `HEAD` em ambiente local; nada foi publicado nem visto em navegador de usuário real.

## O que não está incluído
- Boot, instalação ou atualização em máquina real, em x86 ou arm. A bancada x86 existe para produzir a primeira prova.
- Imagens ou pendrives assinados e publicados. Não há chave minisign.
- O ArtCraft como aplicativo de escritório: o ArtCraft não tinha app estável em 15/12/2026 e não há pacote nem catálogo próprio ([aplicativos/beta-apps-artcraft](specs/aplicativos/beta-apps-artcraft/spec.md)). O LibreOffice só serve de régua de laboratório.
- Perfis de escola e de saúde: só documento, sem medições da Fase 0.
- Operação gerenciada (modelo de negócio): só documento, com a pergunta Q6 aberta.
- Inventário, auditoria e LGPD: só documento. Retenção e base legal dependem do encarregado e do jurídico.
- Código próprio de DNS e filtragem.
- Sites no ar, domínio e conta Cloudflare.
- Fedora e Alma da Workstation.

## Limites conhecidos
- **Nenhum resultado vem de máquina real.** A contagem do [ROADMAP](specs/ROADMAP.md) é: 0 specs provadas em máquina real.
- **CI da `main`:** em 22/12/2026 os workflows `ci`, `codeql` e `sast` concluíram com sucesso no commit `6643f75`, depois da correção dos achados de ShellCheck (SC2337). A 0.1.0 só sai com os três verdes no commit exato da tag ([produto/release-0-1-0](specs/produto/release-0-1-0/spec.md), R1, CA1), o que se confere de novo na hora.
- **Scorecard:** medido de novo em 23/12/2026 (v5.7.0, commit remoto `6643f75`): **5,7 de 10**, contra 4,0 da linha de base de 16/12/2026. Ficaram em 0 a proteção de branch, a revisão de código (0 de 30 changesets aprovados), o arquivo de licença, as releases assinadas, o selo OpenSSF Best Practices, o fuzzing e a manutenção (projeto com menos de 90 dias). O que sobe depende do dono. Detalhe em [o relatório](../lab/resultados/avaliacoes/2026-12-23-scorecard.md).
- **Arquitetura:** a maior parte das medições é arm64 emulado ou nativo no Mac. x86 só aparece no CI.
- **Contornos de execução e elevação:** 9 de 23 passaram e estão registrados como lacuna.
- **Qualidade medida:** os números de ArtCraft e de RAM vêm de contêiner com Xvfb, sem hardware de usuário. As seis baterias de mutação do placar (22/12/2026) mataram 100% das mutações; a `config-travas` agora mede (5 de 5).
- **Idioma e pessoas:** o repositório é em português. A equipe é uma IA, uma ou duas pessoas e a comunidade, então revisão humana é escassa.

## Decisões do dono ainda pendentes
ADRs com status *Proposto* (índice em [adr/README.md](adr/README.md)):
- [Componentes críticos só com licença OSI ou FSF](adr/produto/politica-de-licencas-osi-fsf.md)
- [Base da distro](adr/estacao/base-da-distro.md)
- [Workstation: desenho técnico](adr/estacao/edicao-workstation.md), [exceções às travas](adr/estacao/workstation-excecoes-as-travas.md) e [driver NVIDIA](adr/estacao/workstation-driver-nvidia.md)
- [Visual inspirado no Zorin](adr/estacao/visual-inspirado-no-zorin.md)
- [Telemetria: regras de dados](adr/gestao/telemetria-regras-de-dados.md)
- [Pendrive: manifesto `beta.pendrive/v2`](adr/laboratorio/pendrive-manifesto-v2.md)

**Licença:** código MIT (`LICENSE`) e conteúdo CC BY 4.0 (`LICENSE-CONTEUDO`), decisão do dono em 28/12/2026 ([ADR](adr/produto/licenca-mit-para-o-codigo.md)). Não é parecer jurídico (issue #94).

Outras decisões e ações que dependem de pessoa:
- Chave de assinatura minisign e a cerimônia de geração.
- Domínio e conta da Cloudflare para os sites; revisão da página de privacidade pelo encarregado ou jurídico.
- Renomear o repositório no GitHub, hoje mais estreito que o conteúdo.
- Primeira máquina real (bancada x86) e piloto em Betim, o ambiente de homologação.
- Pergunta Q6 da operação gerenciada.
- Publicar a tag `v0.1.0`, o GitHub Release e as imagens, depois de revisão.
