# Plano — identidade/identidade-na-estacao

## 1. Arquitetura

```
Pacote do tenant (assinado) ──► agente de pull ──► /etc/beta/identidade.yaml (renderizado)
                                         │
Primeiro boot (instalador) ──► beta-identidade-ingresso.service (uma vez)
                                         │  realmd + adcli (UCS, Samba AD, AD) | ipa-client-install (FreeIPA)
                                         ▼
   /etc/sssd/sssd.conf  +  /etc/krb5.conf  +  PAM (mkhomedir)  +  sudoers.d/beta
                                         │
Login gráfico/console ──► PAM ──► SSSD ──► LDAP/Kerberos do diretório (ou cache offline)
```

- **Parametrização.** O pacote do tenant traz o bloco `identidade` (contrato de `identidade/servidor-de-identidade`). Um renderizador do pacote gera `sssd.conf`, `krb5.conf` e regras de `sudo`. Se o pacote ainda não existe (primeiro boot), o ingresso descobre o domínio por DNS SRV (`realm discover`).
- **Ingresso único.** Uma unidade systemd de uma só execução faz o ingresso e se desativa em seguida. Falha vira evento no relato do agente de pull, e a estação segue utilizável com a conta de emergência.
- **Grupos como papéis.** O SSSD entrega os grupos `beta-*` e `sec-*`. `sudoers.d/beta` concede `sudo` a `%beta-ti` e `%beta-suporte`. Os perfis de desktop e navegador por secretaria são aplicados pelo pacote conforme o grupo (`estacao/politicas-da-estacao`).
- **Arquivos.** Compartilhamento SMB com Kerberos (`cifs` com `sec=krb5` por automount), sem armazenar senha.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Manutenção |
|---|---|---|---|
| SSSD | PAM/NSS, cache offline, grupos | GPL-3.0+ | Baixa. Vem da distro |
| realmd + adcli | Descoberta e ingresso em UCS, Samba AD e AD | LGPL-2.1+ / LGPL | Baixa |
| `ipa-client` / ansible-freeipa | Ingresso no FreeIPA com OTP | GPL-3.0 | Baixa |
| MIT Kerberos (`krb5-user`) | Tíquetes e SSO em SMB | MIT | Baixa |
| `cifs-utils` + automount | Arquivos SMB com Kerberos | GPL-3.0 | Baixa |
| `pam_mkhomedir` / `oddjob-mkhomedir` | Criar home no primeiro login | GPL / BSD | Baixa |
| Cliente do mecanismo de login com Entra e Google via Keycloak | Entra e Google, suportado (a definir em `identidade/servidor-de-identidade`, §3.9) | Conforme o mecanismo | A definir |
| Himmelblau | Apoio para Entra, se escolhido | GPL-3.0 | Alta. Mantenedor pequeno |
| SSSD + Secure LDAP do Google | Apoio para Google, se escolhido | Serviço do Google | Baixa |
| `pam_pkcs11` / SSSD smartcard | ICP-Brasil (depende de outra spec) | LGPL / GPL | Média |

Tudo vem da base da distro e não tem custo (ADR `produto/custo-zero-de-licenca`). Nenhum código novo, só configuração, modelos e testes (ADR `produto/desenvolver-o-minimo`). Os nomes exatos dos pacotes dependem da base escolhida em `estacao/base-da-distro`, ainda proposta. Em imagem imutável (`estacao/imutavel-preferido`), tudo isso entra na imagem e só os arquivos de configuração mudam pelo pacote.

## 3. Contratos

**Consome, não define:** o bloco `identidade`, os claims, o vocabulário de grupos e os protocolos de `identidade/servidor-de-identidade` (seção 3 do plano daquela spec). O pacote e o `tenant.yaml` pertencem a `gestao/configuracao-como-codigo`.

**Arquivos desta spec:**

- `/etc/beta/identidade.yaml`: cópia renderizada e somente leitura do bloco `identidade`, usada pelas unidades e pelos testes. Não contém segredo.
- `/etc/sssd/sssd.conf` (modo 0600, dono root): `id_provider = ad` ou `ipa` ou `ldap`, `access_provider` por grupo, `cache_credentials = True`, `offline_credentials_expiration = <cache_offline_dias>`, `use_fully_qualified_names = False` (um domínio por estação), `enumerate = False`.
- `/etc/sudoers.d/beta` (modo 0440): `%beta-ti`, `%beta-suporte` com `sudo` registrado em log.
- Evento de relato ao agente de pull: `identidade.ingresso = ok|falha`, motivo e hora. Sem nome de usuário.
- Conta de emergência: usuário `beta-emergencia`, senha única por máquina gerada no ingresso e enviada ao cofre do tenant por canal autenticado. Fluxo definido em `gestao/configuracao-como-codigo` (classe B).

**Parâmetros por tenant:** `identidade.maquina.provedor`, `dominio`, `kerberos_realm`, `cache_offline_dias`, `mapeamento_grupos`. O valor padrão de `cache_offline_dias` (30) é uma proposta.

## 4. Decisões

ADRs referenciadas:

- `identidade/servidor-de-dominio-ucs`: o domínio padrão é o UCS, compatível com AD, e a estação o trata como AD no ingresso.
- `identidade/identidade-multiprovedor-keycloak`: o login da máquina vem do provedor de máquina, e o Keycloak cuida do login de aplicação.
- `estacao/imutavel-preferido`: configuração por arquivo no pacote, binários na imagem.
- `estacao/nenhuma-instalacao-sem-ti`: o usuário não instala pacote. Nada aqui exige instalação local.
- `produto/custo-zero-de-licenca`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`.

Escolhas locais:

- **L1.** Ingresso por unidade de execução única, e não por script manual. Falha reaplica no próximo ciclo do agente de pull.
- **L2.** Home local por padrão. O roaming fica fora do 1.0 por exigir manutenção contínua.
- **L3.** Sem GPO em Linux. As políticas vêm do pacote do tenant e valem igual para qualquer provedor.
- **L4.** `access_provider` por grupo: só entra quem pertence a `beta-*` do tenant. Evita que qualquer conta do diretório entre em qualquer estação.
- **L5.** Entra e Google são suportados e ativados por `identidade.maquina.login_nuvem`. Os módulos de apoio (Himmelblau, Secure LDAP) só entram na imagem se o perfil de uso do instalador os pedir (`estacao/instalador-e-provisionamento`).
- **L6.** O MFA da estação segue o provedor. Não se cria um mecanismo próprio.
- **L7.** O SSSD roda com o responder `ifp` (`services = nss, pam, ifp`) para que `sssctl domain-status` mostre o estado online e o DC. O `ifp` exige o pacote `sssd-dbus` (Debian, Fedora e AlmaLinux), instalado na camada comum das imagens. O custo de RAM do `ifp` ainda não foi medido.
- **L8.** `memcache_size_*` fica no padrão do SSSD até o dono decidir (pergunta 6 da spec): 60,9 MiB no padrão contra 33,5 MiB com valor 1.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Conta revogada ainda entra offline até o cache expirar | Documentar o intervalo, permitir cache menor em saúde e escola, e acionar bloqueio por política de rede e dispositivo se necessário (`seguranca/deteccao-e-resposta`) |
| Falha de DNS impede o ingresso | Teste de SRV no pipeline do tenant. Conta de emergência e novo ciclo de ingresso no agente de pull |
| Senha de ingresso ou de emergência vaza | OTP no FreeIPA, conta delegada no UCS e no Samba AD, segredo no cofre, nunca na imagem |
| SSSD pesado em 2 GB | Medir (CA10), `enumerate = False`, limite de `memcache`, ajustar caches |
| Himmelblau sem mantenedor | Só entra como apoio. O mecanismo principal usa a conta no domínio provisionada pelo Keycloak |
| Mudança de base (Debian, Fedora bootc, Alma) altera pacotes | Camada fina de configuração, testes por base no pipeline |
| Reconfiguração errada impede todos os logins | Teste de VM antes de promover o pacote, rollback do pacote, conta de emergência |

## 6. Estratégia de teste

1. **Estáticos:** validação do bloco `identidade` contra o esquema, verificação de `sssd.conf` e `krb5.conf` renderizados (`sssctl config-check`).
2. **VM efêmera de ponta a ponta:** imagem real, pacote de tenant de teste, servidor de domínio de teste (UCS e Samba AD). Cobrem ingresso, login, grupos e `sudo`, cache offline com a rede cortada, revogação, SMB com Kerberos e criação do home.
3. **Variações:** FreeIPA com OTP, AD Microsoft de teste, OpenLDAP. Entra e Google pelo mecanismo escolhido em `identidade/servidor-de-identidade`, e Himmelblau e Secure LDAP só se forem escolhidos como apoio.
4. **Mutação:** quebrar de propósito o mapeamento de grupos e confirmar que o pipeline falha.
5. **Medição:** PSS do SSSD em máquina real de 2 GB e de 4 GB, junto da medição de agentes de `gestao/beta-control-uem` (`laboratorio/laboratorio-e-benchmarks`).
