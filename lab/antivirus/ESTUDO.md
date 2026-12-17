# Estudo: antivírus open source nas estações e servidores (issue #71)

Rodada de 16 e 17/12/2026, em Debian 13 arm64 dentro de contêiner (Docker Desktop 29.9.3, kernel LinuxKit 7.0.14, CPU Apple Silicon). Os números de tempo valem para essa CPU. Uma Lite com CPU antiga será mais lenta, e o fator não foi medido. Os números de RAM dependem do banco de assinaturas e quase não dependem da CPU.

Legenda: **provado** (comando e saída em `resultados/`), **escrito** (código ou texto sem execução real), **não verificado**, **[humano]**.

## Resumo

1. O `clamd` com o banco oficial ocupa **0,99 GB de RSS** parado (provado). No recarregamento do banco, que acontece depois de cada atualização do `freshclam`, o pico chega a **1,95 GB** com a opção padrão `ConcurrentDatabaseReload yes` (provado). Numa Lite de 2 GB isso derruba a máquina. Com `ConcurrentDatabaseReload no` o pico fica em 1,0 GB, mas o `clamd` para de responder por cerca de 24 s a cada recarga.
2. **Residente na Lite não cabe.** Xfce mais Chromium já usam 0,82 GiB de PSS (rodada 1 do laboratório, `lab/resultados/rodada-1/de.jsonl`). Somando o `clamd`, a máquina passa de 2 GB.
3. O `clamscan` sob demanda carrega o banco a cada execução: **15,9 s e 1,0 GB** para um único arquivo, contra **0,011 s** do `clamdscan` com o daemon já carregado (provado). Sob demanda na estação custa o mesmo 1 GB, só que por menos tempo.
4. A varredura ao abrir (`clamonacc`) **bloqueia o acesso só se o kernel tiver `CONFIG_FANOTIFY_ACCESS_PERMISSIONS`**. O kernel do Docker Desktop não tem essa opção (provado), então em contêiner só funcionou o modo de detecção: o arquivo é detectado e registrado, mas a leitura é permitida. O kernel do Debian 13 tem a opção ligada (conferido no `debian/config/config` do ramo `debian/6.12/trixie`), mas o bloqueio não foi provado em máquina real.
5. O espelho no tenant funciona: o `cvdupdate` baixa o banco, o nginx serve e um `freshclam` limpo atualiza só pelo espelho com `PrivateMirror` (provado). O `sigtool` confirma a assinatura digital dos `.cvd` e recusa um `.cvd` com 1 byte trocado (provado).
6. Os pontos de passagem funcionam sem custo na estação. O Samba 4.22 do Debian traz o `vfs_virusfilter`, e com ele o EICAR enviado por SMB foi para a quarentena (provado). Também foi para a quarentena o EICAR posto direto no disco: o cliente recebeu `NT_STATUS_ACCESS_DENIED` ao tentar baixá-lo (provado). No pendrive simulado, o EICAR solto e o EICAR dentro de ZIP foram para a quarentena com evento JSON (provado).
7. Nenhum candidato tem licença paga. Os pontos de atenção estão em duas coleções de regras YARA: a Elastic (Elastic License 2.0, fora) e a signature-base (DRL 1.1, exige atribuição nos alertas). Há também uma condição de uso: a CDN do ClamAV só aceita `freshclam` ou `cvdupdate` e bloqueia versões fora de suporte.
8. Para os órgãos de controle, o PPSI 2.0 tem modelo de "Política de Defesas contra Malware", que referencia o CIS Controls v8 e a ISO/IEC 27002 8.7. No questionário i-Gov TI 2025 consultado não achei pergunta sobre antivírus. Os editais pesquisados compram "antivírus" ou "endpoint protection" com licença paga (Kaspersky na Funarte, por exemplo). Portanto, a Beta precisa mostrar o controle equivalente e documentá-lo, e não apenas dizer que há um produto instalado.

## 1. Candidatos e licenças

| Componente | Licença | Onde conferi | Situação |
|---|---|---|---|
| ClamAV (clamd, clamscan, clamdscan, clamonacc, freshclam, sigtool) | GPL-2.0 | `COPYING.txt` em github.com/Cisco-Talos/clamav; `/usr/share/doc/clamav/copyright` do pacote Debian 1.4.6 (dependências internas em Apache-2.0/MIT, BSD, Zlib, MPL-2.0, LGPL-2.1) | Entra |
| Assinaturas oficiais (main, daily, bytecode `.cvd`) | Não achei licença declarada para o conteúdo dos `.cvd`. A documentação descreve o CVD como contêiner assinado e distribuído pela Cisco-Talos, e a política de EOL diz que versões suportadas têm acesso gratuito | docs.clamav.net (FAQ CVD, EOL, Terminology) | **Não verificado** quanto à redistribuição a terceiros. O espelho interno do próprio órgão é uso previsto e documentado pela Talos (página "Private Local Mirrors") |
| cvdupdate 1.2.0 | Apache-2.0 | `LICENSE` em github.com/Cisco-Talos/cvdupdate | Entra |
| YARA 4.5.2 | BSD-3-Clause | `COPYING` em github.com/VirusTotal/yara; pacote Debian | Entra |
| Yara-Rules/rules | GPL-2.0 | `LICENSE` no repositório | Entra. Coleção pouco mantida (não medi a data dos commits) |
| Neo23x0/signature-base | Detection Rule License 1.1 | `LICENSE` no repositório | Entra com obrigação: manter autor, link e licença ao redistribuir, e preservar o autor nas mensagens de alerta |
| ReversingLabs YARA rules | MIT | `LICENSE` no repositório | Entra |
| YARA Forge (YARAHQ/yara-forge) | GPL-3.0 para o código (API do GitHub). Os pacotes de regras herdam a licença de cada fonte | API do GitHub | Entra o código. A licença de cada pacote **não foi verificada** |
| Elastic protections-artifacts | Elastic License 2.0 | `LICENSE.txt` no repositório | **Fora**. Não é OSI e tem restrições de uso como serviço |
| Linux Malware Detect (LMD) | GPL-2.0 | `COPYING.GPL` em github.com/rfxn/linux-malware-detect; último push em 24/05/2026 | Entra, mas sem ganho: no modo recomendado ele usa o próprio ClamAV como motor. O banco de assinaturas próprio não foi avaliado |
| rkhunter 1.4.6 | GPL-2.0+ | copyright do pacote Debian | Entra, mas tem pouco uso: detecta rootkits conhecidos e só em servidor |
| chkrootkit 0.58b | BSD-2-Clause, GPL-2+ e outras permissivas | copyright do pacote Debian | Igual ao rkhunter |
| Wazuh (rootcheck e syscheck/FIM) | GPL-2.0, com o motor do 5.x em AGPL-3.0 | `LICENSE` em github.com/wazuh/wazuh; ADR `seguranca/wazuh-5-agpl` | Já adotado. `src/rootcheck` e `src/syscheckd` existem no ramo principal. As regras de ClamAV (`0320-clam_av_rules.xml`, IDs 52500 a 52509) existem na v4.14.1 e **não estão** no tree da v5.0.0. Não verifiquei se foram migradas para o novo motor |
| ClamWin | GPL-2.0 (não conferi o arquivo de licença) | SourceForge: última versão 0.103.2.1, de junho de 2021 | **Fora.** O motor 0.103 está fora de suporte e a política de EOL permite bloquear o download de assinaturas para ele. Não tem varredura ao abrir |
| ClamAV para Windows 1.5.5 | GPL-2.0 | Release oficial no GitHub com `.msi` x64, win32 e arm64 assinados (`.sig`) | Funciona como scanner sob demanda ou em servidor Windows. Não tem varredura ao abrir no Windows |
| Microsoft Defender Antivirus | Vem com o Windows 10 e 11. O custo é a licença do Windows que a prefeitura já tem | learn.microsoft.com, "Configure Microsoft Defender Antivirus with Group Policy" | **Usar o Defender e só configurar.** Ele é configurável por GPO em *Computer Configuration > Administrative Templates > Windows Components > Microsoft Defender Antivirus*. Segundo a documentação, a GPO prevalece sobre Configuration Manager, Intune e PowerShell. O Defender for Endpoint (EDR) é pago e fica fora |

Versões: o Debian 13 empacota o ClamAV **1.4.6**. A tabela de suporte da Talos lista 1.4.7 como último patch da 1.4 LTS, com assinaturas garantidas até 15/08/2028. A mesma política permite bloquear patches antigos 4 meses depois do lançamento de um mais novo. A Talos testa falso positivo **só na versão mais recente (1.5)**. Ou seja, o Debian estável recebe assinaturas sem esse teste. Isso entra como risco.

## 2. Medições (Debian 13 arm64, ClamAV 1.4.6, banco main 63, daily 28213, bytecode 339)

Banco em disco: 108 MB (main 89 MB, daily 23 MB e bytecode 0,3 MB, com 3,64 milhões de assinaturas). Amostra: 3.253 arquivos e 240 MB (bibliotecas e documentação do sistema), mais EICAR em `.com` e `.txt`, ZIP com EICAR e ZIP dentro de ZIP. O EICAR foi gerado na hora. Nenhum malware real foi usado.

| Medida | Resultado | Arquivo |
|---|---|---|
| Carga do `clamd` até responder ao `PING` | 16,5 s (outra rodada: 27,9 s) | `clamd.txt`, `pendrive.txt` |
| RSS do `clamd` parado | 989.624 kB | `clamd.txt` |
| RSS do `clamd` depois da varredura (pico) | 1.019.836 kB (1.046.724 kB) | `clamd.txt` |
| Pico na recarga do banco, `ConcurrentDatabaseReload yes` (padrão) | **1.949.432 kB**, 37 s | `reload.txt` |
| Pico na recarga, `ConcurrentDatabaseReload no` | 1.006.340 kB, 24 s sem atender | `reload.txt` |
| `clamdscan --multiscan`, 1ª passada na amostra | 21,3 s, 4 detecções em 4 | `clamd.txt` |
| `clamdscan`, 2ª passada (cache do clamd) | 1,7 s | `clamd.txt` |
| `clamscan -r` na mesma amostra (inclui a carga) | 114 s, RSS máximo de 1.022.712 kB, 4 detecções | `clamd.txt` |
| `clamscan` de 1 arquivo | 15,9 s | `clamd.txt` |
| `clamdscan` de 1 arquivo | 0,011 s | `clamd.txt` |
| RAM só com o `daily.cvd` / só com o `main.cvd` | 667 MB / 388 MB | `yara.txt` |
| `yara` com uma regra EICAR na amostra | 0,42 s, 77 MB | `yara.txt` |
| `clamonacc` em overlayfs (`/tmp` do contêiner) | Falha: `fanotify` mark retorna `Invalid argument` | `clamonacc-overlayfs.txt` |
| `clamonacc` em ext4 com `OnAccessPrevention yes` | Falha: `Invalid argument` | `clamonacc-prevencao-yes.txt` |
| Opção do kernel do Docker Desktop | `# CONFIG_FANOTIFY_ACCESS_PERMISSIONS is not set` | `kernel-linuxkit-fanotify.txt` |
| `clamonacc` em ext4 com `OnAccessPrevention no` | Funciona e detecta o EICAR, mas **não bloqueia** a leitura. RSS de 6,4 a 7,9 MB | `clamonacc-prevencao-no.txt` |

**Por que o on-access com bloqueio não funciona em contêiner:** o bloqueio usa eventos de permissão do `fanotify` (`FAN_OPEN_PERM`), que exigem `CONFIG_FANOTIFY_ACCESS_PERMISSIONS=y`. O kernel LinuxKit do Docker Desktop vem sem essa opção, e `--privileged` não muda o kernel. O custo de CPU do `clamonacc` em uso real não foi medido. As leituras de 2.380 arquivos com e sem o `clamonacc` deram 2,8 s contra 3,1 s, e a diferença é ruído: no modo sem bloqueio a leitura não espera a varredura. **[humano]** Repetir em VM ou máquina com o kernel do Debian.

### Projeção para a Lite de 2 GB

Base medida em outras rodadas: Xfce mais Chromium com 0,82 GiB de PSS e Xvfb com 0,06 GiB (`lab/resultados/rodada-1/de.jsonl`), osquery com 20 MiB e Wazuh com 26 MiB (`agentes.jsonl`). O kernel, o systemd e os serviços de sistema ficam fora dessa conta. Estimo 0,2 a 0,3 GB para eles, sem medição.

| Cenário | RAM do antivírus | Total estimado | Cabe em 2 GB? |
|---|---|---|---|
| `clamd` residente, recarga padrão | 0,99 GB fixo, pico de 1,95 GB | 2,1 GB fixo, 3,0 GB no pico | Não (OOM na recarga) |
| `clamd` residente, `ConcurrentDatabaseReload no` | 1,0 GB fixo | 2,1 a 2,2 GB | Não (troca constante) |
| `clamscan` ao montar pendrive | 1,0 GB por 15 a 30 s, mais o tempo da varredura | pico de 2,1 GB | No limite: só com zram e `MemoryMax`. Não recomendado |
| `clamdscan --stream` para o `clamd` do servidor do tenant | só o cliente (alguns MB, não medido) | ~1,1 GB | Sim (não provado) |
| Nada na estação; varredura no SMB, no e-mail e no download | 0 | ~1,1 GB | Sim |

Na Comum (4 GB), o residente cabe com `ConcurrentDatabaseReload no`, mas consome 25% da RAM.

## 3. Espelho de assinaturas no tenant (provado)

`espelho.sh`, saída em `espelho.txt`:
- O `cvd update` com `--dbdir /srv/espelho` baixou os `.cvd` e os novos arquivos `*.cvd.sign`, que são assinaturas externas introduzidas na 1.5 (blog da ClamAV, 03/2025). O `nginx` serviu o diretório.
- Um `freshclam` limpo com `PrivateMirror http://127.0.0.1:8080` e `ScriptedUpdates no` baixou os três bancos em 57 s. O log do nginx mostra só pedidos ao espelho (200 e 206, em Range). Os 404 de `.cld` são esperados.
- `sigtool --info` deu `Verification OK` nos três `.cvd`. Com 1 byte trocado no `bytecode.cvd`, deu `Can't verify database integrity`. O `freshclam` faz a mesma verificação antes de instalar (`TestDatabases yes`).

Regras de uso da CDN (docs.clamav.net, FAQ freshclam e "Private Local Mirrors"; texto parafraseado):
- Só `freshclam` e `cvdupdate` são formas aceitas de baixar. Scripts com `wget` ou `curl` são negados explicitamente, e outros métodos podem ser limitados ou bloqueados. Confirmei na prática: `curl` sem o User-Agent do ClamAV recebeu 403.
- O erro 429 indica limite de taxa por IP. Quem sai pela internet com IP compartilhado (nuvem ou NAT de consórcio) pode ser limitado. A Talos sugere o `freshclam` no espelho quando o IP é compartilhado.
- Versões fora de suporte podem receber 403. Versões muito defasadas no nível de funcionalidade ficam limitadas a 6 consultas por dia.
- O `cvdupdate` baixa o `daily.cvd` inteiro e o `cdiff` todo dia. A Talos pede que ele seja usado só para hospedar espelho.
- O servidor do espelho precisa aceitar HTTP Range. Sem isso, cada cliente baixa o banco inteiro a cada verificação.
- **[humano]** Registrar o uso do espelho por consórcio e conferir se a Talos tem termo de uso escrito além da documentação. Não encontrei esse termo.

Desenho: um espelho por consórcio ou tenant (só ele acessa `database.clamav.net`), servido pelo servidor de aplicação. Estações e servidores do órgão usam `PrivateMirror`. A tag do BETA Control fixa a versão do ClamAV.

## 4. Desenho por camada

As travas existentes (`estacao/travas-shadow-ti`) impedem **executar** o que não está no catálogo: `fapolicyd`, `noexec` em `/home` e `/tmp`, USBGuard e ausência de instalação pelo usuário. Elas não olham **conteúdo**. O antivírus acrescenta detecção de arquivo malicioso que só passa pela estação: anexo de Office com macro, PDF, `.exe` ou `.js` que vai para uma máquina Windows ou para o compartilhamento. Um binário ELF novo já é barrado pelo `fapolicyd`. O ClamAV não cobre os contornos listados no CA2 da spec de travas (`python3 -c`, `memfd_create`). Esses contornos continuam sob a detecção do Wazuh e do auditd.

| Camada | Custo | O que acrescenta às travas | Recomendação | Estado |
|---|---|---|---|---|
| Estação residente (`clamd` + `clamonacc`) | 1 GB fixo, pico de 2 GB | Bloqueio ao abrir arquivo baixado ou copiado | Não usar na Lite. Na Comum, só em perfil de risco (protocolo, tesouraria) e com `ConcurrentDatabaseReload no` | Bloqueio não provado (kernel do contêiner) |
| Estação sob demanda (`clamscan` agendado) | 1 GB por execução | Varredura semanal do `/home` | Usar o `clamd` remoto do tenant (`clamdscan --stream`), não o `clamscan` local | Remoto não provado |
| Pendrive ao montar (udev + unidade systemd + `clamdscan`) | O mesmo da linha anterior, só quando há montagem | O USBGuard decide **se** o dispositivo entra. O antivírus olha **o que** entra. Um pendrive liberado pode trazer anexo infectado | Usar sempre que o perfil liberar armazenamento USB. Montar com `noexec,nosuid,nodev` | **Provado** com imagem loop ext4 (FAT não testado) |
| Servidor de arquivos SMB (Samba `vfs_virusfilter` + `clamd` no servidor) | 1 GB no servidor | Protege também as máquinas Windows que usam o compartilhamento. Fecha a rota de ransomware por arquivo | **Usar.** O módulo vem no Samba do Debian | **Provado** (envio, ZIP e arquivo posto direto no disco) |
| Gateway de e-mail (Stalwart via milter, ou rspamd com ClamAV) | 1 GB no servidor de e-mail | O anexo é a principal rota de entrada | Usar quando o órgão adotar o e-mail da Beta (`servidores/beta-workspace`). A documentação do Stalwart prevê milter "como ClamAV" | Escrito. Não testado |
| Proxy ou download (c-icap/squid com ClamAV, ou extensão do navegador) | 1 GB no servidor e latência no download | Bloqueia download malicioso de qualquer estação | Só em G ou se já houver proxy. O tráfego HTTPS exige interceptação TLS, que tem custo de privacidade (R9 da spec de detecção) | Não testado |

Integração com o Windows: no parque Windows, o Defender é configurado por GPO no `estacao/kit-windows` (proteção em tempo real, varredura de removível, bloqueio de desligamento). O ClamWin não entra.

## 5. Eventos e quarentena

- `estacao/beta-av-evento` (escrito e testado sem Docker em `testar.sh`; provado em contêiner no pendrive e no SMB). É chamado pelo `VirusEvent` do `clamd`, pelo `beta-av-pendrive` e pelo `infected file command` do `vfs_virusfilter`. Ele move o arquivo para `/var/lib/beta-av/quarentena/<data>-<sha256>`, com modo `0000` e um `.meta` com a origem. Também grava um evento no journald com `SYSLOG_IDENTIFIER=beta-av` e os campos `BETA_AV_ASSINATURA`, `BETA_AV_ARQUIVO`, `BETA_AV_SHA256` e `BETA_AV_ACAO`. Sem journald, grava JSONL.
- O nome do arquivo é dado hostil: um pendrive pode ter `\n` e aspas no nome para forjar campos. O tratador remove caracteres de controle e escapa o JSON. O `testar.sh` cobre esse caso. A primeira versão falhava porque o `sha256sum` escapava o nome no argumento, e o defeito foi corrigido com o hash pela entrada padrão.
- O contêiner não tinha systemd, então o caminho do journald **não foi exercitado**. Só o caminho JSONL foi.
- No Samba, o comando de evento roda com o usuário do cliente SMB. Por isso ele não consegue gravar em log de root. O journald aceita qualquer usuário. No laboratório, usei JSONL em `/tmp`.
- Wazuh: o agente lê o journal. As regras oficiais de ClamAV (52500 a 52509) casam com `program_name` `clamd` e `freshclam`, com `FOUND`, só na 4.x. Proponho regras próprias para `beta-av` dentro da faixa 100500 a 100599 da Beta, a reservar em `estacao/travas-shadow-ti`. Não escrevi nem testei essas regras.
- BETA Agente: lê o journal filtrando `SYSLOG_IDENTIFIER=beta-av` e envia contagem e assinatura ao painel. Ele não envia o caminho completo do arquivo por padrão, porque o nome pode conter dado pessoal. Isso está só escrito.
- Restauração a partir da quarentena: o `.meta` permite, mas a ação "restaurar" tem de entrar na lista fechada de ações (R12 de `seguranca/deteccao-e-resposta`). Não implementado.

## 6. Órgãos de controle

- **PPSI 2.0** (Portaria SGD/MGI nº 9.511, de 28/10/2025, art. 14, citada em gov.br/governodigital, página PPSI 2.0): os órgãos do SISP devem adotar o Framework de Privacidade e Segurança. O MGI publicou um "Modelo de Política de Defesas contra Malware" (notícia gov.br de 05/2024). A Portaria SE/MTur nº 5/2025, que aprova a política do Ministério do Turismo com base nesse modelo, lista como referências o CIS v8 *Malware Defense Policy Template* (03/2023), a ABNT NBR ISO/IEC 27002 seção 8.7 e o NIST SP 800-83. **Não li** o texto do modelo nem as salvaguardas numeradas do CIS Controle 10. Pela R18 de `seguranca/deteccao-e-resposta`, nenhum número de salvaguarda é citado aqui. **[humano]** Ler o modelo e o CIS v8, Controle 10, e mapear. O PPSI vale para o SISP federal. Município entra por adesão: Fortaleza foi o primeiro, em 01/2026, segundo notícia do MGI.
- **TCE / IEGM i-Gov TI:** no questionário i-Gov TI 2025 respondido pela Prefeitura do Rio (PDF publicado pela Controladoria do Rio), a seção de riscos pergunta por política de segurança, ISO 27000 e 31000, continuidade, backup e inventário. Não pergunta por antivírus. É uma amostra só, e cada TCE pode ter questionário e auditoria próprios. **[humano]** Conferir com o TCE-MG.
- **Editais:** pregões federais e municipais compram "antivírus" ou "endpoint protection" com licença paga e gerência central. Exemplos: Funarte, PE SRP 003/2025, Kaspersky por 60 meses; Ministério da Cultura, PE SRP 90008/2024; Prefeitura de São Gabriel/RS. Isso mostra como o controle costuma ser comprado, mas não é uma exigência normativa.
- **Consequência:** a Beta precisa entregar o controle "defesa contra malware" com política escrita, evidência por camada e relatório no painel. O controle combina allowlist, `noexec`, USBGuard, ClamAV nos pontos de passagem, Defender no Windows e Wazuh. Esse conjunto atende ao mesmo objetivo e precisa ser explicado ao auditor. Uma declaração "tem antivírus" não basta.

## 7. O que não foi verificado

- Bloqueio do `clamonacc` com o kernel do Debian. Também não medi o custo de CPU em uso real.
- `clamdscan --stream` para `clamd` remoto. Esse modo exige TCP sem autenticação nem TLS no `clamd`, e precisa de nftables, VPN ou túnel TLS.
- Pendrive FAT/exFAT. A imagem do laboratório não tinha `dosfstools`, porque o aviso de disco impediu reconstruir a imagem.
- Caminho do journald e regras Wazuh 5.x.
- Stalwart com milter ClamAV, rspamd e proxy.
- Licença do conteúdo dos `.cvd` para redistribuição a terceiros, e termo de uso escrito da CDN.
- Tempos em CPU de Lite real.

## Fontes

- ClamAV: github.com/Cisco-Talos/clamav (COPYING.txt, release 1.5.5); docs.clamav.net/faq/faq-cvd.html, faq-freshclam.html, faq-eol.html; docs.clamav.net/appendix/CvdPrivateMirror.html; blog.clamav.net/2025/03.
- cvdupdate: github.com/Cisco-Talos/cvdupdate (LICENSE).
- YARA e regras: github.com/VirusTotal/yara, Yara-Rules/rules, Neo23x0/signature-base, reversinglabs/reversinglabs-yara-rules, elastic/protections-artifacts, YARAHQ/yara-forge.
- LMD: github.com/rfxn/linux-malware-detect. Wazuh: github.com/wazuh/wazuh (LICENSE, tree v4.14.1 e v5.0.0).
- ClamWin: sourceforge.net/projects/clamwin (RSS de arquivos).
- Kernel Debian: salsa.debian.org/kernel-team/linux, `debian/6.12/trixie`, `debian/config/config`.
- Defender: learn.microsoft.com/en-us/defender-endpoint/use-group-policy-microsoft-defender-antivirus e configuration-management-reference-microsoft-defender-antivirus.
- Stalwart: stalw.art/docs/mta/filter/.
- PPSI: gov.br/governodigital (PPSI 2.0; notícia "Gestão lança duas publicações…" de 05/2024); gov.br/turismo, Portaria SE/MTur nº 5/2025; gov.br/gestao, notícia sobre Fortaleza (01/2026).
- i-Gov TI: controladoria.prefeitura.rio, `i.GovTi_Questionario-Respondido.1.pdf`.
- Editais: gov.br/funarte (PE SRP 003/2025), gov.br/cultura (PE SRP 90008/2024), saogabriel.rs.gov.br.

O conteúdo das fontes foi parafraseado.
