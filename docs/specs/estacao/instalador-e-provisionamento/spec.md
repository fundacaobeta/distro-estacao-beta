# Spec estacao/instalador-e-provisionamento — Instalador que pergunta o uso e provisionamento das estações

## 1. Contexto

A #10 trata de implantação das estações: PXE, pendrive, imagem clonada, primeiro boot, descoberta do órgão, hardware antigo, rede lenta e segredos de ingresso. A #22 detalha o instalador inteligente. O dono decidiu: "O instalador vai perguntar qual o uso da máquina e instalar o que for necessário". A edição (Lite, Comum ou Escolar) é sugerida pelo hardware e pelo uso. O perfil de uso é configuração, não imagem. Esta spec é a dona do contrato de **perfil de uso** do repositório (ver `AGENTS.md`).

## 2. Objetivo

Uma mídia única que detecta o hardware, sugere a edição, pergunta o uso da máquina, aplica o perfil e entrega uma estação pronta para o órgão, sem credencial fixa na imagem, em pendrive, por rede ou em máquina selada de fábrica.

## 3. Requisitos

- **R1. Edição pelo hardware.** O instalador sugere a Lite se a máquina tiver menos de 4 GB de RAM ou CPU muito antiga. Nos demais casos sugere a Comum. A TI pode trocar a sugestão, com o motivo registrado.
- **R16. Edição Escolar.** A Escolar é uma das quatro edições e é escolhida no instalador quando o uso é escola ou laboratório. Ela aplica o filtro de DNS mais restrito e o perfil de laboratório sobre o desktop da Lite ou da Comum, conforme o hardware. O manifesto registra `edicao: escolar`.
- **R17. Edição Workstation.** Quando o perfil prefere a Workstation (`edicao_preferida: workstation` em `config/nucleo/perfis.yaml`) e o hardware atende, o instalador escolhe a Workstation. O hardware atende com 16 GB ou mais de RAM nominal (`edicao.workstation_ram_nominal_min_gb` em `decisao/regras.json`), a GPU que o perfil exige (dedicada reconhecida como dedicada, ou qualquer GPU para o perfil de GPU integrada) e um hardware que sozinho já levaria à Comum. Senão o instalador cai para a Comum, ou para a Lite se o hardware levar a ela, com aviso no manifesto (`ram_abaixo_do_minimo_workstation`, `gpu_dedicada_ausente`, `gpu_dedicada_a_confirmar`, `gpu_ausente`, `edicao_abaixo_da_preferida`). A Workstation usa o desktop e a imagem da Comum (`edicao_desktop: comum`). O preseed, o firstboot e o motor repassam `--edicao workstation --perfil <perfil>` ao `estacao/politicas/instalar.sh`.
- **R18. `--userns permitir` só na Workstation de desenvolvimento.** O `instalar.sh` recusa (código 2, sem gravar nada) `--userns permitir` em qualquer caso que não seja `--edicao workstation --perfil desenvolvimento`, inclusive na Lite, na Comum e na Escolar. Regra da ADR `estacao/workstation-excecoes-as-travas`.
- **R2. Pergunta de uso.** O instalador pergunta a finalidade da máquina e grava o perfil no inventário. Os perfis vêm do **catálogo do núcleo** em `config/nucleo/perfis.yaml` (tabela legível em `config/nucleo/PERFIS.md`). São 39 perfis em 10 famílias, que cobrem prefeitura, estado e União: administração e gestão; engenharia, obras e território (por exemplo CAD e geoprocessamento); saúde (UBS, hospital assistencial, imagem/PACS, laboratório, farmácia, SAMU); assistência social; educação; cultura (arte, audiovisual, maker); segurança pública e trânsito; legislativo e controle; tecnologia; e uso especial (quiosque, sinalização digital, equipamento legado). Cada perfil declara edição preferida, RAM mínima, GPU, tipo de sessão, classe de dados, rede e se é serviço 24x7, e soma **módulos** (27, como token ICP, impressora de etiqueta, mesa digitalizadora, plotter, DICOM, sessão efêmera). O instalador agrupa a pergunta por família e esfera.
- **R3. Perfil é configuração.** O perfil é um conjunto de pacotes, políticas e configurações vindo do repositório do tenant. Não existe uma imagem por perfil nem por secretaria.
- **R4. Quem responde.** O técnico de TI ou o pré-cadastro (número de série para perfil). O servidor público não escolhe o perfil.
- **R5. Mesmo resultado por qualquer via.** O mesmo perfil instalado pela pergunta ou pelo pré-cadastro gera o mesmo hash de configuração.
- **R6. Troca de perfil sem reinstalar.** A troca é ação do BETA Control, fica auditada e não reinstala a máquina.
- **R7. Manifesto assinado.** A decisão é separada do motor de instalação. Um manifesto versionado e assinado descreve edição, perfil, drivers, disco e política. O mesmo manifesto serve ao técnico com pendrive, ao PXE sem interação e à máquina OEM. Assim a Beta pode trocar de motor de instalação.
- **R8. Descoberta do órgão.** Número de série consultado no inventário é o caminho principal. Token ou QR de uso único para máquina nova ou sem registro. DHCP/DNS localiza o servidor de implantação do órgão. Escolha manual é o último recurso. O grupo do diretório só confirma o perfil depois do ingresso, porque só existe depois dele.
- **R9. Sem segredo persistente.** Nenhuma senha de administrador, credencial de ingresso ou segredo fica na ISO, na imagem ou no manifesto. O ingresso usa credencial temporária de uso único ou prazo curto, emitida por órgão e revogável. O token de matrícula tem modelo de ameaça (vazamento, reutilização, DHCP falso, série duplicada).
- **R10. Máquina vendida pela Beta (OEM).** Chega selada, genérica, sem usuário nem órgão. O primeiro boot executa o assistente (idioma, rede, token ou série, ingresso, políticas). Identidade e segredos são gerados no primeiro boot, nunca clonados.
- **R11. Vias de instalação.** Pendrive com ISO híbrida UEFI/BIOS e imagem embutida para uso offline. PXE ou UEFI HTTP boot com servidor de implantação local do órgão (espelho de pacotes e imagens). Imagem de fábrica para lotes homogêneos.
- **R12. Rede lenta ou ausente.** O servidor de implantação local (PXE, espelho, cache) atende o órgão sem internet. Firmware de Wi-Fi vem na mídia para máquina sem driver.
- **R13. Reinstalação rápida.** Reset para a imagem padrão sem perder a configuração do tenant, com o estado local salvo conforme a política do órgão.
- **R14. Acessibilidade do instalador.** Leitura de tela funciona da primeira tela ao fim, e há modo de alto contraste.
- **R15. Detecção de hardware.** O `beta-probe` lê RAM, CPU (nível x86-64 pelo carregador dinâmico), GPU (teste real de OpenGL e Vulkan), disco rotacional ou SSD, TPM, UEFI ou BIOS, DMI e rede. Máquina sem aceleração OpenGL por hardware é sugerida para a Lite.

## 4. Critérios de aceite

- **CA1 (R1).** Em VM com 2 GB, o instalador sugere a Lite. Em VM com 8 GB e aceleração, sugere a Comum. Em VM com 3 GB, sugere a Lite. Duas VMs com perfis de hardware diferentes recebem edições diferentes pelo mesmo instalador.
- **CA2 (R2, R4).** O instalador exibe a pergunta de uso e grava o perfil no inventário. O servidor público não consegue alterar o perfil no instalador.
- **CA3 (R3, R5).** Duas instalações do mesmo perfil, uma por pergunta e outra por pré-cadastro, produzem o mesmo hash de configuração.
- **CA4 (R6).** Trocar o perfil depois da instalação funciona sem reinstalar. O evento aparece na auditoria com quem, quando, de qual perfil para qual.
- **CA5 (R7).** O manifesto é especificado (campos, assinatura, versionamento). Um manifesto adulterado é recusado.
- **CA6 (R8, R9).** O ingresso usa credencial temporária. Token vazado, DHCP falso e série duplicada têm teste. Um token usado duas vezes é recusado. Varredura da ISO e do manifesto não encontra segredo.
- **CA7 (R10).** O primeiro boot de uma máquina selada conclui ingresso, certificados e políticas por credencial temporária.
- **CA8 (R11).** Instalação sem interação concluída por pendrive e por PXE, com e sem rede, em VM.
- **CA9 (R12).** Instalação offline conclui só com a mídia ou com o servidor local, sem rota para a internet.
- **CA10 (R14).** Roteiro com leitor de tela conclui a instalação sem ajuda visual.
- **CA11 (R15).** Para cada regra de seleção, a tabela de limiares tem teste em VM com hardware simulado e em máquinas reais do laboratório. Sem OpenGL por hardware (llvmpipe), a edição sugerida é a Lite.
- **CA13 (R16).** O uso "escola ou laboratório" gera manifesto com `edicao: escolar`. A VM instalada resolve DNS pelo filtro restrito.
- **CA14 (R17).** Os perfis `engenharia-cad` (GPU dedicada) e `desenvolvimento` (GPU integrada) geram `edicao: workstation` com 16 GB e a GPU exigida, sem aviso. Com 8 GB, com GPU integrada ou não reconhecida no CAD, ou sem GPU, geram `edicao: comum` com o aviso correspondente. Teste: `estacao/instalador/decisao/testes/test_workstation.py`; exemplo em `decisao/exemplos/manifesto-workstation.json`. O firstboot aplica a Workstation com o perfil (`firstboot/testes/test_firstboot.py`).
- **CA15 (R18).** Teste estático em `estacao/politicas/testes/validar_estatico.py`: `--userns permitir` é recusado com Lite, Comum, Escolar e Workstation de outro perfil, e aceito só com Workstation e `desenvolvimento`. A mutação `userns-permitir-fora-da-workstation` (`ferramentas/avaliacao/mutacao/baterias.json`) morre.
- **CA12 (R13).** O reset conclui sem perder a configuração do tenant e sem exigir senha de administrador na mídia.

## 5. Fora de escopo

- Contrato de login e identidade: `identidade/servidor-de-identidade` é o dono. O ingresso na estação segue `identidade/identidade-na-estacao`.
- Conteúdo e esquema do repositório do tenant: `gestao/configuracao-como-codigo`.
- O que cada perfil instala em detalhe (escola, saúde): `setores/perfil-escola`, `setores/perfil-saude-e-assistencia`.
- Definição de desktop e piso da edição: `estacao/edicoes-e-ambiente-grafico`.
- Linha de hardware certificada e política de obsolescência: `hardware/hardware-e-obsolescencia`.
- Imagem de servidor.

## 6. Dependências

- Specs: `estacao/base-e-build` (a base escolhe o motor de instalação), `estacao/edicoes-e-ambiente-grafico`, `gestao/configuracao-como-codigo` (tenant), `gestao/beta-control-uem` (troca de perfil e enrolamento), `identidade/servidor-de-identidade` e `identidade/identidade-na-estacao` (ingresso), `gestao/inventario-auditoria-lgpd` (coleta de série), `hardware/hardware-e-obsolescencia`.
- ADRs: `docs/adr/estacao/instalador-pergunta-o-uso.md`, `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/estacao/base-da-distro.md` (proposto), `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)), `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/identidade/identidade-multiprovedor-keycloak.md`, `docs/adr/produto/desenvolver-o-minimo.md`.

## 7. Perguntas em aberto

- Qual motor de instalação? Calamares, instalador nativo da base com perfil gerado, ou interface fina sobre `bootc install`. Depende da base (#22, P1).
- O manifesto assinado é o contrato central? A sugestão é sim (#10, P1). O dono não respondeu.
- Qual o piloto técnico da #10: pendrive e PXE em um órgão, com uma máquina OEM (sugestão #10, P2)? A homologação Alpha em ondas por toda a prefeitura é decisão do dono e está em `estacao/base-e-build`. Falta definir quando o piloto técnico acontece em relação à primeira onda.
- Qual é o piso da Escolar e quem a escolhe quando o hardware pede a Lite? A regra de R1 escolhe Lite ou Comum pelo hardware, e a Escolar é escolhida pelo uso.
- A máquina vendida chega selada e genérica (sugestão) ou instalada para o órgão (#22, P3)?
- Quem pode forçar uma edição diferente da sugerida: técnico com token de perfil técnico e justificativa (sugestão, #22, P4)?
- Como o token é emitido, validado e revogado, e quem o emite no órgão? (#22, pergunta 4)
- O inventário por série fica na Beta, no órgão ou em ambos? (#22, pergunta 5)
- Qual é o limiar exato de "CPU muito antiga" da R1? Sai do laboratório (`laboratorio/laboratorio-e-benchmarks`).
