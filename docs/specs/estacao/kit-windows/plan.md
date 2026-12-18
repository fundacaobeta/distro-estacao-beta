# Plano — estacao/kit-windows

## 1. Arquitetura

```
repositório (estacao/windows/)                      máquinas da prefeitura
  respostas/  modelos de arquivo de resposta  --renderizar.py--> Autounattend.xml / winnt.sif (fora do git, modo 0600)
  gpo/lgpo/   LGPO text  --+--> aplicar-local.ps1 (LGPO.exe /t)  --> backup de GPO --Import-GPO--> AD
                           +--> lgpo.py samba-json --samba-tool gpo load--> Samba AD / UCS
  gpo/chromium/politicas-minimas.json --lgpo.py chromium-json--> gpo/lgpo/chromium.txt
  gpo/applocker/auditoria.xml  (AuditOnly)      gpo/seguranca/contas-locais.inf
  gpo/legado/  .reg + aplicar-isolado.cmd (Windows 7 e XP, sem GPO nem PowerShell)
  scripts/     BetaWin.psm1 + Instalar-BetaPosInstalacao.ps1 + catalogo (só URL e SHA-256)
```

Fluxo do nível completo: o técnico cria a conta de máquina e gera o blob (`djoin /provision` no Windows ou `net offlinejoin provision` no Samba), o renderizador preenche o modelo, o pendrive recebe `Autounattend.xml` e a pasta `$OEM$\$1\EstacaoBeta` (scripts e `catalogo.json`) ao lado da mídia da prefeitura. Na instalação, o passe `specialize` entra no domínio e registra a tarefa `EstacaoBeta\PosInstalacao` (SYSTEM, na inicialização). A tarefa instala os pacotes do catálogo e se remove quando termina sem erro. As GPOs do domínio chegam depois do ingresso. O passe `oobeSystem` não cria conta local: o primeiro logon é de usuário do domínio.

Fluxo do nível isolado: o `unattend-win7.xml` (ou `winnt.sif`) instala o sistema, cria a senha local única e chama `aplicar-isolado.cmd` no primeiro logon, que aplica os `.reg`, o firewall e grava a justificativa e a data de saída.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença e termos | Entra no repositório? |
|---|---|---|---|
| `autounattend.xml` / `unattend.xml` / `winnt.sif` | Instalação desatendida | Autoria própria (modelos); o formato é da Microsoft | Sim, só os modelos |
| Windows System Image Manager (WAIK/AIK no 7, ADK no 10 e 11) | Validar o XML no catálogo da imagem | Gratuito, termos da Microsoft; redistribuição não verificada | Não (referência) |
| `djoin.exe` | Blob de ingresso offline | Parte do Windows | Não |
| `net offlinejoin` (Samba 4.15+) | Mesmo blob no Samba/UCS | GPL-3.0+ | Não |
| LGPO.exe, Policy Analyzer, baselines (Security Compliance Toolkit) | Aplicar e exportar política local; baselines da Microsoft | Gratuito no Download Center. A página não mostra os termos de redistribuição, e eu não os confirmei | **Não.** Só o link oficial `https://www.microsoft.com/en-us/download/details.aspx?id=55319` |
| Formato LGPO text | Fonte da GPO em texto | Formato documentado pela Microsoft | Sim (nossos arquivos) |
| `samba-tool gpo` (`create`, `load`, `setlink`, `backup`, `admxload`) | GPO no Samba AD e UCS | GPL-3.0+ | Não |
| RSAT (módulo GroupPolicy, `Import-GPO`) | Importar a GPO no AD | Recurso do Windows | Não |
| Templates ADMX do Chromium e do Chrome | Mostrar as políticas no editor de GPO | Código-fonte do Chromium em BSD de 3 cláusulas (arquivo `LICENSE` do projeto). O pacote de templates do Chrome Enterprise tem termos próprios do Google, não verificados | Não. O ADMX vem do download oficial e vai para a Central Store do domínio ou, no Samba, para o sysvol |
| ADMX do Microsoft Edge (`msedge.admx`, `msedgeupdate.admx`) | Idem para o Edge | Download gratuito da Microsoft; termos de redistribuição não verificados | Não |
| `lgpo.py`, `renderizar.py`, `importar-gpo.sh` | Conversão, geração e importação | Autoria própria; Python 3 padrão, sem dependência | Sim |
| PowerShell 5.1 (já no Windows 10 e 11) | Pós-instalação | Parte do Windows | Não |
| PSScriptAnalyzer, imagem `mcr.microsoft.com/powershell` | Análise estática em teste | MIT; imagem com termos da Microsoft (gratuita) | Não |
| Baseline de endurecimento | Referência para as GPOs do nível completo | Microsoft baseline: gratuita. CIS Benchmarks: PDF gratuito com cadastro; os pacotes de configuração (CIS-CAT, build kits) dependem de assinatura paga. Não verificado em fonte primária | Não usado |

Custo de licença do kit: zero. O custo de licença do Windows é da prefeitura (`produto/custo-zero-de-licenca` aceita só taxas obrigatórias de plataforma). Ponto aberto: o Windows 10 depois de outubro de 2025 só recebe atualização com ESU pago ou em edição LTSC.

### Fontes primárias consultadas
- Passes de configuração: https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/how-configuration-passes-work
- Automação do Setup e `Autounattend.xml` na raiz do pendrive: https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-setup-automation-overview
- Ingresso por `Provisioning/AccountData` (blob de `djoin /provision`): https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/unattend/microsoft-windows-unattendedjoin-identification-provisioning-accountdata
- Ingresso por `Credentials` (domínio, usuário e senha no arquivo): https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/unattend/microsoft-windows-unattendedjoin-identification-credentials
- `HideEULAPage`: https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/unattend/microsoft-windows-shell-setup-oobe-hideeulapage
- Requisitos do Windows 11 (4 GB de RAM, 64 GB, UEFI com Secure Boot, TPM 2.0): https://learn.microsoft.com/en-us/windows/whats-new/windows-11-requirements
- Windows 7, Windows SIM e OPK: https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-7/dd744344(v=ws.10)
- Windows XP, `unattend.txt` e `Winnt.sif`: https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-xp/bb457100(v=technet.10)
- Security Compliance Toolkit (LGPO.exe lê e grava Registry.pol, modelos de segurança, auditoria avançada e LGPO text, e exporta backup de GPO): https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10 e https://www.microsoft.com/en-us/download/details.aspx?id=55319
- Edge: ADMX, Central Store e `edge://policy`: https://learn.microsoft.com/en-us/deployedge/configure-microsoft-edge
- Chromium: MSI mais ADMX, `HKLM\...\Policies`: https://www.chromium.org/administrators/windows-quick-start/ ; licença do código: https://chromium.googlesource.com/chromium/src/+/main/LICENSE
- Samba: `samba-tool gpo` (`load` com JSON, `create`, `setlink`, `backup`, `admxload`) em https://www.samba.org/samba/docs/current/man-html/samba-tool.8.html ; `net offlinejoin` (Samba 4.15 ou mais novo; o Windows tem a função desde o 7) em https://www.samba.org/samba/docs/current/man-html/net.8.html
- SMBv1 (não instalado por padrão no Windows 11; desligar com `Disable-WindowsOptionalFeature`): https://learn.microsoft.com/en-us/windows-server/storage/file-server/troubleshoot/detect-enable-and-disable-smbv1-v2-v3
- Suporte do Chrome por sistema (Windows 7: Chrome 109 é o último; Windows 10: descontinuação da Microsoft em outubro de 2025): https://support.google.com/chrome/a/answer/7100626
- Rust, tier 3 do Windows 7 (`x86_64-win7-windows-msvc`, `i686-win7-windows-msvc`) e ausência de target para o XP na lista: https://doc.rust-lang.org/rustc/platform-support.html

Não consegui abrir nas fontes da Microsoft: a página de ciclo de vida do Windows 10, a documentação de AppLocker por edição, o contorno do requisito do Windows 11 e os termos de uso do Security Compliance Toolkit. Os pontos que dependem delas estão marcados como pendentes.

## 3. Contratos

- **Variáveis dos modelos** (contrato do kit, definido aqui):

| Variável | Onde | Origem |
|---|---|---|
| `NOME_IMAGEM` | 10, 11, 7 | nome no `install.wim` (`Get-WindowsImage`) |
| `NOME_COMPUTADOR` | todos | inventário do tenant |
| `BLOB_INGRESSO` | 10, 11 | `djoin /provision` ou `net offlinejoin provision`, um por máquina |
| `FUSO_HORARIO` | 10, 11, 7 | padrão do tenant (Brasília: `E. South America Standard Time`) |
| `SENHA_ADMIN_LOCAL` | 7, XP | gerada por máquina, guardada no cofre da TI |
| `CHAVE_XP` | XP | licença da prefeitura |
| `JUSTIFICATIVA_ID`, `DATA_SAIDA` | 10, 7, XP | registro de exceção do tenant |

- **Ingresso de uso único.** O blob nasce da conta de máquina criada antes, só para aquele nome. Não carrega senha de administrador nem conta de ingresso com privilégio. Se a mídia vazar, a TI apaga ou redefine a conta de máquina. A alternativa por `Credentials` (conta delegada só para ingressar computadores na OU) fica documentada e não é usada: a senha vai no arquivo da mídia, e o Setup guarda uma cópia do arquivo de resposta em `%WINDIR%\Panther` (página de visão geral do Setup). Não verifiquei se o Setup remove a senha dessa cópia.
- **Catálogo de pacotes** (`catalogo.json`, mora no repositório do tenant): `pacotes[]` com `id`, `nomeExibicao` (curinga do nome em Programas e Recursos), `tipo` (`msi`, `exe` ou `fonte`), `url` https, `sha256`, e opcionais `versaoMinima` e `argumentos`. O esquema do tenant é de `gestao/configuracao-como-codigo`; aqui só o formato do catálogo do Windows.
- **Registro do nível isolado:** `HKLM\SOFTWARE\EstacaoBeta\Isolado` com `Nivel`, `DataSaida` e `JustificativaId` (REG_SZ). O inventário (`gestao/inventario-auditoria-lgpd`) lê esses valores.
- **Política do navegador:** o JSON de políticas gerenciadas de `estacao/politicas/chromium/` (dono: `estacao/navegador-gerenciado`). Esta spec só lê o caminho. Enquanto esse diretório não existir, `gpo/chromium/politicas-minimas.json` serve de amostra, e a tarefa T9 troca a fonte.

## 4. Decisões

ADRs referenciadas: `docs/adr/estacao/kit-windows-convivencia.md`, `docs/adr/estacao/kit-windows-niveis-por-versao.md`, `docs/adr/aplicativos/compatibilidade-windows-wine.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/desenvolver-o-minimo.md`.

Escolhas locais:
1. **Ingresso por blob offline em vez de conta temporária.** Menos privilégio no arquivo e revogação simples. Risco: o `djoin /provision` contra o Samba/UCS não foi testado (T12).
2. **Tarefa de inicialização em vez de `FirstLogonCommands`.** O primeiro logon é de usuário comum do domínio e não tem direito de instalar. A tarefa roda como SYSTEM. Não usei `SetupComplete.cmd` porque não confirmei, em fonte primária, que ele roda em máquina ingressada no domínio.
3. **LGPO text como fonte única.** O mesmo texto vira backup de GPO (AD), JSON do Samba e política local. `lgpo.py` não depende de pacote externo.
4. **Chave do navegador parametrizada.** A escolha entre Chromium, Chrome e Edge (P3 da #62) não muda o kit.
5. **AppLocker em auditoria; WDAC fica para depois.** O AppLocker é mais simples de revisar em texto. O WDAC (App Control for Business) é a recomendação atual da Microsoft para controle de aplicativos, mas exige gerar política binária com cmdlets do Windows e não cabe em teste sem Windows. A tarefa T14 avalia.
6. **Nível isolado sem PowerShell.** O XP não tem PowerShell por padrão. `.cmd` e `.reg` rodam nos dois.
7. **Sem baseline CIS.** Usa-se o baseline gratuito da Microsoft como comparação (Policy Analyzer), em T6.
8. **O que ainda é possível no 7 e no XP, sem internet:** firewall ligado e sem exceções; USB de armazenamento e execução automática desligados; Área de Trabalho Remota e Assistência Remota desligadas; sem enumeração anônima, sem hash LM, NTLMv2; SMBv1 desligado só no 7 (no XP não existe SMB2); SRP em ambos (o AppLocker só existe nas edições Enterprise e Ultimate do 7, informação de memória, não verificada nas páginas consultadas); VLAN própria e saída bloqueada no roteador, que é a camada mais forte.

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| XML que o Windows Setup recusa, mesmo bem-formado | Instalação pergunta ou falha | Não há XSD público do esquema. T3 valida cada arquivo no Windows SIM e instala em VM. O teste automático só garante estrutura e campos |
| Nomes de chave do `winnt.sif` e fuso do XP imprecisos | XP instala com perguntas | O cabeçalho do arquivo marca a verificação; T11 testa em VM |
| `Deny_All` de armazenamento removível bloqueia dispositivo legítimo | Usuário sem pendrive e mesa digitalizadora parada | Exceção do tenant com prazo (`ate`), mesma regra de `estacao/travas-shadow-ti` |
| `AllowTelemetry=0` em Windows Pro | Windows grava 1, e o ganho é menor que o esperado | Documentado no arquivo; Enterprise e Education respeitam o 0 |
| SRP sem auditoria bloqueia o sistema legado | Equipamento parado | Só com `/srp`, teste em VM com o legado real, e prazo de saída da máquina |
| Windows 10 sem suporte desde outubro de 2025 | Superfície de ataque sem correção | Decisão do dono (seção 7 da spec); prazo de saída por máquina |
| Mídia e blob vazarem | Ingresso indevido | Saída 0600 fora do repositório, blob por máquina, apagar o pendrive, revogar a conta de máquina |
| Termos do Security Compliance Toolkit e dos ADMX | Redistribuição indevida | Nada disso entra no repositório (CA3) |
| Ransomware no 7 e no XP | Perda de dados do órgão | VLAN sem internet, sem USB, backup externo e data de saída. A ADR já registra o risco |
| Script de pós-instalação baixa pacote adulterado | Execução de código | https obrigatório, SHA-256 do catálogo, arquivo apagado se o hash falha. O catálogo é revisado por pull request no repositório do tenant |

## 6. Estratégia de teste

**Executados nesta entrega (macOS, sem Windows):**
- `sh estacao/windows/testar.sh`: 34 testes Python (`tests/test_kit.py`): estrutura do XML (passes e componentes), ausência de `Credentials`, `Password` e `ProductKey` nos arquivos do 10 e do 11, `LabConfig` só em comentário, INI do `.sif`, renderizador (variável faltando, vazia, data de saída, escape, saída em repo git, modo 0600), LGPO text (leitura, erros, ida e volta), JSON do Samba, `chromium.txt` igual ao gerado, modelo `.inf`, AppLocker só em auditoria, `.reg` com cabeçalho e `hex(2)` válidos, `.cmd` com argumentos obrigatórios, ausência de binários, chaves, segredos e caminhos de máquina; `sh -n` dos scripts de shell.
- `sh estacao/windows/tests/pwsh.sh`: contêiner `mcr.microsoft.com/powershell:lts-ubuntu-22.04` (amd64 emulado): análise de sintaxe dos cinco `.ps1/.psm1`, PSScriptAnalyzer (sem erro e sem aviso) e 23 asserts de funções puras.

**Só em VM Windows real ([humano], ver `tasks.md`):** instalação desatendida de ponta a ponta do 11, do 10, do 7 e do XP; ingresso por blob no AD e no UCS; `LGPO.exe /t`, `/s` e `/b` (os argumentos são de memória e devem ser conferidos na documentação do download); `Import-GPO`; efeito de cada política (`gpresult`, `rsop.msc`, `edge://policy`, `chrome://policy`); AppLocker (evento 8003); SRP; firewall do XP; `samba-tool gpo load` e `gpo setlink` em Samba real; tarefa agendada e idempotência do pós-instalação; instalação do BETA Agente, do ArtCraft e do navegador pelo catálogo (os pacotes ainda não existem).
