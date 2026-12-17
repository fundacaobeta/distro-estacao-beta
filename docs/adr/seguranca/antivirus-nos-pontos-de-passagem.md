# Antivírus nos pontos de passagem, não residente na estação Lite


- **Domínio:** seguranca
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #71, #41 (fundacaobeta/distro-estacao-beta); decisão D36 delegada; `lab/antivirus/ESTUDO.md`; `estacao/travas-shadow-ti`; `seguranca/deteccao-e-resposta`

## Contexto
O dono pediu para "pensar em antivírus open source" (#71). A estação já impede executar software fora do catálogo com `fapolicyd`, `noexec`, USBGuard e ausência de instalação pelo usuário (`estacao/nenhuma-instalacao-sem-ti`). Essas travas não olham o conteúdo dos arquivos. O risco que sobra é o arquivo que passa pela estação Linux e chega a quem o abre: um anexo com macro, um PDF ou um `.exe` que vai para o compartilhamento ou para uma máquina Windows.

O único motor livre e mantido é o ClamAV (GPL-2.0). No laboratório (Debian 13 arm64, ClamAV 1.4.6), o `clamd` com o banco oficial ocupou 0,99 GB de RAM parado, com pico de 1,95 GB ao recarregar o banco na configuração padrão. O `clamscan` sob demanda gasta 1 GB e 16 s de carga a cada execução. A Lite tem 2 GB e já usa cerca de 1,1 GB com Xfce e Chromium. O bloqueio ao abrir (`clamonacc`) depende de `CONFIG_FANOTIFY_ACCESS_PERMISSIONS`, que o kernel do Debian 13 tem ligado, mas o bloqueio não foi provado em máquina real.

Os editais costumam comprar "antivírus" com licença paga. O PPSI 2.0 trata o tema como política de defesas contra malware, com base no CIS v8 e na ISO/IEC 27002 8.7.

## Decisão
1. **O antivírus fica onde o arquivo passa:** no servidor de arquivos SMB (Samba `vfs_virusfilter` com `clamd`), no gateway de e-mail (milter ou rspamd com ClamAV) e na varredura de pendrive ao montar.
2. **A estação Lite não roda `clamd` residente.** A varredura de pendrive e a varredura agendada da Lite usam o `clamd` do servidor do tenant (`clamdscan --stream`) por rede restrita. Sem servidor, a Lite não varre e registra que não varreu.
3. **As estações Comum e Escolar também não têm residente por padrão.** Elas usam `clamdscan --stream` contra o `clamd` do servidor, o que ainda precisa ser provado em VM. O `clamd` com `clamonacc` é opção de perfil de risco, com `ConcurrentDatabaseReload no`, e só depois de provado o bloqueio em kernel Debian.
4. **As assinaturas vêm de um espelho por consórcio ou tenant**, mantido com `cvdupdate` ou `freshclam`. Só o espelho acessa a CDN da Talos. Os clientes usam `PrivateMirror` e o `freshclam` verifica a assinatura de cada `.cvd`.
5. **No Windows, a Beta usa o Microsoft Defender Antivirus** que vem no sistema e o configura por GPO no `estacao/kit-windows`. O ClamWin não entra. O Defender for Endpoint, que é pago, não entra.
6. **Regras YARA** só entram de coleções com licença livre (BSD, MIT, GPL ou DRL 1.1 com atribuição). A Elastic License 2.0 fica fora.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono (D36). O dono pode revê-la a qualquer momento. Dependem de prova: bloqueio do `clamonacc` em kernel Debian, `clamdscan --stream` para o servidor em VM (Lite, Comum e Escolar) e varredura de pendrive FAT/exFAT.

## Consequências
- A Lite fica sem custo de RAM. O servidor do tenant ganha cerca de 1 GB por `clamd`, e o mesmo `clamd` pode atender SMB, pendrive e e-mail se ficarem na mesma máquina.
- A detecção depende da rede até o servidor. Sem rede, o pendrive é varrido ao voltar a conexão ou fica bloqueado, conforme o perfil. O USBGuard continua decidindo se o dispositivo entra.
- O `clamd` por TCP não tem autenticação nem TLS. A porta só abre para a rede do órgão (nftables), por VPN ou por túnel TLS.
- A Beta passa a acompanhar a política de EOL da Talos. Patch antigo pode perder acesso às assinaturas, e o Debian estável recebe assinaturas sem teste de falso positivo.
- O auditor recebe uma política escrita de defesa contra malware, com evidência por camada no painel, em vez de "produto antivírus instalado em cada máquina". Edital que exija produto em cada estação vira justificativa técnica e conversa com o TCE.
- O laboratório mostrou que as assinaturas oficiais detectam o EICAR e o EICAR dentro de ZIP. A taxa de detecção de malware real não foi medida e não se mede com o EICAR.
