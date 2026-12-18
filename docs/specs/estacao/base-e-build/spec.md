# Spec estacao/base-e-build — Base da distro, derivação, build e atualização

## 1. Contexto

A Estação Beta ainda não tem base escolhida. A discussão #2 comparou dez candidatas e, na rodada 3, reduziu a escolha a três finalistas (Debian 13, Fedora bootc, AlmaLinux 10 Atomic v2) mais uma trilha curta (openSUSE Leap 16.1 imutável). A #3 trata de build, imutabilidade, assinatura, canais e atualização offline. A #49 (panorama de mais de 60 distros) e a #50 (grau de derivação) mostram o que reaproveitar e quando um fork se justifica. A #53 define o laboratório em Betim que gera os números que faltam: quantas máquinas têm menos de 4 GB de RAM e quantas têm CPU anterior a x86-64-v2.

A equipe é 1 IA + 1–2 pessoas + a comunidade (ver `docs/adr/produto/equipe-ia-e-comunidade.md`). A estimativa da #50 para uma derivada fina é de 3 a 5 pessoas. Esta spec trata isso como restrição de escopo: nada que exija manutenção contínua por mais gente do que existe.

## 2. Objetivo

Escolher a base da Estação Beta por evidência medida em máquinas reais, fixar o grau de afastamento da base (derivada fina) e entregar um pipeline de build que gere imagens reproduzíveis, assinadas, atualizáveis por espelho local ou pendrive e com rollback comprovado.

## 3. Requisitos

- **R1. Finalistas.** O laboratório avalia Debian 13 tradicional com snapshots btrfs (spike opcional de ABRoot), Fedora bootc e AlmaLinux 10 Atomic (build x86-64-v2). openSUSE Leap 16.1 imutável entra como trilha curta em 5 máquinas. CentOS Stream 10 (piso x86-64-v3), Ubuntu 24.04/26.04 (26.04 pede 6 GB de RAM), Aeon/Kalpa, Vanilla OS e Endless OS ficam fora como base e servem só de referência de mecanismo.
- **R2. Piso de hardware.** Só 64 bits. RAM mínima de 2 GB na edição Lite e 4 GB na Comum. A edição Escolar usa a mesma base e herda o piso do hardware em que for instalada. BIOS legado e UEFI suportados. O nível de CPU é decidido por inventário (`/lib64/ld-linux-x86-64.so.2 --help`), não por geração do processador.
- **R3. Derivada fina.** A Beta não faz hard fork da distro. Mantém repositório de sobreposição assinado só para o que cria ou substitui. Fork de componente só com gatilho registrado e ADR curto por componente.
- **R4. Política de pacote substituído.** Todo pacote que a Beta substitui (Wine, kernel, Mesa, Plasma) tem dono, SLA de correção de CVE crítico (72 horas, na tabela de prazos de `seguranca/cadeia-de-software-segura` R17), teste automático e data de retirada. A lista de substituídos começa vazia e cresce só com medição que a justifique.
- **R5. Pipeline reproduzível.** Cada imagem sai de um Containerfile ou receita versionada, construída em CI, com SBOM e assinatura. A imagem é reconstruída ao menos uma vez por semana para absorver correções de segurança.
- **R6. Rollback.** A base escolhida volta ao estado anterior por mecanismo atômico ou por snapshot, inclusive com corte de energia durante a atualização.
- **R7. Atualização offline e em rede ruim.** A estação atualiza só por espelho local ou pendrive, sem internet. Os bytes por atualização mensal são medidos.
- **R8. Canais.** Existem os canais estável, teste e piloto, com janela de atualização definida. Servidores atualizam a réplica de identidade primeiro.
- **R9. Execução controlada em qualquer base.** A bateria de contornos de `estacao/travas-shadow-ti` roda em cada finalista. O resultado entra na decisão da base.
- **R10. Periféricos e tokens.** Impressoras do inventário de Betim e três famílias de middleware de token ICP-Brasil (SafeNet, SafeSign, Watchdata/Feitian) funcionam na base escolhida. Cada driver tem forma de entrega registrada (imagem, camada ou servidor de impressão).
- **R11. Regra de decisão aplicada.** A escolha usa a regra da seção de critérios de aceite, com os limites confirmados pelo dono antes da semana 2 do laboratório.
- **R12. Licenças.** O arquivo LICENSE de toda ferramenta candidata a fork (Exec Guard, ferramentas do Pardus, mintupdate, mintinstall, mintsources, `security-misc`, ABRoot) é conferido antes de qualquer cópia. Sem licença clara, não entra.
- **R13. Esforço medido.** O laboratório registra as horas-pessoa para gerar uma imagem nova, trocar de ciclo e adicionar um driver. Esse número desempata finalistas.
- **R15. Homologação Alpha por ondas.** A homologação Alpha cobre a prefeitura inteira, em ondas sorteadas e estratificadas por perfil de hardware. O laboratório de 36 máquinas decide a base. As ondas validam a base escolhida no parque real, e cada onda só avança com a anterior sem pendência crítica.
- **R14. Imagens de servidor.** O mesmo pipeline constrói as imagens de servidor. O conteúdo de cada imagem de servidor é definido em `servidores/servidor-de-aplicacao` e `identidade/servidor-de-identidade`.

## 4. Critérios de aceite

- **CA1 (R1, R2).** Inventário das máquinas do laboratório publicado, sem dado pessoal, com percentual do parque por RAM (2, 4, 8 GB ou mais) e por nível de CPU (v1, v2, v3).
- **CA2 (R1, R9, R10).** Todo item "a validar" da comparação da #2 tem resultado "passou", "falhou" ou "não testado" no relatório.
- **CA3 (R6).** Rollback bem-sucedido em 10 de 10 tentativas por finalista, incluindo corte de energia no meio da atualização.
- **CA4 (R7).** Cada finalista atualiza uma máquina sem internet, só por espelho local ou pendrive. Os bytes de uma atualização mensal ficam registrados.
- **CA5 (R9).** Nenhum contorno da bateria de `estacao/travas-shadow-ti` executa sem gerar evento, nos casos de Flatpak de usuário, AppImage e binário em `/home`.
- **CA6 (R10).** Pelo menos 95% dos modelos de impressora do inventário imprimem sem ajuste do usuário. Os tokens das três famílias assinam um PDF e autenticam em um portal.
- **CA7 (R2).** No estrato de 2 GB, nenhum evento de OOM em 8 horas de uso simulado. Se nenhum finalista passar, a Lite só vale para 4 GB ou mais e as máquinas de 2 GB viram exceção com prazo (`hardware/hardware-e-obsolescencia`).
- **CA8 (R11).** Regra aplicada: (a) se mais de 10% do parque tiver CPU anterior a v2 ou menos de 4 GB, o Debian lidera a Lite e a pergunta passa a ser "uma ou duas bases"; (b) se o parque for majoritariamente v2 ou superior com 4 GB ou mais e um imutável passar em CA3, CA5 e CA6, o imutável com melhor classificação lidera as edições Lite e Comum (a Escolar herda a decisão) e o Debian fica como fallback documentado; (c) se nenhum imutável passar, o Debian lidera com ABRoot como segunda trilha.
- **CA9 (R3, R4).** A política de pacotes substituídos existe e um teste de `apt full-upgrade` entre dois pontos do Debian 13 (ou o equivalente da base escolhida) com o repositório de sobreposição ligado termina sem intervenção em 10 máquinas.
- **CA10 (R5).** Duas construções da mesma revisão geram imagens com o mesmo digest dos artefatos reproduzíveis, ou o relatório lista o que difere e por quê. Cada imagem publicada tem assinatura verificável e SBOM.
- **CA11 (R12).** Tabela de licenças das ferramentas candidatas preenchida a partir do arquivo LICENSE.
- **CA12 (R13).** Relatório registra as horas-pessoa por ciclo, por imagem nova e por driver, por finalista.
- **CA14 (R15).** O plano de ondas define o sorteio por estrato (RAM, nível de CPU, disco, firmware, GPU, periféricos), o tamanho de cada onda, o critério de avanço e o critério de parada. Cada onda registra instalações concluídas, intervenções manuais e chamados abertos.
- **CA13 (R5, R8).** O ADR da base é escrito a partir do relatório, com status "proposto" até o dono aceitar.

## 5. Fora de escopo

- Hard fork da distro inteira. Os gatilhos que o reabririam estão na #50: o Debian parar de entregar algo que a Beta não consegue manter por fora, mudança de governança ou licença do Debian, ou 15 pessoas dedicadas com financiador por cinco anos.
- Debian com bootc como produto. O estado em 2026 é experimental (`bootcrew/debian-bootc` arquivado em 19/03/2026; `DaemonCores/debian-bootc` em "Developer Alpha").
- Suporte a 32 bits. Exceção de órgão com parque i386 é tratada em `hardware/hardware-e-obsolescencia`.
- Escolha de ambiente gráfico (`estacao/edicoes-e-ambiente-grafico`), instalador (`estacao/instalador-e-provisionamento`) e conteúdo das travas (`estacao/travas-shadow-ti`).
- Método do laboratório (amostra, cronograma, inventário): é de `laboratorio/laboratorio-e-benchmarks`. Esta spec só fixa o que o resultado precisa provar para decidir a base.
- Definição do formato de assinatura, SBOM e varredura: é de `seguranca/cadeia-de-software-segura`. Esta spec consome esse contrato.

## 6. Dependências

- Specs: `laboratorio/laboratorio-e-benchmarks` (método e máquinas), `seguranca/cadeia-de-software-segura` (assinatura e SBOM), `produto/governanca-e-licencas` (licenças e marca), `hardware/hardware-e-obsolescencia` (classes de máquina), `estacao/travas-shadow-ti` (bateria de contornos), `identidade/servidor-de-identidade` (login em cada finalista).
- ADRs: `docs/adr/estacao/base-da-distro.md` (proposto), `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)), `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/politica-de-licencas-osi-fsf.md`.

## 7. Perguntas em aberto

- Tamanho de cada onda da homologação Alpha e critério de parada: a decisão do dono cobre a prefeitura inteira em ondas sorteadas e estratificadas, mas não fixa números.
- Qual dos finalistas lidera cada edição? Depende dos números do parque (#2, #53).
- O dono aceita os limites de 10%, 90% e 95% da regra de saída, ou os ajusta antes da semana 2 do laboratório? (#53, P3)
- Uma base ou duas famílias? Provisório: decidir pelo inventário da semana 1 (#2, rodada 3, P3).
- O repositório APT próprio assinado e os espelhos por órgão entram desde a v1? A #50 trata o repositório próprio como pré-requisito da derivada fina, mas o dono não respondeu (#2 pergunta 10; #50 pergunta 2).
- SLA de CVE crítico para pacote substituído: 72 horas é proposta (#50, pergunta 3).
- Debian entra com spike de ABRoot em 6 máquinas? A sugestão é sim (#53, P4); o dono não respondeu.
- Quem fala com os mantenedores upstream (Pardus, Zorin, Mint, Vanilla OS, Endless)? (#50, pergunta 4)
