# Tarefas — identidade/identidade-na-estacao

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 0: prova de conceito e medição

- [ ] T1 Ingressar uma VM Debian de teste no servidor de domínio de teste (UCS e Samba AD) com `realmd` e SSSD. Resultado: `id usuario` mostra os grupos e o login gráfico funciona. Depende de T1 de `identidade/servidor-de-identidade`. Parcial: Samba AD e `id` com grupos provados em contêiner; falta o login gráfico e o UCS.
- [ ] T2 Medir o PSS do `sssd` e dos filhos em repouso, em contêiner e depois em máquina de 2 GB. Resultado: valor registrado e comparado à meta de 30 MB. [humano] fornecer ou ligar a máquina real de 2 GB (#55). Parcial: em contêiner, 60,9 MiB no padrão e 33,5 MiB com `memcache_size_* = 1`, sem o `ifp`.
- [x] T3 Testar o login offline: desligar o servidor de domínio, logar com usuário já conhecido e com usuário novo. Resultado: comportamento descrito em CA3. Feito no laboratório Samba AD (seção 4.1 da spec).
- [x] T4 Medir o intervalo de revogação: desativar a conta e registrar quando a estação (online e offline) passa a recusar. Resultado: tabela de tempos para o runbook. Feito no laboratório Samba AD (seção 4.1 da spec).

## Fase 1: configuração por código

- [x] T5 Renderizador de `sssd.conf`, `krb5.conf` e `sudoers.d/beta` a partir do bloco `identidade`. Resultado: mesma entrada gera os mesmos bytes, validado por `sssctl config-check`. Feito em `config/renderizadores/identidade.py`, com `config-check` sem problemas no laboratório Samba AD, incluindo o responder `ifp` e o pacote `sssd-dbus`.
- [ ] T6 Unidade systemd de ingresso único, com descoberta por SRV quando não há pacote. Resultado: VM nova ingressa sozinha (CA1).
- [ ] T7 Mapeamento de grupos `beta-*` e `sec-*` para `sudo`, perfil e navegador. Resultado: CA5 verde. Parcial: `sudo` por grupo provado no laboratório Samba AD; faltam perfil e navegador por secretaria.
- [ ] T8 Conta de emergência com senha única por máquina e envio ao cofre. Resultado: CA6 verde. [humano] decidir quem custodia o cofre (órgão, consórcio, Fundação).
- [ ] T9 Automount SMB com Kerberos e criação do home no primeiro login. Resultado: CA7 verde.
- [ ] T10 Evento de relato do ingresso para o agente de pull, sem nome de usuário. Resultado: evento aparece no relatório da máquina.

## Fase 2: provedores

- [ ] T11 Cenário FreeIPA com OTP de ingresso e OTP de login. Resultado: CA2 e CA8 (parte OTP) verdes.
- [ ] T12 Cenário AD Microsoft de teste. Resultado: matriz atualizada. [humano] fornecer acesso a um AD de teste ou licença de avaliação gratuita.
- [ ] T13 Cenário OpenLDAP legado, com TLS e política de bloqueio. Resultado: login funciona e LDAP sem TLS é recusado.
- [ ] T14 Login com Entra pelo mecanismo escolhido em `identidade/servidor-de-identidade`, com perda de rede e revogação. Resultado: CA9 verde para Entra. [humano] criar o tenant e o aplicativo de teste no Entra.
- [ ] T15 Login com Google pelo mecanismo escolhido, com perda de rede e revogação. Resultado: CA9 verde para Google. [humano] fornecer a conta de teste do Google (se o mecanismo for o Secure LDAP, uma edição que o inclua, sem comprar licença nova).

## Fase 3: pipeline e publicação

- [ ] T16 Teste de VM efêmera de ponta a ponta no pipeline (ingresso, grupos, offline, revogação). Resultado: CA11 verde, incluindo o teste de mutação.
- [ ] T17 Teste do mesmo roteiro em cada base finalista (`estacao/base-da-distro`). Resultado: tabela por base.
- [ ] T18 Runbook: ingresso que falhou, trocar senha de emergência, mudar o domínio, revogar uma máquina. Resultado: documento testado no laboratório.
- [ ] T19 [humano] O dono decide o padrão de cache offline, e se o home em escola e saúde é local ou em compartilhamento. Resultado: decisões registradas na issue #4 ou #16 e nos parâmetros do esquema.
- [ ] T20 Integrar a medição de RAM do SSSD à tabela de orçamento das edições (`estacao/edicoes-e-ambiente-grafico`). Resultado: tabela atualizada.
