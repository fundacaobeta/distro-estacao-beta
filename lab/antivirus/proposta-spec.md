# Spec seguranca/defesa-contra-malware — Antivírus livre nos pontos de passagem e Defender no Windows

<!-- Rascunho para docs/specs/seguranca/defesa-contra-malware/spec.md. O plan.md e o tasks.md vêm depois da decisão do dono. Não editado em docs/. -->

## 1. Contexto

O dono pediu para "pensar em antivírus open source" (#71). A estação já impede executar software fora do catálogo (`estacao/travas-shadow-ti`, `estacao/nenhuma-instalacao-sem-ti`), mas essas travas não olham conteúdo. Anexos, downloads, pendrives e compartilhamentos SMB continuam levando arquivos maliciosos a quem os abre, sobretudo às máquinas Windows em convivência. O estudo `lab/antivirus/ESTUDO.md` mediu o ClamAV 1.4.6 em Debian 13 arm64: 0,99 GB de RAM no `clamd` parado e pico de 1,95 GB na recarga do banco. Isso inviabiliza o residente na Lite de 2 GB. O mesmo estudo provou o espelho de assinaturas com verificação, a quarentena no Samba (`vfs_virusfilter`) e a varredura de pendrive com quarentena. A ADR proposta é `seguranca/antivirus-nos-pontos-de-passagem`.

## 2. Objetivo

Todo arquivo que entra no órgão por e-mail, pendrive ou compartilhamento é varrido por um motor livre com assinaturas atualizadas por espelho do tenant. A estação Lite não perde RAM com isso. As máquinas Windows usam o Defender configurado por GPO. Cada detecção vira evento no Wazuh e no painel, e a quarentena é reversível.

## 3. Requisitos

- **R1. Motor.** ClamAV na versão LTS suportada pela Talos, empacotado pelo Debian ou fixado pela tag do BETA Control. Patch atrasado mais de 4 meses em relação ao último da série gera alerta (política de EOL da Talos).
- **R2. Espelho.** Um espelho por consórcio ou tenant (`cvdupdate` ou `freshclam`, servido por HTTP com suporte a Range). Só ele acessa `database.clamav.net`. Clientes usam `PrivateMirror` e `TestDatabases yes`. Download por `curl` ou `wget` é proibido pela CDN e não é usado.
- **R3. Verificação.** Nenhum `.cvd` é carregado sem a verificação de assinatura da Talos (`freshclam`/`sigtool`). Banco próprio da Beta (assinaturas locais, regras YARA) é versionado no repositório do tenant e entregue pelo BETA Control.
- **R4. Servidor de arquivos.** Samba com `vfs_virusfilter` apontando para o `clamd` local, com `scan on open`, `scan on close`, `scan archive` e `infected file action = quarantine`.
- **R5. E-mail.** Quando o órgão adota o e-mail da Beta (`servidores/beta-workspace`), anexos passam pelo ClamAV por milter (Stalwart) ou rspamd. Mensagem infectada é rejeitada no SMTP ou vai para quarentena.
- **R6. Pendrive.** Com o armazenamento USB liberado pelo USBGuard, a montagem pelo udisks2 dispara `beta-av-pendrive@.service` (udev mais systemd), que varre o ponto de montagem com `noexec,nosuid,nodev`. Achado vai para a quarentena local e gera evento.
- **R7. Estação Lite.** Sem `clamd` residente. Pendrive e varredura agendada usam o `clamd` do servidor do tenant por `clamdscan --stream`, em porta aberta só para a rede do órgão. Sem servidor alcançável, o perfil decide entre bloquear a montagem e registrar "não varrido".
- **R8. Estação Comum.** Sem residente por padrão. Perfil de risco pode ligar `clamd` e `clamonacc` com `OnAccessPrevention yes` e `ConcurrentDatabaseReload no`, só em kernel com `CONFIG_FANOTIFY_ACCESS_PERMISSIONS=y`.
- **R9. Windows.** Microsoft Defender Antivirus configurado por GPO no `estacao/kit-windows`: proteção em tempo real, varredura de removível, atualização de assinaturas e bloqueio de desligamento pelo usuário. ClamWin e Defender for Endpoint não entram.
- **R10. Eventos.** Toda detecção grava no journald com `SYSLOG_IDENTIFIER=beta-av` e os campos `BETA_AV_ASSINATURA`, `BETA_AV_ARQUIVO`, `BETA_AV_SHA256` e `BETA_AV_ACAO`. O nome do arquivo é tratado como dado não confiável: sem caracteres de controle e escapado. O Wazuh tem regras próprias da Beta para esses eventos, na faixa 100500 a 100599.
- **R11. Painel.** O BETA Agente envia contagem, assinatura e sha256. O caminho completo só vai ao painel com autorização do perfil, porque pode conter dado pessoal (R9 de `seguranca/deteccao-e-resposta`).
- **R12. Quarentena.** O arquivo vai para um diretório `0700`, com modo `0000`, nome `<data>-<sha256>` e `.meta` de origem. Restaurar é uma ação da lista fechada (R12 de `seguranca/deteccao-e-resposta`), com registro de autor.
- **R13. YARA.** Regras YARA só de coleções com licença livre conferida. DRL 1.1 exige manter o autor nos alertas. Elastic License 2.0 fica fora.
- **R14. Política para o auditor.** Documento modelo de "Política de Defesas contra Malware" alinhado ao modelo do PPSI 2.0, com a camada que cobre cada objetivo e a evidência gerada.
- **R15. Custo zero de licença.** Nenhum componente pago. O Defender entra porque vem na licença do Windows que a prefeitura já tem.

## 4. Critérios de aceite

- **CA1 (R2, R3).** Um cliente sem rede externa atualiza pelo espelho. Um `.cvd` adulterado é recusado. *Provado em contêiner (`lab/antivirus/resultados/espelho.txt`).*
- **CA2 (R4).** EICAR e ZIP com EICAR enviados por SMB e EICAR posto direto no disco vão para a quarentena, e o cliente recebe acesso negado. *Provado em contêiner (`smb.txt`).*
- **CA3 (R6, R12).** Pendrive com EICAR solto e em ZIP: os dois arquivos vão para a quarentena com evento, e a segunda passada sai limpa. *Provado em ext4 loop (`pendrive.txt`).* Falta FAT/exFAT e dispositivo USB real.
- **CA4 (R7).** Lite com 2 GB varre pendrive pelo `clamd` remoto sem passar de X MB de RAM no cliente, a medir. A porta do `clamd` está fechada fora da rede do órgão.
- **CA5 (R8).** Com kernel Debian e `OnAccessPrevention yes`, a leitura do EICAR é negada. CPU e latência de abertura são medidas em uso real.
- **CA6 (R9).** O GPO do kit Windows aplica as opções do Defender, e `Get-MpPreference` confere cada uma numa VM Windows 11. **[humano]** licença de Windows de teste.
- **CA7 (R10).** O evento aparece no `journalctl SYSLOG_IDENTIFIER=beta-av` e vira alerta no Wazuh 5.x. Um nome de arquivo com `\n` e aspas não forja campos. *Escape testado sem journald (`lab/antivirus/testar.sh`).*
- **CA8 (R5).** E-mail com anexo EICAR é rejeitado ou vai para quarentena no Stalwart de laboratório.
- **CA9 (R14).** Política modelo revisada contra o modelo do PPSI e o CIS v8, Controle 10, com a lista de salvaguardas atendidas e não atendidas. **[humano]** leitura do framework e conversa com o TCE.
- **CA10 (R1, R13, R15).** Lista de componentes e coleções de regras com licença conferida na fonte, sem pendência.

## 5. Fora de escopo

- EDR comercial, Defender for Endpoint e antivírus pago.
- Proxy com interceptação TLS. Só entra em G, com análise de privacidade em spec própria.
- Detecção de malware real e taxa de acerto do ClamAV. O EICAR só prova o caminho.
- macOS. Fica para quando houver parque macOS gerido.

## 6. Dependências

- `estacao/travas-shadow-ti` (USBGuard, faixa de IDs Wazuh 100500 a 100599).
- `seguranca/deteccao-e-resposta` (Wazuh, lista fechada de ações, R9 de privacidade).
- `servidores/beta-workspace` (e-mail) e o papel de servidor de arquivos.
- `estacao/kit-windows` (GPO do Defender).
- `gestao/configuracao-como-codigo` (repositório do tenant com versões e regras próprias).

## 7. Perguntas em aberto

1. **Varredura de pendrive na Lite sem servidor alcançável:** bloquear a montagem ou liberar e registrar "não varrido"? Sugestão: liberar só leitura e registrar.
2. **Residente na Comum:** só em perfil de risco ou em todas? Sugestão: só em perfil de risco, até haver medição de CPU com kernel Debian.
3. **Espelho:** um por consórcio ou um por tenant? Sugestão: por consórcio, com IP fixo e `freshclam`, para não sofrer limite de taxa.
4. **Edital que exige "antivírus em cada estação":** a Beta atende com a política por camadas ou instala o `clamd` mesmo onde não cabe? Precisa de conversa com o TCE.
