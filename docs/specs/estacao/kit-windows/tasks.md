# Tarefas — estacao/kit-windows

## Fase 0: prova de conceito em VM

- [ ] T1 [humano] Montar a bancada: VM Windows 11 (UEFI, TPM virtual, 4 GB), VM Windows 10, VM Windows 7 SP1, VM Windows XP SP3 (mídia e licenças da prefeitura), e um DC AD e um UCS de teste. Resultado: seis VMs com instantâneo limpo.
- [ ] T2 [humano] Gerar um blob com `djoin /provision` no AD e outro com `net offlinejoin provision` no UCS. Resultado: os dois blobs aceitos por `Provisioning/AccountData` em instalação do Windows 11. Se o `djoin` contra o UCS falhar, registrar e usar só `net offlinejoin`.
- [ ] T3 [humano] Abrir cada arquivo de `estacao/windows/respostas/` no Windows SIM (ADK para 10 e 11, WAIK/AIK para 7) e validar contra o catálogo da imagem. Resultado: lista de avisos corrigidos e arquivos regerados.
- [ ] T4 [humano] Instalar o Windows 11 pela mídia com o `Autounattend.xml` renderizado. Resultado: instalação sem pergunta, ingresso no domínio, tarefa `EstacaoBeta\PosInstalacao` criada (CA12).
- [ ] T5 [humano] Repetir o T4 no Windows 10 (e confirmar o fuso `E. South America Standard Time` e o layout ABNT2). Resultado: mesmo comportamento.
- [ ] T6 [humano] Aplicar `gpo/aplicar-local.ps1` com `LGPO.exe` baixado do Security Compliance Toolkit e comparar com o baseline da Microsoft no Policy Analyzer. Resultado: relatório de diferenças e confirmação dos argumentos `/t`, `/s` e `/b`.
- [ ] T7 [humano] Importar o backup de GPO no AD (`gpo/ad-importar.ps1`) e carregar o mesmo texto no UCS (`gpo/samba/importar-gpo.sh`). Resultado: GPO visível no RSAT, `gpresult` mostra as políticas na VM (CA8).
- [ ] T8 [humano] Confirmar a licença e os termos do Security Compliance Toolkit, dos templates ADMX do Chrome e do ADMX do Edge quanto a redistribuição. Resultado: parecer do jurídico; enquanto não houver, nada disso entra no repositório.

## Fase 1: nível completo (Windows 10 e 11)

- [ ] T9 Trocar `gpo/chromium/politicas-minimas.json` pela leitura de `estacao/politicas/chromium/` quando `estacao/navegador-gerenciado` entregar o diretório, e regerar `chromium.txt`. Resultado: o teste `chromium.txt igual ao gerado` passa com a fonte nova.
- [ ] T10 Gerar as políticas do navegador também para `SOFTWARE\Policies\Microsoft\Edge` e `SOFTWARE\Policies\Google\Chrome` e conferir, política a política, os nomes aceitos por cada navegador. Resultado: tabela de nomes que diferem, e um `edge.txt` ou nota de equivalência.
- [ ] T11 [humano] Testar o `aplicar-isolado.cmd` e os `.reg` no Windows 7 e no XP, inclusive o fuso `065` do XP e os nomes do `winnt.sif`. Resultado: instalação sem pergunta e registro de saída gravado (CA10).
- [ ] T12 [humano] Decidir, com o dono, o navegador do Windows 10 e 11 (Edge, Chrome ou Chromium) e a política para o Windows 10 depois de outubro de 2025 (#62). Resultado: comentário "Decisão do dono" na #62.
- [ ] T13 Escrever o `catalogo.json` do tenant de exemplo (`config/tenants/exemplo-betim`), com BETA Agente, ArtCraft, navegador e fontes métricas, quando os pacotes existirem. Resultado: catálogo validado por `ConvertFrom-BetaCatalogo` sem erro.
- [ ] T14 Avaliar o WDAC (App Control for Business) no lugar do AppLocker para o bloqueio de instalação, e a edição mínima do Windows que cada um exige. Resultado: nota na spec e, se vantajoso, política em modo auditoria.
- [ ] T15 [humano] Rodar o AppLocker em auditoria por 30 dias numa secretaria piloto e revisar os eventos 8003 e 8004. Resultado: lista de exceções; só então trocar `AuditOnly` por `Enabled` (CA9).

## Fase 2: instalação do BETA Agente, ArtCraft e fontes

- [ ] T16 [humano] Com os pacotes publicados, preencher o catálogo com URL oficial e SHA-256 e rodar `Instalar-BetaPosInstalacao.ps1` duas vezes em VM. Resultado: segunda execução com `ja-instalado` em todos (CA11).
- [x] T17 Decidido em 17/12/2026 (D22): o Windows 7 e o XP não recebem o BETA Agente, só inventário passivo e isolamento. Resultado: `estacao/windows-7-e-xp-sem-agente`; `Get-BetaNivelSuporte` já os classifica como isolados.
- [ ] T18 Ler `HKLM\SOFTWARE\EstacaoBeta\Isolado` no inventário e alertar `DataSaida` vencida, em conjunto com `gestao/inventario-auditoria-lgpd`. Resultado: máquina isolada com data vencida aparece no relatório.

## Fase 3: nível isolado e operação

- [ ] T19 [humano] Definir com a TI a VLAN de isolamento e o bloqueio de saída no roteador para o 7 e o XP, e preencher `BETA_ADMIN_IP`. Resultado: teste de que a máquina isolada não alcança a internet e só o IP de administração alcança a porta 445.
- [ ] T20 [humano] Testar o `/srp` do `aplicar-isolado.cmd` com o sistema legado real de cada órgão. Resultado: lista de caminhos a liberar por sistema ou decisão de não usar o SRP naquela máquina.
- [ ] T21 Montar a lista de máquinas isoladas no repositório do tenant (justificativa e data de saída), com a validação de data obrigatória, em conjunto com `gestao/configuracao-como-codigo`. Resultado: CI reprova máquina isolada sem `ate`.
- [ ] T22 Ligar `make test-estacao` ao CI nas alterações de `estacao/windows/` e rodar `BETA_WIN_PWSH=1` num job com rede. Resultado: job verde no pull request.
- [ ] T23 Escrever a GPO do Defender (R21) no kit, para AD e Samba/UCS. Resultado: CA14. [humano] licença de Windows de teste para a conferência final.
- [x] T24 Estender ao modelo do Windows 10 (`autounattend-win10.xml`, `renderizar.py` e testes) a exigência de `JUSTIFICATIVA_ID` e `DATA_SAIDA` no futuro, como já vale para o 7 e o XP (R3). Resultado: CA2 verde para o Windows 10.
