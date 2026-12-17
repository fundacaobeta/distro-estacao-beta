# Tarefas — setores/perfil-escola

Legenda: `[humano]` exige pessoa (campo, hardware físico, aprovação, formação).

## Fase 0: medição e prova de conceito
- [ ] T1 Levantar o parque de uma ou duas escolas-piloto: modelo, RAM, GPU, link e energia. Resultado: tabela do parque. [humano]
- [ ] T2 Medir RAM, GPU e tempo de abertura dos 4 apps ArtCraft e de GeoGebra, Scratch e Thonny em 2 GB e 4 GB. Resultado: lista do que cabe na Lite e no modo leve.
- [ ] T3 PoC de cache local: espelho de pacotes e de imagens com uma estação consumindo dele, com a internet cortada. Resultado: instalação concluída e assinatura verificada.
- [ ] T4 PoC de atualização atômica com rollback e corte de energia. Resultado: 10 cortes consecutivos sem estado quebrado. Hardware físico: [humano].
- [ ] T5 Medir reimagem remota e atualização em banda baixa (valor da banda definido pelo parque do T1). Resultado: tempo medido.
- [ ] T6 Ler a PNED (Lei 14.533/2023) e extrair requisitos. Resultado: nota com os pontos que afetam o perfil.
- [ ] T6a Inventário dos dados que a estação Escolar gera sobre o aluno (registro DNS, eventos polkit, inventário, chamado, indicador de uso): o que é, onde fica, retenção e quem acessa. Resultado: tabela para o CA13.
- [ ] T6b Revisão jurídica (LGPD, Art. 14, e ECA) das perguntas em aberto sobre dados de crianças: base legal, consentimento, controlador e operador, retenção, pseudonimização e controle de tela do professor. Resultado: parecer. [humano]

## Fase 1: definição
- [ ] T7 Aprovar o foco em educação como porta de entrada e o modelo de link ruim. O login Google via Keycloak e a edição Escolar com DNS restrito já estão decididos pelo dono. [humano]
- [ ] T7a Propor a lista de categorias do DNS restrito da edição Escolar e o processo de exceção, com `servidores/dns-e-filtragem`. Resultado: lista aprovada. [humano]
- [ ] T7b Definir a edição Escolar com `estacao/edicoes-e-ambiente-grafico` e conferir com a ADR `estacao/edicoes-lite-comum-escolar`, que já substituiu a das duas edições. Resultado: definição consistente com a ADR.
- [ ] T8 Definir os 3 papéis e as políticas por papel. Resultado: arquivo declarativo no formato de `estacao/instalador-e-provisionamento`.
- [ ] T9 Conferir a licença e os critérios de entrada de cada app pedagógico, e decidir Veyon. Resultado: planilha com nível e licença.
- [ ] T10 Publicar requisitos mínimos de hardware e o modo leve. Resultado: tabela entregue a `hardware/hardware-e-obsolescencia`.
- [ ] T11 Escrever a lista de funções offline com teste associado. Resultado: `funcoes-offline.yaml`.
- [ ] T12 Escrever o guia de rede e energia para a escola. Resultado: guia de duas páginas aprovado. [humano]

## Fase 2: implementação
- [x] T13a Sessão descartável do aluno: home em tmpfs pelo `user-runtime-dir@` (`estacao/politicas/desktop/sessao-descartavel/`) e `instalar.sh --perfil`, com professor e secretaria iguais à Comum. Resultado: `testes/test_sessao_descartavel.sh` com 31 OK em contêiner com systemd (logout, duas sessões, reinício; professor persiste), `testes/validar_escolar.py` e 12 mutações mortas na bateria `escolar`.
- [ ] T13b Provar a sessão descartável com LightDM (Xfce) e SDDM (Plasma) em VM ou máquina, com conta local e com conta de rede (SSSD e Keycloak, grupo `beta-aluno` vindo do servidor). Resultado: login duplo gráfico sem rastro. [humano] para a máquina física.
- [x] T13c Entrada Escolar no pendrive universal sobre a Lite (mesmos arquivos), `/run/beta/edicao` no boot e edição no JSONL da bancada. Resultado: `lab/pendrive/testes/escolar.sh` com `grub-script-check` em contêiner Debian e 7 mutações mortas.
- [ ] T13d Boot real da entrada `debian-lite-escolar` em máquina x86 e conferência de `/run/beta/edicao` no JSONL. [humano]
- [ ] T13 Implementar a edição Escolar e o perfil Escola com seus papéis, com DNS restrito por padrão. Resultado: instalação limpa por papel com o conjunto esperado e o DNS bloqueando as categorias da lista.
- [ ] T14 CI: checar ausência de LibreOffice, associações de formato e conjunto de pacotes. Resultado: CI verde.
- [ ] T15 Login Google na estação via Keycloak (com `identidade/identidade-na-estacao`) e política do Chromium para web apps de Google Workspace for Education. Resultado: login com conta Google e Classroom no menu. Conta Google de teste: [humano].
- [ ] T16 Aplicar o filtro de DNS restrito e a proteção de menores, em conjunto com `servidores/dns-e-filtragem`. Resultado: teste de bloqueio na edição Escolar e liberação na Comum.
- [ ] T17 Cache por unidade, empacotado e documentado. Resultado: receita de implantação em mini-PC ou servidor de região. Escolha de máquina e responsável pela operação: [humano].
- [ ] T18 Janela de atualização noturna e rollback automático por política. Resultado: log de atualização por estação.
- [ ] T19 Testes de acessibilidade com Orca nos apps do perfil. Resultado: status por app documentado. Teste com usuário: [humano].

## Fase 3: piloto
- [ ] T20 Plano mínimo de formação do professor e material. Resultado: roteiro e material. Aplicação: [humano].
- [ ] T21 Piloto em uma escola com indicador de horas de laboratório. Resultado: relatório de uso e chamados. [humano]
- [ ] T22 Revisar o perfil com base no piloto e abrir issues upstream para falhas dos apps ArtCraft. Resultado: lista priorizada. Publicação só com aprovação do dono. [humano]
