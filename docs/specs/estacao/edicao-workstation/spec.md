# Spec estacao/edicao-workstation — Edição Workstation: CAD, geoprocessamento, audiovisual e desenvolvimento

## 1. Contexto

O dono decidiu (17/12/2026, #21) que passa a existir a versão **Workstation**, ao lado de Lite, Comum e Escolar. Quatro perfis de `config/nucleo/perfis.yaml` pedem 16 GB de RAM e GPU: `engenharia-cad`, `geoprocessamento`, `audiovisual` e `desenvolvimento`. Hoje eles apontam para a Comum, que não traz os aplicativos deles e fecha as travas que o desenvolvimento em contêiner precisa abrir. A existência da edição está na ADR `estacao/quarta-edicao-workstation` (Aceito). As ADRs `estacao/edicao-workstation` e `estacao/workstation-excecoes-as-travas` estão em Proposto. A `estacao/workstation-driver-nvidia` está em Aceito (delegado). O Orca fica fora da imagem (`estacao/orca-fora-da-imagem-workstation`).

## 2. Objetivo

Definir a Workstation como edição de imagem própria sobre o desktop da Comum, com os pacotes dos quatro perfis, as exceções controladas às travas (só por perfil) e a regra de GPU, sem mudar o navegador gerenciado nem o escritório.

## 3. Requisitos

- **R1. Base e desktop.** A Workstation usa o Plasma da Comum. Não entra ambiente gráfico novo, e o limite de dois ambientes (D33, `estacao/edicoes-lite-comum-escolar`) continua valendo.
- **R2. Piso.** Mínimo de 16 GB de RAM e GPU com aceleração 3D. Dedicada para `engenharia-cad`, `geoprocessamento` e `audiovisual`; a integrada basta para `desenvolvimento`, como está no catálogo. O instalador avisa, sem bloquear, quando a máquina não atende (comportamento atual do aviso `ram_abaixo_do_perfil`).
- **R3. Pacotes.** FreeCAD, LibreCAD, QGIS, Blender, Kdenlive, Inkscape, GIMP, git, podman, bubblewrap, ferramentas de compilação e Kate (o editor padrão). O VSCodium **não** faz parte da camada Workstation: é o módulo opcional `vscodium` (R13). Cada licença conferida na fonte (plano, seção 2). Nenhum pacote do driver proprietário da NVIDIA.
- **R4. Camadas.** A imagem parte da Comum (mesmos digests, mesma camada comum) e acrescenta a Workstation em camada própria. O verificador da camada comum continua passando e a Workstation tem verificador próprio.
- **R5. Trava de execução do VSCodium (quando o módulo está presente).** O Electron do VSCodium usa o helper `chrome-sandbox` setuid enquanto os namespaces de usuário estão fechados, como o Chromium. O instalador do módulo confere o bit e o `verificar-workstation` o exige só se o módulo estiver na imagem.
- **R6. GPU.** Mesa livre por padrão. O driver proprietário da NVIDIA só entra por exceção por perfil, instalado pela TI, com medição, responsável, versão, sha256 e data de revisão (`estacao/workstation-driver-nvidia`). Decisão do dono.
- **R7. Namespaces de usuário.** Só com `perfil=desenvolvimento`, com auditoria. A Workstation instalada com `--userns permitir` para outro perfil é recusada.
- **R8. Execução.** `/home`, `/tmp`, `/var/tmp`, `/dev/shm` e `/run/user` continuam negados ao fapolicyd e `noexec`. O perfil `desenvolvimento` tem uma única área com execução, `/srv/dev`, auditada, `nosuid,nodev`. Toolchains da TI ficam em `/opt/beta-toolchains` ou entram por arquivo de confiança com sha256.
- **R9. USB.** Armazenamento somente leitura por padrão (D23). A escrita por exceção da TI tem teto de prazo por perfil (propostos: `engenharia-cad` 30 dias, `geoprocessamento` 30, `audiovisual` 90, `desenvolvimento` 7, demais 30). O USBGuard da Workstation é o da Comum (áudio, impressora, câmera e armazenamento de classe 08 pura, depois dos `reject`).
- **R10. O que não muda.** O navegador gerenciado (Chromium, mesmas políticas da Comum) e o escritório só ArtCraft (`aplicativos/escritorio-somente-artcraft`). Nenhuma instalação pelo usuário (`estacao/nenhuma-instalacao-sem-ti`): extensões do VSCodium só do catálogo da TI.
- **R11. Perfis.** Os quatro perfis preferem `workstation`, e o esquema do tenant aceita a edição. O tenant que não a lista em `edicoes.permitidas` recebe erro de composição ao usar um desses perfis.
- **R12. Custo zero.** Nenhum componente com licença paga. O VSCodium (módulo opcional) é MIT, vem do release oficial com sha256 fixado e não de repositório de terceiros.
- **R13. VSCodium é módulo opcional** (`estacao/vscodium-modulo-opcional`, decisão do dono de 18/12/2026). Os desenvolvedores usam o Orca e não o VS Code, mas algumas máquinas precisam do VSCodium. Por isso o módulo `vscodium` existe no catálogo (`config/nucleo/perfis.yaml`, `opcional: true`), nenhum perfil o traz por padrão (nem `desenvolvimento`) e a TI o liga por máquina ou por tenant em `modulos_extra`. Na imagem ele é uma camada própria sobre a Workstation (`estacao/imagens/workstation/modulos/vscodium/`), que em imagem imutável (bootc) entra pelo Containerfile do tenant e não por instalação em runtime. Sem marketplace (`extensionsGallery` removido), extensões só do catálogo da TI (T9).

## 4. Critérios de aceite

- **CA1 (R4).** `construir.sh` com `EDICAO=workstation` constrói a imagem Debian arm64, e o verificador da camada comum e o da Workstation passam no build. Tamanho da imagem e RAM em repouso registrados.
- **CA2 (R3).** Tabela de licenças com a fonte (arquivo ou página) de cada componente, e "não verificado" onde não se conferiu.
- **CA3 (R7).** Teste estático: para cada perfil da Workstation, nas bases Debian e Fedora, o sysctl de namespaces de usuário é o de bloqueio, exceto no `desenvolvimento`. `--userns permitir` é recusado fora dele.
- **CA4 (R8).** Teste estático: com a regra da Workstation, a execução em `/home`, `/tmp`, `/var/tmp`, `/dev/shm` e `/run/user` continua negada, e a de `/srv/dev` é `allow_log`. A regra só fala de `dir=/srv/dev/`.
- **CA5 (R9).** Teste: uma exceção de escrita em USB com `ate` além do teto do perfil é ignorada, e no teto vale. Sem o arquivo de teto, nada muda nas outras edições.
- **CA6 (R10).** As políticas do Chromium da Workstation são iguais às da Comum.
- **CA7 (R11).** `make test-config` passa com os quatro perfis em `workstation` e os locks dos tenants de exemplo regenerados.
- **CA8 (R7, R8). [humano]** Em máquina real com o perfil `desenvolvimento`: `podman run` rootless e `bwrap` funcionam; um binário compilado em `/srv/dev` executa; o mesmo binário em `/home` não executa; `unshare -rm` com `tmpfs` próprio fica registrado com a chave `beta-userns`.
- **CA9 (R2). [humano]** RAM em repouso e tempo de login da Workstation em máquina real de 16 GB, com a GPU de cada perfil.
- **CA10 (R6). [humano]** Medição de nouveau/NVK contra o driver proprietário num caso real (Blender e Kdenlive) antes de qualquer exceção.

## 5. Fora de escopo

- Ambiente gráfico novo, COSMIC, tiling. Escolha entre Plasma e outro desktop: `estacao/edicoes-e-ambiente-grafico`.
- Conteúdo do escritório: `aplicativos/beta-apps-artcraft`. O ArtCraft CAD (`artcraft-cadcraft`) e demais apps ArtCraft dos perfis seguem o catálogo próprio.
- A seleção da edição pelo instalador: `estacao/instalador-e-provisionamento` (dona do contrato de perfil). Esta spec só pede que ele conheça `workstation`.
- Imagem bootc do Debian (`estacao/base-e-build`), assinatura e publicação.
- DevTools do Chromium para quem desenvolve para web.

## 6. Dependências

- Specs: `estacao/edicoes-e-ambiente-grafico`, `estacao/base-e-build`, `estacao/instalador-e-provisionamento`, `estacao/politicas-da-estacao`, `estacao/travas-shadow-ti`, `estacao/navegador-gerenciado`.
- ADRs: `estacao/edicao-workstation`, `estacao/workstation-excecoes-as-travas`, `estacao/workstation-driver-nvidia`, `estacao/edicoes-lite-comum-escolar`, `estacao/travas-userns-noexec-run-user-e-doh`, `estacao/usb-armazenamento-somente-leitura`, `estacao/nenhuma-instalacao-sem-ti`, `aplicativos/escritorio-somente-artcraft`, `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`.

## 7. Perguntas em aberto

- O dono aceita a regra de GPU (Mesa por padrão, NVIDIA proprietária só por exceção com medição)?
- O dono libera `/srv/dev` e os namespaces de usuário no perfil `desenvolvimento`, com auditoria, ou prefere manter o desenvolvimento só em máquina separada da rede?
- Os tetos de prazo de escrita em USB (30, 30, 90, 7 dias) servem?
- ~~VSCodium ou só Kate e KDevelop?~~ Respondida em 18/12/2026: Kate é o editor padrão e o VSCodium é módulo opcional (R13, `estacao/vscodium-modulo-opcional`).
- O Orca (orquestrador de agentes e worktrees que os desenvolvedores usam) entra nas máquinas de desenvolvimento? Hoje **não** está na imagem e nada dele foi instalado. Antes de qualquer resposta é preciso conferir a licença e o custo zero (`produto/custo-zero-de-licenca`) na fonte, o que ainda não foi feito.
- Quem desenvolve para web precisa de DevTools no Chromium?
- Se a base escolhida for AlmaLinux 10, os seis aplicativos que faltam nos repositórios vêm de onde?
- `ti-suporte`, `dados-bi`, `hospital-imagem` e `seguranca-cftv` também pedem 16 GB. Eles continuam na Comum?
