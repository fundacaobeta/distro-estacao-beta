# Spec setores/perfil-escola — Edição Escolar e perfil de uso para escolas e secretarias de educação, com operação em link ruim

## 1. Contexto
Escola é o maior número de pontos do setor público e a maior assimetria técnica (#28). Segundo o TIC Educação 2022 (Cetic.br), só 29% das escolas municipais têm conexão principal de 51 Mbps ou mais, em 55% o sinal não chega às salas distantes e em 50% a rede não suporta muitos acessos. A issue #30 trata de conectividade ruim, operação offline e energia instável. As issues #28 e #30 **não têm comentário "Decisão do dono"**. As sugestões nelas ficam como premissas de trabalho e aparecem em "Perguntas em aberto". O escritório da escola é ArtCraft, sem LibreOffice (`docs/adr/aplicativos/escritorio-somente-artcraft.md`), o que revoga a linha de #8 que o listava como padrão do perfil.

Decisões novas do dono (aplicadas aqui): (1) haverá uma **edição Escolar**, além da Lite e da Comum, com **filtro de DNS mais restrito por padrão** (aprovado); (2) entrar com conta Google na estação é suportado via Keycloak.

## 2. Objetivo
Definir a **edição Escolar** e o **perfil de uso Escola** (configuração escolhida no instalador), com três papéis de estação (aluno, professor, secretaria), requisitos de hardware e modo leve, e um modo de operação para unidades com link ruim, com cache local e atualização resistente a queda de energia.

## 3. Requisitos
- **R1.** Existe a **edição Escolar**, terceira edição além da Lite e da Comum, definida como rótulo de política mais perfil sobre o ambiente gráfico da Comum ou da Lite, sem imagem própria (D33, `estacao/edicoes-lite-comum-escolar`). No catálogo do núcleo, os três papéis são os perfis `escola` (aluno), `escola-professor` e `escola-secretaria` de `config/nucleo/perfis.yaml`; papel e perfil são o mesmo conceito aqui. Esta spec define o que a torna Escolar (filtro de DNS, papéis, apps e modo de operação). A definição do conjunto de edições e do ambiente gráfico é de `estacao/edicoes-e-ambiente-grafico`. O perfil de uso Escola é configuração que o instalador oferece na pergunta "para que será usada", e o contrato do perfil pertence a `estacao/instalador-e-provisionamento`. Esta spec fornece o conteúdo.
- **R2.** Existem três papéis: **aluno** (sessão restrita e limpa a cada login), **professor** e **secretaria da escola** (sistemas de gestão escolar e Educacenso). A sessão limpa do aluno é um home em RAM (tmpfs), que nasce de `/etc/skel` em cada sessão e some no logout da última sessão e em qualquer reinício. Ela vale para as contas do grupo `beta-aluno`, inclusive a de convidado de laboratório. Professor e secretaria têm home persistente. Numa estação de perfil `escola`, a restrição é da máquina: o professor que entra num computador do laboratório recebe as travas de aluno, mas o home dele continua persistente.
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
- **R16. Dados de crianças e adolescentes.** A estação do aluno não guarda dado pessoal entre sessões (R2), não envia telemetria com identificação do aluno, e o indicador de uso (R15) é agregado por escola. Tratamento de dado pessoal de aluno segue o melhor interesse da criança e do adolescente (LGPD, Art. 14, e ECA). A base legal, o consentimento dos responsáveis, a retenção de registro (DNS, polkit, chamado) e o papel de controlador e operador entre prefeitura, escola e Fundação são questões jurídicas listadas em "Perguntas em aberto" e não são decididos por esta spec.
- **R17. Pendrive de teste.** No pendrive universal da bancada (`laboratorio/pendrives-de-teste`), a Escolar é uma entrada a mais do menu sobre cada candidata Lite, com os mesmos arquivos e `beta.edicao=escolar beta.perfil=escola`. O tamanho do pendrive não muda, e a bancada registra a edição de cada execução.

## 4. Critérios de aceite
- **CA1 (R1, R2):** o instalador oferece a edição Escolar (rótulo de política, sem imagem própria) e o perfil Escola com os 3 papéis, e uma instalação limpa de cada papel entrega o conjunto de apps esperado.
- **CA2 (R3):** em imagem do perfil Escola, `libreoffice*` não aparece na lista de pacotes e os 4 apps ArtCraft de escritório estão instalados e associados aos formatos.
- **CA3 (R4):** cada app do catálogo pedagógico tem nível, licença e resultado dos critérios de entrada registrados.
- **CA4 (R5):** o papel aluno não instala pacote, não monta mídia removível não autorizada, e não guarda dado de sessão entre logins (teste de login duplo). Um arquivo criado na sessão do aluno some depois do logout e depois de reiniciar a máquina com a sessão aberta. O arquivo do professor persiste nos dois casos. Se o home em RAM não puder ser montado, a sessão do aluno não abre. Numa instalação nova da edição Escolar, as categorias da lista restrita de DNS resolvem como bloqueadas sem configuração adicional, e a edição Comum não as bloqueia.
- **CA5 (R6):** os requisitos mínimos de RAM e GPU estão publicados e confirmados por medição em máquina de 4 GB e de 2 GB, com a lista de apps que não rodam na Lite.
- **CA6 (R7):** o status do Orca está documentado por app. A situação conhecida é wordcraft#10429 aberta (sem eco de digitação).
- **CA7 (R8):** um usuário entra na estação com conta Google via Keycloak, a conta Google da escola abre no Chromium e o web app do Classroom aparece no menu por política.
- **CA8 (R9, R11):** com o link cortado, a estação instala um pacote a partir do cache local, e todas as funções listadas em R11 funcionam.
- **CA9 (R10):** cortar a energia durante uma atualização, 10 vezes seguidas, deixa a estação iniciando na versão anterior ou na nova, nunca em estado quebrado.
- **CA10 (R12):** derrubar a rede por 30 minutos no meio de uma sincronização e restaurá-la termina o envio sem corrupção nem duplicidade.
- **CA11 (R13):** uma reimagem remota de estação de teste termina por rede lenta (valor de banda a medir na PoC), com o resultado registrado.
- **CA12 (R14, R15):** o guia de rede e energia e o plano de formação existem e foram aprovados por uma pessoa.
- **CA13 (R16):** a lista de dados que a estação Escolar gera sobre o aluno (o que é, onde fica, por quanto tempo, quem vê) está escrita e foi revisada por pessoa com formação jurídica.
- **CA14 (R17):** o `grub.cfg` gerado com a Escolar passa no `grub-script-check`, a entrada Escolar usa o mesmo kernel e o mesmo initrd da Lite, o tamanho de `BETA-BOOT` é igual com e sem a entrada, e uma execução da bancada pela entrada Escolar registra `edicao=escolar`.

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
- A ADR `estacao/edicoes-lite-comum-escolar` já substituiu a das duas edições e fixa Lite, Comum e Escolar (a Workstation é a quarta edição, `estacao/quarta-edicao-workstation`).
- **Orca nos apps ArtCraft** e leitura do PDF não foram testados com usuário (#8).
- **Limite de tempo de sessão, modo prova e bloqueio de tela compartilhada.** Esta spec não pede nenhum dos três. A sugestão é não implementar antes do piloto: o modo prova seria uma lista de sites própria no Chromium por política do tenant, e o limite de tempo seria uma regra de `pam_time` ou do logind por grupo. Precisa de decisão do dono.
- **Impressão do aluno.** No laboratório, o USBGuard do aluno já não aceita impressora USB (classe 07). Falta decidir se o aluno imprime pela fila de rede da escola, com cota ou sem ela, e quem administra a fila.
- **Professor numa máquina de perfil `escola`.** Hoje ele recebe as travas de aluno, com home persistente. Falta decidir se a TI quer uma exceção por grupo (por exemplo, `beta-professor` ignora as regras de polkit da Escolar).
- **Dados de crianças (LGPD e ECA), questões jurídicas [humano]:**
  1. base legal para tratar dado de aluno na estação e no servidor de identidade (LGPD, Art. 14, e Art. 7 ou 11 conforme o dado) e se o consentimento de um dos pais ou do responsável é exigido em algum fluxo (por exemplo, login com conta Google via Keycloak);
  2. papel de cada parte (controlador, operador): prefeitura ou secretaria de educação, escola, Fundação Beta, e o Google no Workspace for Education;
  3. retenção e acesso aos registros que citam o aluno: consultas DNS do filtro restrito, eventos de negação do polkit (`beta-trava ... usuario=`), chamados e inventário;
  4. se os registros de DNS e de polkit da estação de aluno devem ser pseudonimizados na origem (sem nome de usuário), e por quanto tempo;
  5. se o controle do professor (Veyon, R4) pode ver a tela do aluno e com que aviso, à luz do ECA (Art. 17, direito ao respeito, que inclui a preservação da imagem) e da LGPD;
  6. como ficam os dados de alunos na reimagem remota e no descarte de máquina;
  7. leitura da PNED (Lei 14.533/2023) e de orientações da ANPD sobre tratamento de dados de crianças e adolescentes (não lidas).
