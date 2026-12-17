# ESTUDO: laboratório de identidade (Samba AD + estação + Keycloak)

Ambiente: macOS arm64, Docker Desktop (8 GB). Samba 4.22.11 (Debian 13), SSSD 2.10.1 e adcli/realmd (Debian 13), Keycloak 26.4.7, keycloak-config-cli 6.6.0 (imagem `-26.5.5`, a mais próxima de 26.4 com tag publicada). Tudo em arm64, sem emulação. Os scripts `scripts/01` a `08` reproduzem cada resultado abaixo.

## Atualização: defeitos 1 e 2 corrigidos e reprovados

Os achados 1 e 2 (mapper de `username` e `mapeamento_grupos`) foram corrigidos em `config/renderizadores/keycloak.py` e o renderizador de identidade foi para `config/renderizadores/identidade.py` (estudo em `config/renderizadores/ESTUDO.md`). Reexecução no laboratório, sem o mapper manual: 14 usuários importados, 0 falhas; grupos batem com o AD; `tipref.so` (só `TI-Prefeitura`) recebe `beta-ti`; `05-testes-estacao.sh` com o renderizador novo repetiu T3 e T4 (offline 1ª tentativa 6,4 s, revogação online 3,6 s, offline até recusa 4,9 s); `sssctl domain-status` responde com o `ifp` ligado. `SEM_MAPPER_USERNAME=1` agora remove o mapper do realm gerado, para reproduzir a falha antiga. O achado 4, 5 e 6 já estavam no renderizador.

## Provado (comando e resultado)

| Item | Resultado |
|---|---|
| DC (`01`) | Samba AD DC no ar em cerca de 18 s, DNS interno (SRV `_ldap._tcp`, A do DC e do domínio, zona reversa com PTR), LDAPS com certificado de SAN do domínio. |
| Diretório (`02`) | 14 grupos (`beta-*`, `sec-*`, `org-gabinete`, `TI-Prefeitura`, `Servidores`), 9 usuários de teste e 2 contas de serviço. |
| CA9, conta delegada (`02`) | `ms-DS-MachineAccountQuota=0`. `svc-ingresso` tem `CreateChild computer` só em `OU=Estacoes` (mais leitura/escrita de propriedades e redefinição de senha nos computadores filhos). Ingressou a `EST01` com `realm join --computer-ou`. Recusas medidas: usuário comum (`ana.ti`) tentando ingressar na mesma OU; `svc-ingresso` ingressando fora da OU (`CN=Computers`); `svc-ingresso` criando usuário e criando grupo (`insufficient access rights`). Nenhum computador sobrou dessas tentativas (`samba-tool computer list`: `DC1$`, `EST01$`). |
| T1 | `id ana.ti` mostra `beta-ti`, `ti-prefeitura`, `sec-administracao`, `beta-servidor`. `getent group beta-ti` e `getent passwd` respondem. Falta o login gráfico (ver abaixo); o login foi feito pela pilha PAM com `pamtester login` (`authenticate`, `acct_mgmt`, `open_session`). |
| T5 | Os arquivos do renderizador foram aplicados na estação: `sssctl config-check` sem problemas (0), `visudo -cf` ok, `pam-auth-update --enable beta-mkhomedir` insere `pam_mkhomedir.so umask=0077` em `common-session`. |
| T7 | `sudo -l` com senha: `ana.ti` (beta-ti), `bruno.suporte` (beta-suporte) e `tipref.so` (só `TI-Prefeitura`, em minúsculas no SSSD) têm `(ALL : ALL) ALL`. `carla.saude` (beta-servidor), `eva.estagio` (beta-estagiario) e `diego.gabinete` (org-gabinete, beta-gestor) recebem "may not run sudo". |
| T9 | Home criado no primeiro login com dono do usuário e modo `0700` (seis homes conferidos; `eva.estagio` apagado e refeito). O automount SMB com Kerberos da T9 **não** foi testado, só o home local. |
| T3 e T4 | Tabelas abaixo. |
| Keycloak (#65) | Realm `beta-3106705` importado com `IMPORT_VARSUBSTITUTION_ENABLED=true`. `testLDAPConnection` = 204 (bind e LDAPS com `KC_TRUSTSTORE_PATHS`). Sincronização completa: 14 usuários importados, 0 falhas; grupos: 12 atualizados. `07` compara os grupos de cada usuário na API admin com os membros diretos no AD: os 8 usuários com grupo batem exatamente. |

### T3: login offline (DC parado com `docker stop`)

| Caso | Resultado |
|---|---|
| Usuário conhecido (logou online antes), senha certa, 1ª tentativa offline | aceito em 6,1 s (SSSD descobre que está offline) |
| Mesmo usuário, 2ª tentativa | aceito em 0,1 s |
| Conhecido, senha errada | recusado em 2,6 a 3,7 s |
| Usuário novo (nunca visto), senha certa | recusado em 2,8 a 3,6 s; `id` não resolve |
| `id` de conhecido e `sudo` de `ana.ti` offline | funcionam (grupos vêm do cache) |
| DC volta; usuário novo volta a logar | 52 a 64 s depois (o SSSD só reconecta após `offline_timeout`, 60 s por padrão) |
| Mensagem do PAM offline | "Authenticated with cached credentials, your cached password will expire at" 14 dias depois: confirma que `offline_credentials_expiration = 14` da seção `[pam]` vale. |

Duas medições saíram fora do padrão (214 s e 492 s) na primeira rodada, com o Mac em carga alta (load 10 a 14). Não se repetiram em duas rodadas seguintes e não as uso.

### T4: tempo de revogação

| Caso | Tempo |
|---|---|
| Online: `samba-tool user disable` até a primeira recusa | 3,0 a 4,0 s, que é a duração de uma tentativa recusada. Nenhum aceite depois da desativação (o KDC responde "Client's credentials have been revoked"). |
| Online: `id` do usuário desativado | continua resolvendo (identidade em cache; o acesso é barrado pela autenticação, não pela resolução) |
| Offline (estação isolada da rede), conta já desativada no DC | continua aceita pelo cache (0,1 a 0,3 s) |
| Offline: volta da rede até a recusa | 5,4 a 8,8 s (1 a 2 aceites com sondagem de 2 s) |

O pior caso real offline é o tempo até a máquina voltar à rede, limitado pelos 14 dias da expiração do cache. Isso é o que o runbook deve dizer.

### RAM (`08`, em repouso após os testes)

| Componente | Medida |
|---|---|
| SSSD (5 processos, soma de PSS por `smem`) | **60,9 MiB** com os padrões. `sssd_nss` sozinho tem 36 MiB, por causa dos arquivos de memcache (`/var/lib/sss/mc`: 8 + 7 + 11 + 7 MB). |
| SSSD com `memcache_size_{passwd,group,initgroups,sid} = 1` | **33,5 MiB**. Login e `id` continuaram funcionando. Perto da meta de 30 MB do plano. |
| Samba AD DC | 278 MiB no cgroup (159 MiB anônimos), com 14 usuários e 14 grupos. |
| Keycloak 26.4.7 (`start-dev`, H2) | 682 MiB no cgroup (617 MiB anônimos); RSS do java 653 MB. |

Limite: medido em contêiner arm64 e não em máquina de 2 GB (T2 continua `[humano]`, #55). O `smem` conta páginas de arquivo mapeado; o valor do SSSD vale como teto.

## Achados que mudam o desenho

1. **O realm do Keycloak gerado não importa usuários.** `config/renderizadores/keycloak.py` não emite o mapper de `username` (`sAMAccountName`). Sem ele o Keycloak não pede o atributo ao AD e todo usuário falha com "User returned from LDAP has null username" (14 de 14 falhas). O laboratório acrescenta o mapper ao realm em `scripts/06-keycloak.sh` (com `SEM_MAPPER_USERNAME=1` se reproduz a falha). A correção pertence a `config/renderizadores/keycloak.py` (spec `gestao/configuracao-como-codigo`).
2. **`mapeamento_grupos` não chega ao Keycloak.** `tipref.so`, membro só de `TI-Prefeitura`, tem sudo na estação e nenhum grupo no Keycloak (o filtro do mapper é `beta-*`, `sec-*`, `org-*`). Já estava anotado como lacuna; agora está medido.
3. **O DN de bind não é `CN=<sAMAccountName>`.** `samba-tool user create` nomeia o objeto por nome e sobrenome. `BETA_LDAP_BIND_DN` precisa do DN real; o laboratório o lê do DC. Vale para o runbook do Keycloak.
4. **`config_file_version = 2` na seção `[sssd]` é rejeitado pelo SSSD 2.10.1** (`sssctl config-check`: "not allowed in section 'sssd'"). Removido do renderizador.
5. **O pam-config precisa ir para `/usr/share/pam-configs/`**, não `/etc/pam-configs/`: o `pam-auth-update` só lê o primeiro. Corrigido no renderizador.
6. **`sudo_provider = none` evita um aviso** do `sssd_be` sobre `ldap_sudo_search_base` (varre o diretório inteiro atrás de `sudoRole`). Acrescentado ao renderizador.
7. **Samba em contêiner no Docker Desktop não grava `security.NTACL`.** O provisionamento falha no ACL do sysvol. A solução é `posix:eadb = /var/lib/samba/eadb.tdb` (já em `dc/entrada.sh`). Não vale para um DC de produção, que usa disco com xattr.
8. **O `adcli` resolve o IP do DC por DNS reverso antes do Kerberos.** Sem zona reversa, o ingresso falha com "Server not found in Kerberos database". O laboratório cria a zona e o PTR; um AD real já tem. O DNS embutido do Docker responde o PTR com o nome do contêiner, então o resolvedor da estação aponta direto ao DC.
9. **O KDC não aparece no `krb5.conf` do DC**, só a estação usa `dns_lookup_kdc`. Sem efeito aqui.
10. Os nomes de grupo chegam em minúsculas no SSSD (`ti-prefeitura`, `servidores`). O sudoers do renderizador com `%TI-Prefeitura` funcionou mesmo assim (provado com `tipref.so`).
11. Offline, o `id` mostrou um grupo (`beta-servidor`) como SID em um teste; os nomes dos grupos só ficam completos se o cache os resolveu por nome antes. Observado uma vez, não investigado.

## Não rodou ou não foi provado

- **Login gráfico** (T1): não há sessão gráfica no contêiner. `[humano]` ou VM.
- **Automount SMB com Kerberos** (T9): só o home local foi testado.
- **Expiração do cache em 14 dias**: o valor foi lido pelo SSSD (mensagem do PAM), mas o dia 15 não foi simulado.
- **`sssctl domain-status`** só funciona com o responder `ifp` (pacote `sssd-dbus`). Agora o renderizador o habilita; o custo de RAM do `ifp` não foi medido, e as medidas de RAM acima são da configuração sem `ifp`.
- **Login pelo Keycloak** (fluxo de senha do usuário do AD): só sincronização e grupos.
- **Entra, gov.br e demais provedores** do realm: segredos fictícios, sem teste.
- **Medição em máquina de 2 GB** (T2) e **teste de mutação** (T16).
- Um "su: Permission denied" apareceu uma vez no teste de sudo offline da primeira rodada (antes de o teste passar a incluir `acct_mgmt`); não se repetiu.

## Sugestões de ajuste às specs e ao código

- `config/renderizadores/keycloak.py`: emitir o mapper `username`; aplicar ou documentar `mapeamento_grupos`.
- `identidade/identidade-na-estacao`: acrescentar `memcache_size_* = 1` ao orçamento de RAM (60,9 para 33,5 MiB) e decidir se vira padrão (T20); registrar que o pior caso de revogação offline é o tempo de volta à rede.
- `render_identidade.py` deve virar `config/renderizadores/identidade.py` (já sugerido antes).

## Limpeza

Contêineres `beta-ident-dc`, `beta-ident-estacao` e `beta-ident-keycloak` ficam **parados**, não removidos, junto com a rede `beta-ident-rede`, o volume `beta-ident-dc-dados` e as imagens `beta-ident-dc:lab`, `beta-ident-estacao:lab` e `adorsys/keycloak-config-cli:6.6.0-26.5.5` (193 MB), para reproduzir sem rebuild. A imagem `quay.io/keycloak/keycloak:26.4` já existia, é compartilhada, e não é minha. Senhas ficam em `/tmp/beta-ident-estado` (fora do repositório).
