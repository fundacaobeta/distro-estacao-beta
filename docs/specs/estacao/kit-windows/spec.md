# Spec estacao/kit-windows — Kit de instalação e configuração Windows (XP, 7, 10 e 11)

## 1. Contexto

O dono decidiu que a Estação também terá instalador para Windows XP, 7, 10 e 11, com a configuração de GPO, para as máquinas que continuarão em Windows (#62, derivada da #37). A ADR `docs/adr/estacao/kit-windows-convivencia.md` fixa que o kit é só configuração, aplicada à mídia e às licenças da prefeitura, e `docs/adr/estacao/kit-windows-niveis-por-versao.md` aceita (por delegação) os níveis: 10 e 11 completos, 7 e XP isolados. O Chromium atual não roda no XP nem no 7 (o Chrome 109 é a última versão que roda no 7, segundo o suporte do Google), e o Rust não suporta o XP e só tem o target `x86_64-win7-windows-msvc` em tier 3 para o 7. O Windows 10 também saiu de suporte da Microsoft em outubro de 2025 (data listada na tabela de suporte do Chrome Enterprise), e o prazo de saída dele está em `docs/adr/estacao/prazo-de-saida-do-windows-10.md`.

## 2. Objetivo

Entregar, como código versionado em `estacao/windows/`, os arquivos de resposta de instalação desatendida, as políticas de grupo em texto, os scripts de pós-instalação e os testes que permitem instalar e endurecer uma máquina Windows da prefeitura sem trabalho manual, no nível de suporte que a ADR define para cada versão.

## 3. Requisitos

### Níveis
- **R1. Nível completo (Windows 10 e 11).** Instalação desatendida, ingresso no domínio, GPO, BETA Agente, navegador gerenciado, ArtCraft e fontes. A função `Get-BetaNivelSuporte` classifica a versão do sistema: build 22000 ou maior é Windows 11, build 10240 ou maior e abaixo de 22000 é Windows 10. O Windows 10 não tem ESU pago: cada máquina recebe um prazo de saída (Estação Beta, ou Windows 11 se o hardware permitir e o órgão já tiver a licença), registrado no inventário com justificativa (`estacao/prazo-de-saida-do-windows-10`). Até a saída, fica com o kit e isolamento de rede.
- **R2. Nível isolado (Windows 7 e XP).** Só para máquina que não pode sair do sistema, em VLAN própria e sem internet. O kit entrega apenas instalação desatendida e endurecimento local. Não entrega navegador, ArtCraft nem BETA Agente, no XP nem no 7. Esses sistemas ficam só com inventário passivo e isolamento de rede (`estacao/windows-7-e-xp-sem-agente`, D22).
- **R3. Registro de saída.** Todo arquivo de resposta do nível isolado (7 e XP) e do Windows 10 exige `JUSTIFICATIVA_ID` e `DATA_SAIDA` (AAAA-MM-DD, no futuro). O endurecimento grava os dois valores em `HKLM\SOFTWARE\EstacaoBeta\Isolado` para o inventário.
- **R4. Só configuração.** O repositório não contém mídia, imagem, chave de produto, binário nem ferramenta da Microsoft. Os binários entram por catálogo de URL https e SHA-256.

### Instalação desatendida
- **R5. Windows 11 e 10.** Cada um tem um `autounattend` com os passes `windowsPE` (idioma pt-BR, disco GPT/UEFI, imagem por nome), `specialize` (nome, fuso, ingresso no domínio e registro do pós-instalação) e `oobeSystem` (pula EULA, contas online e rede sem fio).
- **R6. Ingresso sem credencial no arquivo.** O ingresso usa o elemento `Provisioning/AccountData` (blob de `djoin /provision` ou `net offlinejoin provision` do Samba 4.15 ou mais novo), válido só para a máquina nomeada. O arquivo não contém `Credentials`, senha de administrador, conta local nem chave de produto.
- **R7. Sem contorno de requisitos.** O arquivo do Windows 11 não contorna TPM, Secure Boot nem RAM. O contorno aparece só como comentário desligado, sujeito a exceção por escrito do dono.
- **R8. Windows 7 e XP.** `unattend-win7.xml` e `winnt-xp.sif` seguem o formato de cada sistema, trazem o aviso de nível isolado e recebem a senha local única por variável.
- **R9. Variáveis e segredos.** Todo valor variável é `@@NOME@@`. Um renderizador preenche as variáveis, recusa variável sem valor, escapa o XML, grava com modo 0600 e recusa gravar dentro de um repositório git. Segredos entram por ambiente ou arquivo fora do repositório.

### GPO como código
- **R10. Formato.** As políticas ficam em LGPO text (`.txt`), modelo de segurança `.inf`, AppLocker `.xml` e `.reg` (nível isolado), todos texto e revisáveis por diff.
- **R11. Cobertura.** Há política para: Chromium gerenciado, bloqueio de instalação por usuário (AppLocker), armazenamento USB, telemetria Microsoft mínima, firewall nos três perfis, SMBv1 desligado e contas locais.
- **R12. Chromium sem duplicar.** A política do navegador é gerada a partir de um JSON de políticas gerenciadas, o mesmo formato que `estacao/navegador-gerenciado` produz para Linux, com chave de registro configurável (`Chromium`, `Google\Chrome` ou `Microsoft\Edge`). O arquivo `chromium.txt` versionado é idêntico à saída do gerador.
- **R13. AppLocker em auditoria primeiro.** A política de AppLocker entregue tem todas as coleções em `AuditOnly`. Passar para `Enabled` é decisão humana depois de 30 dias de auditoria.
- **R14. Dois destinos.** O mesmo texto serve ao AD (backup de GPO importado com `Import-GPO`) e ao Samba/UCS (JSON de `samba-tool gpo load`).
- **R15. Nível isolado.** O endurecimento do 7 e do XP não usa PowerShell nem GPO: `aplicar-isolado.cmd` e `.reg` desligam execução automática, armazenamento USB, área de trabalho remota e hash LM, ligam o firewall e, no 7, desligam o SMBv1. No XP o SMBv1 não pode ser desligado (o sistema só fala SMBv1); a mitigação é o firewall com a porta 445 aberta só para um IP de administração. As Diretivas de Restrição de Software (SRP) ficam atrás da opção `/srp`, porque não têm modo auditoria.

### Antivírus
- **R21. Defender por GPO.** O kit entrega a GPO do Microsoft Defender Antivirus (Windows 10 e 11): proteção em tempo real, varredura de mídia removível, atualização de assinaturas e bloqueio do desligamento pelo usuário. O Defender vem na licença do Windows que o órgão já tem. ClamWin e Defender for Endpoint não entram. Decisão D36, ver `seguranca/defesa-contra-malware` (R9) e `seguranca/antivirus-nos-pontos-de-passagem`.

### Pós-instalação
- **R16. Idempotente.** `Instalar-BetaPosInstalacao.ps1` pode rodar quantas vezes for preciso: pacote já instalado na versão mínima não é reinstalado, e arquivo já baixado com hash correto não é baixado de novo.
- **R17. Integridade.** O catálogo exige URL https e SHA-256 de 64 hexadecimais. Hash de exemplo (só zeros), host `.invalid` e URL http são recusados. O arquivo com hash errado é apagado.
- **R18. Simulação.** O script aceita `-WhatIf` e grava log em arquivo.
- **R19. Caminhos configuráveis.** Nenhum caminho de máquina fixo em script de teste. Os caminhos do pós-instalação são parâmetros, com padrão sob `%ProgramData%`.

### Qualidade
- **R20. Testes sem Windows.** `make test-estacao` valida, sem rede e sem Docker, o XML, o `.sif`, o `.inf`, o `.reg`, o LGPO text, o renderizador, o conversor e a ausência de mídia e segredos. A checagem de sintaxe e de PSScriptAnalyzer dos `.ps1` roda em contêiner PowerShell com `BETA_WIN_PWSH=1`.

## 4. Critérios de aceite

- **CA1 (R1, R2).** Os testes confirmam `Get-BetaNivelSuporte` para as versões 10.0.22631 (Windows 11 completo), 10.0.19045 (Windows 10 completo), 6.1.7601 (Windows 7 isolado), 5.1.2600 (XP isolado, sem agente) e 6.3.9600 (não suportado).
- **CA2 (R3).** `renderizar.py` falha para o modelo do Windows 7 ou do Windows 10 sem `JUSTIFICATIVA_ID`, sem `DATA_SAIDA` ou com data igual ou anterior a hoje. `aplicar-isolado.cmd` sem os três argumentos devolve código 2. O modelo do Windows 11 não exige os dois campos.
- **CA3 (R4).** Nenhum arquivo em `estacao/windows/` tem extensão `.iso`, `.wim`, `.esd`, `.exe`, `.msi`, `.cab`, `.dll`, `.zip`, `.vhd(x)` ou `.pol`, nem mais de 200 KiB, nem sequência no formato de chave de produto (`XXXXX-XXXXX-XXXXX-XXXXX-XXXXX`).
- **CA4 (R5).** Os dois `autounattend` são XML bem-formado no espaço de nomes `urn:schemas-microsoft-com:unattend`, com os três passes e os componentes `Microsoft-Windows-Setup`, `International-Core-WinPE`, `UnattendedJoin` e `Shell-Setup`, e com `HideEULAPage`, `HideOnlineAccountScreens` e `HideWirelessSetupInOOBE` verdadeiros.
- **CA5 (R6, R7).** Nos dois `autounattend`: zero elementos `Credentials`, `Password`, `UserAccounts` e `ProductKey`; `AccountData` igual a `@@BLOB_INGRESSO@@`; a palavra `LabConfig` só aparece no arquivo do Windows 11 e só dentro de comentário.
- **CA6 (R8, R9).** `unattend-win7.xml` e `winnt-xp.sif` têm "NIVEL ISOLADO" no cabeçalho. O `.sif` lê como INI com as seções `Data`, `Unattended`, `GuiUnattended`, `UserData`, `Identification`, `Networking` e `GuiRunOnce`. O renderizador, com senha contendo `&` e `<`, gera XML bem-formado, recusa variável faltando ou vazia e recusa saída dentro de repositório git.
- **CA7 (R10, R11).** Todos os `.txt` de `gpo/lgpo/` são LGPO text válido, e os valores abaixo estão presentes: `SMB1=0`, `mrxsmb10\Start=4`, `RemovableStorageDevices\Deny_All=1`, `AllowTelemetry=0`, `EnableFirewall=1` e `DefaultInboundAction=1` nos três perfis, `DnsOverHttpsMode=off` e `ExtensionInstallBlocklist` com `*`. O modelo `contas-locais.inf` define convidado desligado, senha mínima de 12 caracteres e `LmCompatibilityLevel=4,5`.
- **CA8 (R12, R14).** `chromium.txt` é byte a byte igual à saída de `lgpo.py chromium-json` sobre `politicas-minimas.json`. O JSON do Samba tem as cinco chaves `keyname`, `valuename`, `class`, `type` e `data` em cada item. Em VM, o `samba-tool gpo load` aceita o JSON e a GPO aparece no RSAT (**[humano]**).
- **CA9 (R13).** Toda `RuleCollection` de `applocker/auditoria.xml` tem `EnforcementMode="AuditOnly"`, e os `Id` das regras são GUIDs únicos. Em VM Windows 10 ou 11 Enterprise, `Set-AppLockerPolicy` aceita o arquivo e executar um `.exe` em `%USERPROFILE%` gera o evento 8003 e não bloqueia (**[humano]**).
- **CA10 (R15).** Os `.reg` começam com `Windows Registry Editor Version 5.00`, só usam `HKEY_LOCAL_MACHINE` e têm valores `hex(2)` terminados em dois bytes nulos. `isolado-win7.reg` define `SMB1=0`. O ramo do XP em `aplicar-isolado.cmd` não importa esse arquivo. Em VM, o Windows 7 e o XP aplicam o `.cmd` sem erro, e o XP não aceita conexão na porta 445 de IP diferente de `BETA_ADMIN_IP` (**[humano]**).
- **CA11 (R16 a R19).** Em contêiner PowerShell (imagem `mcr.microsoft.com/powershell:lts-ubuntu-22.04`), os cinco `.ps1`/`.psm1` passam na análise de sintaxe e no PSScriptAnalyzer sem erro nem aviso, e os 23 testes de `Testar-Funcoes.ps1` passam: catálogo com URL http, hash curto, hash zerado, host `.invalid`, tipo inválido, id repetido e lista vazia é recusado; versão antiga é reinstalada e versão atual é pulada; SHA-256 de `abc` confere. Em VM Windows 11, duas execuções seguidas do script resultam em `ja-instalado` para todos os pacotes na segunda (**[humano]**).
- **CA12 (R1, R5, R6).** Em VM Windows 11 e Windows 10, a instalação pela mídia com o `autounattend` renderizado termina sem tela de pergunta, entra no domínio (AD e Samba/UCS) e a tarefa `EstacaoBeta\PosInstalacao` conclui e se remove (**[humano]**).
- **CA14 (R21).** A GPO do Defender é aplicada e `Get-MpPreference` confere cada opção em VM Windows 11 e Windows 10 (**[humano]**, licença de teste). Sem VM, os testes conferem o texto da política gerada.
- **CA13 (R20).** `make test-estacao` termina com código 0 em menos de 30 segundos, sem rede.

## 5. Fora de escopo

- Distribuir mídia, imagem, chave, ou redistribuir as ferramentas da Microsoft (LGPO, Security Compliance Toolkit) ou os templates ADMX.
- Navegador moderno, ArtCraft e Rust no Windows XP; navegador moderno no Windows 7.
- Intune, Autopilot e Entra ID (a identidade é de `identidade/servidor-de-identidade`).
- Contrato de repositório do tenant e esquema de exceções: `gestao/configuracao-como-codigo`.
- Empacotar o BETA Agente e o ArtCraft para Windows: `gestao/beta-control-uem` e `aplicativos/beta-apps-artcraft`.
- Política de Chromium em si (quais políticas): `estacao/navegador-gerenciado`.
- Baseline CIS (pago para uso comercial; a Microsoft entrega baselines gratuitas, ver plano).

## 6. Dependências

- **Specs:** `estacao/navegador-gerenciado` (JSON de políticas em `estacao/politicas/chromium/`, só referência de caminho), `estacao/travas-shadow-ti` (travas equivalentes no Linux), `estacao/politicas-da-estacao`, `estacao/instalador-e-provisionamento` (perfil de uso), `identidade/servidor-de-identidade` (domínio AD ou UCS), `gestao/beta-control-uem` (BETA Agente e inventário), `gestao/configuracao-como-codigo` (tenant), `aplicativos/beta-apps-artcraft` (build Windows), `aplicativos/compatibilidade-windows` (escada e degrau 4, convivência), `aplicativos/certificados-e-assinatura` (token no Windows).
- **ADRs:** `docs/adr/estacao/kit-windows-convivencia.md`, `docs/adr/estacao/kit-windows-niveis-por-versao.md`, `docs/adr/aplicativos/compatibilidade-windows-wine.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/gestao/beta-control-uem-multiplataforma.md`, `docs/adr/gestao/agente-beta-em-rust.md`, `docs/adr/identidade/servidor-de-dominio-ucs.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/desenvolver-o-minimo.md`.

## 7. Perguntas em aberto

- **#62, P1.** Decidida em 17/12/2026 (D22, delegada): XP e 7 ficam sem BETA Agente, só com inventário passivo e isolamento.
- **#62, P2.** As GPOs ficam no AD da prefeitura, no UCS ou nos dois? O kit serve aos dois, mas o teste de ingresso com `djoin /provision` contra o UCS (Samba) ainda não foi feito.
- **#62, P3.** Qual navegador no Windows 10 e 11? A pesquisa não encontrou build estável do Chromium com atualização automática publicada para Windows pelo projeto (a verificar com o projeto). O kit gera a política para as três chaves (`Chromium`, `Google\Chrome`, `Microsoft\Edge`). O Edge já vem no Windows e tem ADMX oficial; o Chrome tem MSI e ADMX gratuitos, mas não é software livre.
- **Windows 10.** Decidida em 17/12/2026 (D21, delegada): sem ESU pago, com prazo de saída por máquina (R1).
- **Nova, a registrar na #62.** Os termos do Security Compliance Toolkit (LGPO, baselines) e dos templates ADMX do Chrome permitem redistribuição? O kit não redistribui; só aponta para o download oficial. Revisão jurídica pendente.
