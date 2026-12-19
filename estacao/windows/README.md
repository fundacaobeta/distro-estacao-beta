# Kit Windows da Estação Beta

Instalação desatendida e configuração (GPO como código) para as máquinas que continuam em Windows. O kit é **só configuração**: mídia, chaves de produto e ferramentas da Microsoft são da prefeitura e **nunca entram no repositório**.

Spec: [`docs/specs/estacao/kit-windows`](../../docs/specs/estacao/kit-windows/spec.md). ADR: [`estacao/kit-windows-convivencia`](../../docs/adr/estacao/kit-windows-convivencia.md). Discussão: #62.

## Níveis

| Sistema | Nível | O que o kit faz |
|---|---|---|
| Windows 11 | Completo | Instalação desatendida, ingresso no domínio, GPO, pós-instalação (BETA Agente, navegador, ArtCraft, fontes) |
| Windows 10 | Completo, **com prazo de saída** | Igual ao 11. O 10 saiu de suporte em outubro de 2025 (decisão do dono pendente, ver spec) |
| Windows 7 | **Isolado** | Instalação desatendida e endurecimento local. VLAN própria, sem internet, justificativa e data de saída |
| Windows XP | **Isolado** | Igual ao 7, sem BETA Agente. O XP só fala SMBv1 e não dá para desligá-lo; a proteção é o firewall e a VLAN |

O Windows 11 pede 4 GB de RAM, TPM 2.0 e UEFI com Secure Boot ([Microsoft Learn](https://learn.microsoft.com/en-us/windows/whats-new/windows-11-requirements)). O kit **não contorna** esses requisitos.

## Estrutura

```
respostas/   modelos de arquivo de resposta + renderizar.py
  autounattend-win11.xml  autounattend-win10.xml     nível completo
  unattend-win7.xml       winnt-xp.sif               nível isolado
gpo/
  lgpo/            políticas em LGPO text (chromium, usb, telemetria, firewall, smb)
  seguranca/       contas locais e senha (modelo de segurança .inf)
  applocker/       AppLocker em modo auditoria
  chromium/        JSON de políticas gerenciadas (amostra) -> chromium.txt
  legado/          .reg e aplicar-isolado.cmd para Windows 7 e XP
  samba/           importar-gpo.sh (samba-tool gpo)
  lgpo.py          validar, converter para JSON do Samba, gerar política do navegador
  aplicar-local.ps1  ad-importar.ps1
scripts/     BetaWin.psm1, Instalar-BetaPosInstalacao.ps1, catalogo.exemplo.json
tests/       test_kit.py, Testar-Funcoes.ps1, pwsh.sh
testar.sh    testes curtos para `make test-estacao`
```

## Como instalar uma máquina do nível completo

1. **Conta de máquina e blob de ingresso (um por máquina).** No Windows com RSAT: `djoin /provision /domain DOMINIO /machine NOME /savefile blob.txt`. No Samba/UCS (4.15 ou mais novo): `net offlinejoin provision domain=DOMINIO machine_name=NOME savefile=blob.txt`. O blob vale só para aquele nome, não leva senha de administrador e é revogado apagando ou redefinindo a conta de máquina. O ingresso por conta temporária (`Credentials`) não é usado: a senha ficaria no arquivo da mídia.
2. **Gerar o arquivo de resposta, fora do repositório:**
   ```
   BETA_WIN_BLOB_INGRESSO="$(cat blob.txt)" python3 estacao/windows/respostas/renderizar.py \
     estacao/windows/respostas/autounattend-win11.xml /caminho/seguro/Autounattend.xml \
     --var NOME_IMAGEM="Windows 11 Pro" --var NOME_COMPUTADOR=PC-0001 \
     --var FUSO_HORARIO="E. South America Standard Time"
   ```
   O renderizador recusa variável faltando e recusa gravar dentro de um repositório git. O arquivo sai com modo 0600.
3. **Pendrive.** Raiz: `Autounattend.xml` e a mídia do Windows da prefeitura (ou o pendrive de resposta ao lado da mídia, como descreve a [documentação do Setup](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-setup-automation-overview)). Na mídia, `sources\$OEM$\$1\EstacaoBeta\` com três pastas copiadas deste kit: `scripts\`, `config\` (com o `catalogo.json` do tenant) e `legado\` (só para 7 e XP).
4. **Instalar.** O disco 0 é apagado (layout GPT/UEFI). A tarefa `EstacaoBeta\PosInstalacao` instala os pacotes do catálogo e se remove ao terminar. Log em `%ProgramData%\EstacaoBeta\posinstalacao.log`.
5. **Apagar o pendrive** depois de cada instalação.

Chave de produto: nenhum arquivo leva chave. Mídia de volume ativa por KMS ou pelo AD; máquina OEM usa a chave do firmware.

## Como instalar uma máquina isolada (7 ou XP)

No Windows 10 (`autounattend-win10.xml`), `JUSTIFICATIVA_ID` e `DATA_SAIDA` também são obrigatórios e o próprio arquivo de resposta grava os dois em `HKLM\SOFTWARE\EstacaoBeta\Isolado`.

Renderize `unattend-win7.xml` (grave como `Autounattend.xml`) ou `winnt-xp.sif`. Além das variáveis acima, **são obrigatórios** `JUSTIFICATIVA_ID` e `DATA_SAIDA` (AAAA-MM-DD, no futuro) e a senha local única (`SENHA_ADMIN_LOCAL`, gerada por máquina e guardada no cofre da TI). O `aplicar-isolado.cmd` grava os dois valores em `HKLM\SOFTWARE\EstacaoBeta\Isolado`. Defina `BETA_ADMIN_IP` para o único IP que pode alcançar a porta 445. Ligue `/srp` (Diretivas de Restrição de Software) só depois de testar em VM: o SRP não tem modo auditoria.

## GPO como código

- **Fonte:** arquivos LGPO text em `gpo/lgpo/`, um assunto por arquivo.
- **Máquina avulsa ou de referência:** `gpo/aplicar-local.ps1 -LgpoExe <caminho do LGPO.exe>`. O `LGPO.exe` vem do [Security Compliance Toolkit](https://www.microsoft.com/en-us/download/details.aspx?id=55319) e não fica no repositório. Com `-ExportarBackup`, gera um backup de GPO.
- **AD da prefeitura:** em máquina com RSAT, `gpo/ad-importar.ps1 -Backup <pasta> -NomeGpo Beta-Estacao-Windows`.
- **Samba AD / UCS:** `sh gpo/samba/importar-gpo.sh Beta-Estacao-Windows gpo/lgpo/*.txt`, no DC. Cria a GPO se faltar e carrega as políticas com `samba-tool gpo load`. `BETA_DRY_RUN=1` mostra os comandos.
- **Navegador:** `python3 gpo/lgpo.py chromium-json gpo/chromium/politicas-minimas.json [--chave "SOFTWARE\Policies\Microsoft\Edge"]` gera o LGPO text para Chromium, Chrome ou Edge. As políticas valem as mesmas do Linux, definidas por `estacao/navegador-gerenciado` (JSON em `estacao/politicas/chromium/`). A amostra desta pasta existe só até esse diretório ser entregue. Não há build estável do Chromium para Windows com atualização automática que eu tenha encontrado na fonte oficial; a escolha do navegador está na #62.
- **ADMX:** os templates (Chromium/Chrome, Edge) vêm dos downloads oficiais e vão para a Central Store do domínio ou, no Samba, para o sysvol (`samba-tool gpo admxload`). Não ficam no repositório.
- **Bloqueio de instalação:** `gpo/applocker/auditoria.xml` está em `AuditOnly`. Depois de 30 dias sem falso positivo, a TI decide trocar para `Enabled`. O AppLocker só aplica regras em Enterprise e Education (a verificar na documentação; ver plano).

## Testes

```
make test-estacao                          # só Python 3, sem rede (34 testes)
BETA_WIN_PWSH=1 sh estacao/windows/testar.sh   # inclui PowerShell em contêiner (precisa de rede na 1ª vez)
```

Verificado automaticamente: estrutura e campos obrigatórios dos arquivos de resposta, ausência de segredos, chaves e binários, LGPO text, conversões, AppLocker em auditoria, `.reg` e `.cmd`, e, em contêiner PowerShell, sintaxe, PSScriptAnalyzer e as funções puras. Não há XSD público do esquema do `unattend.xml`, por isso a validação contra o catálogo da imagem (Windows SIM) é manual.

**Só em VM Windows real (`[humano]`, ver `tasks.md`):** instalação de ponta a ponta, ingresso no domínio (AD e UCS), efeito das políticas, AppLocker, SRP, firewall do XP, `LGPO.exe` e `Import-GPO`, `samba-tool gpo load` em Samba real, pós-instalação idempotente com os pacotes reais.

## Limites conhecidos

- O BETA Agente, o ArtCraft e o navegador para Windows ainda não têm pacote; `scripts/catalogo.exemplo.json` usa endereços fictícios (`.invalid`) e o script os recusa até serem preenchidos com a origem oficial e o SHA-256.
- Chromium atual não roda no XP nem no 7 (o Chrome 109 é o último para o 7), e o Rust não tem target para o XP; o 7 só tem tier 3. Por isso o nível isolado não leva navegador nem aplicativos novos.
- Os argumentos do `LGPO.exe` (`/t`, `/s`, `/b`, `/n`) e alguns nomes de chave do `winnt.sif` são de conhecimento prévio, não conferidos nas páginas consultadas.
