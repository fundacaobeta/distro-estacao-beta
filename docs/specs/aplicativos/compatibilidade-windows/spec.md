# Spec aplicativos/compatibilidade-windows — Escada de compatibilidade, matriz e convivência com Office na nuvem

## 1. Contexto
Prefeituras chegam com sistemas de gestão (IPM, Betha, Fiorilli, Governa, Elotech), portais do governo e programas Windows (#25). A issue #37 propõe uma **escada de compatibilidade** com uma base `compat-db` e o Wine sempre disponível. A issue #35 trata de convivência com Microsoft 365 e Google Workspace, macros VBA, acervo .doc/.xls e SMB. A issue #34 trata dos portais de prestação de contas (SICONFI, SIAFIC, e-Social, Educacenso, TCEs). As issues #25, #35, #37 e #34 não têm comentário "Decisão do dono". Valem a tabela de ADRs do plano e as **decisões novas do dono**: (1) o ReactOS é laboratório em estágio alfa, e a Beta abre issues e ajuda o projeto, acompanhando o que ele faz; (2) **Windows remoto e VM não são usados, mesmo que o órgão tenha licença**. O caminho é Wine ao máximo, evitando Windows. Há **convivência**: máquinas que não serão migradas continuam em Windows, gerenciadas pelo BETA Control.

## 2. Objetivo
Dar à Beta uma promessa comercial limitada e verificável: **"lista fechada e publicada de aplicativos que rodam nativos, na web ou no Wine; o que não roda continua na máquina Windows do órgão, em convivência, e a Beta não oferece Windows remoto nem VM"**. A lista é uma matriz de compatibilidade assinada e mantida com teste e evidência. A matriz também escolhe o degrau de cada aplicativo, de forma automática e conservadora.

## 3. Requisitos
- **R1.** A escada tem cinco degraus: 0 nativo, 1 web, 2 Wine, 3 ReactOS (só laboratório) e 4 **convivência** (máquina Windows que não migra, gerenciada pelo BETA Control). Um aplicativo só sobe de degrau quando o inferior falha, e a razão é registrada. Windows remoto e VM não são degraus.
- **R2.** O **Wine está sempre disponível** na estação, com pipeline próprio de versão (Wine 11 ou 12 estável) em qualquer base, com um prefixo por aplicativo e receitas versionadas. Winetricks só roda por receita versionada, nunca por usuário final.
- **R3.** O ReactOS é **laboratório em estágio alfa**: desligado por padrão, sem rede, testado a cada versão. Não é degrau de produção. A Beta acompanha o projeto, abre issues reproduzíveis e ajuda com testes e, quando possível, código.
- **R4.** A Beta **não usa nem oferece Windows remoto (RDS, VDI, RemoteApp) nem VM Windows**, mesmo quando o órgão tem licença. Nenhum registro da `compat-db` pode apontar para esses caminhos. A Beta não compra nem revende licença Windows.
- **R5.** Existe a `compat-db`: um registro por aplicativo e versão, com identificadores (nome do instalador, SHA-256, ProductCode do MSI, assinatura de código), fornecedor, categoria, degrau recomendado e alternativos, receita, requisitos mínimos, flag `exige_licenca_windows`, evidência, dono e validade. O pacote é assinado.
- **R6.** Um `.exe` ou `.msi` sem registro na `compat-db` é bloqueado e abre pedido de homologação. Nada roda "para ver se funciona".
- **R7.** Um aplicativo entra num degrau da matriz só com: versão fixada do aplicativo e do runner, roteiro de teste com tarefas reais, evidência arquivada, dono e prazo de revalidação. Sem isso, o status é "não suportado".
- **R8.** A matriz inicial tem **pelo menos 10 sistemas ou portais prioritários** dos 5 fornecedores citados, com categoria de legado e estratégia, e um critério objetivo de "suportado".
- **R9.** A matriz de portais de prestação de contas (#34) registra, para cada portal do piloto, o status por navegador (Chromium padrão), por certificado e por necessidade de Java, em ordem de risco de prazo.
- **R10.** Existe um procedimento de teste antes de cada prazo crítico dos portais (SICONFI, e-Social etc.).
- **R11.** Para Office, o desvio do Zorin vale: a sugestão é app ArtCraft, depois Office web (se o órgão tem M365 ou Google), **nunca Wine** e nunca LibreOffice.
- **R12.** A convivência com Microsoft 365 e Google Workspace é por navegador, instalada como política gerenciada do Chromium (`WebAppInstallForceList`), com lista de endereços que tem dono.
- **R13.** Há um inventário de macros VBA no piloto, com decisão por macro: converter para o que o GridCraft suporta, manter na máquina Windows em convivência, usar Excel online quando o órgão tem M365 (web, degrau 1), ou descartar.
- **R14.** Os modelos oficiais (ofícios, memorandos, planilhas de prestação de contas) são validados nos apps ArtCraft, e o acervo antigo (.doc, .xls) tem rota de conversão sem LibreOffice na distro.
- **R15.** A detecção de executáveis reaproveita o Zorin Exec Guard (GPL-3.0+) e a base (GPL-2.0), adaptados, com a base municipal da Beta (IPM, Betha, Fiorilli e outros).
- **R16.** Token e smartcard têm teste por modelo em cada degrau (nativo e Wine). O resultado alimenta esta matriz. A homologação do token em si é de `aplicativos/certificados-e-assinatura`.
- **R17.** Java Web Start e applets seguem pelo OpenWebStart ou IcedTea-Web, com plano para sistemas que dependem do modo IE até 2029.

## 4. Critérios de aceite
- **CA1 (R1, R7):** a escada está em ADR e cada degrau tem critério de entrada e de saída. Um aplicativo de exemplo percorre a escada e o registro mostra o motivo de cada subida.
- **CA2 (R2):** Wine 11 (e 12, quando estável) roda **10 aplicativos reais** em 3 máquinas (4 GB, 8 GB e nova). A tabela mostra resultado por degrau.
- **CA3 (R3):** ReactOS 0.4.16 (ou a versão atual) roda em KVM de laboratório com os mesmos 10 aplicativos, sem rede, com resultado registrado. Ao menos uma issue reproduzível foi aberta no projeto (com aprovação do dono) e o acompanhamento do roadmap do ReactOS tem data da última verificação.
- **CA4 (R4):** a CI falha se um registro da `compat-db` usar degrau de Windows remoto ou VM, ou se um perfil instalar FreeRDP/RemoteApp, WinBoat ou WinApps. Nenhum cenário da matriz exige licença Windows nova.
- **CA5 (R5, R6):** o esquema da `compat-db` valida na CI, o pacote é assinado e verificado na estação, e um `.exe` sem registro é bloqueado em teste.
- **CA6 (R8):** a matriz inicial lista ao menos 10 sistemas com categoria (web puro, web com Java, ActiveX ou extensão, cliente Windows) e estratégia.
- **CA7 (R9, R10):** a matriz de portais do piloto tem status por navegador e certificado. Um roteiro de teste pré-prazo existe e foi executado uma vez.
- **CA8 (R11, R15):** abrir `wordcraft-setup.exe` ou instalador do Office em teste resulta na sugestão "app ArtCraft", e nunca em Wine.
- **CA9 (R12):** em Plasma e Xfce, três web apps instalados por política aparecem no menu com atalho e janela própria.
- **CA10 (R13, R14):** o inventário de macros do piloto tem decisão por macro. Os modelos oficiais do piloto abrem e salvam sem erro nos apps ArtCraft e são lidos por Word e Excel.
- **CA11 (R16):** ao menos 3 modelos de token têm resultado nativo e em Wine.
- **CA12 (R17):** os sistemas Java do piloto têm categoria e caminho (OpenWebStart ou outro).

## 5. Fora de escopo
- Comprar ou revender licença Windows. Oferecer Windows remoto ou VM.
- O ReactOS como degrau de produção.
- Suporte comercial CodeWeavers para todos os órgãos.
- Homologação de token e política de assinatura (`aplicativos/certificados-e-assinatura`).
- O servidor de aplicação e o Windows server do órgão (`servidores/servidor-de-aplicacao`).
- Serviço pago de calendário de obrigações (#34, P2): decisão comercial, em `produto/operacao-gerenciada`.

## 6. Dependências
- ADRs: `docs/adr/aplicativos/compatibilidade-windows-wine.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/politica-de-licencas-osi-fsf.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/estacao/imutavel-preferido.md`.
- Specs: `aplicativos/beta-apps-artcraft`, `aplicativos/certificados-e-assinatura`, `estacao/travas-shadow-ti`, `estacao/navegador-gerenciado`, `estacao/base-e-build`, `gestao/inventario-auditoria-lgpd`, `gestao/beta-control-uem`, `laboratorio/laboratorio-e-benchmarks`, `produto/operacao-gerenciada`.

## 7. Perguntas em aberto
- **Convivência com máquinas Windows:** o BETA Control (UEM) gerencia as máquinas que não migram. Falta definir o que a Beta promete sobre elas (inventário, política, atualização) e o prazo de saída, com `gestao/beta-control-uem` (#37).
- **Quem levanta os fornecedores e mantém a matriz.** Sugestão: Fundação nos 5 fornecedores iniciais, com contribuição aberta depois, assinada pela Fundação (#37, P4; #25, P2). Sem decisão registrada.
- **Suporte comercial CodeWeavers** (#37, P5) e o valor ou forma de apoio ao ReactOS, que o dono decidiu acompanhar e ajudar com issues (#37, P2).
- **Macros VBA:** a política sugerida em #35 (converter as simples e manter as complexas fora) segue sem decisão do dono (#35, P1). Sem Windows remoto, as complexas ficam na máquina Windows em convivência ou em Excel online. O que o GridCraft executa não foi medido.
- **Postura diante de M365/Google:** conviver por navegador é sugestão (#35, P2). Falta decidir se a política de web apps é só opcional por órgão ou ligada por padrão onde há contrato (#58).
- **Formato padrão interno** (#35, P3): ODF por padrão não é viável hoje, porque o GridCraft só importa ODS e o DeckCraft não tem ODP (#58).
- **Quais portais primeiro** (#34, P1) e o serviço de calendário (#34, P2).
- **Máquinas de 4 GB:** o Wine cabe na máquina de 4 GB? A medição de CA2 responde (#37).
- **Prazo de saída da convivência** (máquina Windows que não migra) e quem paga a licença dessas máquinas: continua com o órgão, fora do escopo da Beta.
