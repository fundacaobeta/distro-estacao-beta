# Spec setores/perfil-escola — Edição Escolar e perfil de uso para escolas e secretarias de educação, com operação em link ruim

## 1. Contexto
Escola é o maior número de pontos do setor público e a maior assimetria técnica (#28). Segundo o TIC Educação 2022 (Cetic.br), só 29% das escolas municipais têm conexão principal de 51 Mbps ou mais, em 55% o sinal não chega às salas distantes e em 50% a rede não suporta muitos acessos. A issue #30 trata de conectividade ruim, operação offline e energia instável. As issues #28 e #30 **não têm comentário "Decisão do dono"**. As sugestões nelas ficam como premissas de trabalho e aparecem em "Perguntas em aberto". O escritório da escola é ArtCraft, sem LibreOffice (`docs/adr/aplicativos/escritorio-somente-artcraft.md`), o que revoga a linha de #8 que o listava como padrão do perfil.

Decisões novas do dono (aplicadas aqui): (1) haverá uma **edição Escolar**, além da Lite e da Comum, com **filtro de DNS mais restrito por padrão** (aprovado); (2) entrar com conta Google na estação é suportado via Keycloak.

## 2. Objetivo
Definir a **edição Escolar** e o **perfil de uso Escola** (configuração escolhida no instalador), com três papéis de estação (aluno, professor, secretaria), requisitos de hardware e modo leve, e um modo de operação para unidades com link ruim, com cache local e atualização resistente a queda de energia.

## 3. Requisitos
- **R1.** Existe a **edição Escolar**, terceira edição além da Lite e da Comum, definida como rótulo de política mais perfil sobre o ambiente gráfico da Comum ou da Lite, sem imagem própria (D33, `estacao/edicoes-lite-comum-escolar`). No catálogo do núcleo, os três papéis são os perfis `escola` (aluno), `escola-professor` e `escola-secretaria` de `config/nucleo/perfis.yaml`; papel e perfil são o mesmo conceito aqui. Esta spec define o que a torna Escolar (filtro de DNS, papéis, apps e modo de operação). A definição do conjunto de edições e do ambiente gráfico é de `estacao/edicoes-e-ambiente-grafico`. O perfil de uso Escola é configuração que o instalador oferece na pergunta "para que será usada", e o contrato do perfil pertence a `estacao/instalador-e-provisionamento`. Esta spec fornece o conteúdo.
- **R2.** Existem três papéis: **aluno** (sessão restrita e limpa a cada login), **professor** e **secretaria da escola** (sistemas de gestão escolar e Educacenso).
- **R3.** O escritório de todos os papéis usa WordCraft, GridCraft, DeckCraft e PdfCraft. Aplicativos leves de ArtCraft e de GPU adequada seguem a regra de `aplicativos/beta-apps-artcraft`. PhotoCraft e VectorCraft só em máquina com GPU adequada.
- **R4.** O catálogo pedagógico traz, por papel: GeoGebra, Scilab e Octave, Stellarium, Scratch (offline), Thonny, Arduino IDE, Krita, Kdenlive, Audacity, Inkscape e Orca. Controle do professor (Veyon ou similar) é avaliado antes de entrar. Cada item passa pelos critérios de entrada do catálogo (licença livre, sem telemetria, sem conta obrigatória, pt-BR, acessibilidade).
- **R5.** O papel aluno bloqueia instalação, mídia removível não autorizada e dados locais persistentes. Na edição Escolar, o **filtro de DNS é mais restrito por padrão** (decisão aprovada do dono) **só para a rede e os perfis de alunos**; professores usam o filtro padrão (D24, `servidores/dns-e-filtragem`), com lista de categorias bloqueadas definida em `servidores/dns-e-filtragem`. A TI da secretaria pode relaxar categorias por política, com registro.
- **R6.** A edição Escolar roda na base comum da Beta e funciona em máquina antiga com **modo leve**, com requisito mínimo de hardware publicado. O que não cabe na Lite fica marcado.
- **R7.** Acessibilidade: Orca, ampliação e alto contraste vêm disponíveis. O status real do Orca nos apps ArtCraft é declarado, sem afirmar suporte que não foi testado.
- **R8.** Convivência com Google Workspace for Education e Chromebooks: acesso por navegador, por política gerenciada do Chromium, e **login com conta Google na estação suportado via Keycloak** (broker de identidade). O contrato de identidade pertence a `identidade/servidor-de-identidade`. A Beta não substitui a plataforma da escola.
- **R9.** Operação em link ruim: cada unidade pode ter **cache local** de pacotes e imagens (espelho por escola ou por região). A estação baixa atualizações do cache, não da internet, quando ele existe.
- **R10.** Atualização atômica com **rollback automático** e janela fora do expediente. A queda de energia no meio da atualização não deixa a estação inoperante.
- **R11.** A lista de funções que funcionam **sem internet** é publicada: login com credencial em cache, documentos locais, impressão e apps instalados. O que depende de rede é declarado.
- **R12.** O agente de gestão tolera perda de conexão e retoma sem corromper o estado. Filas de envio se esvaziam quando o link volta.
- **R13.** A gestão de frota para escolas sem TI usa inventário, atualização remota, reimagem remota e abertura de chamado, via `gestao/beta-control-uem`.
- **R14.** O guia de requisitos de rede e energia para a escola é publicado. Nobreak ou estabilizador é recomendado para estações comuns. Serviço de Wi-Fi e cabeamento fica fora (guia só).
- **R15.** Há plano mínimo de formação do professor e indicador de uso (horas de laboratório) para o piloto.

## 4. Critérios de aceite
- **CA1 (R1, R2):** o instalador oferece a edição Escolar (rótulo de política, sem imagem própria) e o perfil Escola com os 3 papéis, e uma instalação limpa de cada papel entrega o conjunto de apps esperado.
- **CA2 (R3):** em imagem do perfil Escola, `libreoffice*` não aparece na lista de pacotes e os 4 apps ArtCraft de escritório estão instalados e associados aos formatos.
- **CA3 (R4):** cada app do catálogo pedagógico tem nível, licença e resultado dos critérios de entrada registrados.
- **CA4 (R5):** o papel aluno não instala pacote, não monta mídia removível não autorizada, e não guarda dado de sessão entre logins (teste de login duplo). Numa instalação nova da edição Escolar, as categorias da lista restrita de DNS resolvem como bloqueadas sem configuração adicional, e a edição Comum não as bloqueia.
- **CA5 (R6):** os requisitos mínimos de RAM e GPU estão publicados e confirmados por medição em máquina de 4 GB e de 2 GB, com a lista de apps que não rodam na Lite.
- **CA6 (R7):** o status do Orca está documentado por app. A situação conhecida é wordcraft#10429 aberta (sem eco de digitação).
- **CA7 (R8):** um usuário entra na estação com conta Google via Keycloak, a conta Google da escola abre no Chromium e o web app do Classroom aparece no menu por política.
- **CA8 (R9, R11):** com o link cortado, a estação instala um pacote a partir do cache local, e todas as funções listadas em R11 funcionam.
- **CA9 (R10):** cortar a energia durante uma atualização, 10 vezes seguidas, deixa a estação iniciando na versão anterior ou na nova, nunca em estado quebrado.
- **CA10 (R12):** derrubar a rede por 30 minutos no meio de uma sincronização e restaurá-la termina o envio sem corrupção nem duplicidade.
- **CA11 (R13):** uma reimagem remota de estação de teste termina por rede lenta (valor de banda a medir na PoC), com o resultado registrado.
- **CA12 (R14, R15):** o guia de rede e energia e o plano de formação existem e foram aprovados por uma pessoa.

## 5. Fora de escopo
- Wi-Fi e cabeamento como serviço (guia só). Via parceiro, depois.
- Plataforma de ensino ou conteúdo pedagógico próprios.
- Substituir Chromebooks ou Google Workspace for Education.
- Compra de equipamento e programas do MEC ou FNDE.
- Definir o conjunto geral de edições e o ambiente gráfico (`estacao/edicoes-e-ambiente-grafico`), e o contrato de perfil (`estacao/instalador-e-provisionamento`).
- Servidor de identidade e contas de menores (`identidade/servidor-de-identidade`), exceto os requisitos listados.

## 6. Dependências
- ADRs: `docs/adr/estacao/instalador-pergunta-o-uso.md`, `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/identidade/identidade-multiprovedor-keycloak.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/imutavel-preferido.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/custo-zero-de-licenca.md`.
- Specs: `estacao/instalador-e-provisionamento` (dona do contrato de perfil), `estacao/edicoes-e-ambiente-grafico`, `estacao/base-e-build`, `estacao/politicas-da-estacao`, `estacao/travas-shadow-ti`, `aplicativos/beta-apps-artcraft`, `aplicativos/compatibilidade-windows`, `gestao/beta-control-uem`, `gestao/inventario-auditoria-lgpd`, `servidores/dns-e-filtragem`, `identidade/servidor-de-identidade`, `hardware/hardware-e-obsolescencia`, `laboratorio/laboratorio-e-benchmarks`.

## 7. Perguntas em aberto
- **Foco inicial em educação como porta de entrada** (#28, P1). Sugestão: sim, junto com cultura e arte. Sem decisão registrada.
- **Convivência com Chromebook e Google Workspace** (#28, P2): o login Google via Keycloak está decidido. Falta decidir o alcance (só conviver por navegador, ou também gerenciar o Chromebook).
- **Quem forma o professor** (#28, P3). Sugestão: a secretaria de educação, com material da Fundação.
- **Modelo para links ruins** (#30, P1). Sugestão: cache ou servidor local por unidade, com estação autônoma nas funções críticas.
- **Serviço de rede no escopo** (#30, P2). Sugestão: só requisitos e guia no piloto.
- **Nobreak no hardware homologado** (#30, P3). Sugestão: exigir para servidores e estações de saúde, recomendar no resto.
- **PNED (Lei 14.533/2023)** não foi lida em detalhe e precisa ser lida antes dos requisitos finais (#28).
- **Quem opera o servidor local da unidade** (#30).
- **Lista exata de categorias do DNS restrito** e quem pode relaxá-las. O princípio está aprovado; a lista não.
- A ADR `estacao/edicoes-lite-comum-escolar` já substituiu a das duas edições e fixa as três (Lite, Comum, Escolar).
- **Orca nos apps ArtCraft** e leitura do PDF não foram testados com usuário (#8).
