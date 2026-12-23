# Plano — identidade/servidor-de-identidade

## 1. Arquitetura

```
                     Provedores de origem (por tenant)
   AD Microsoft ─┐   Entra ID ─┐   Google ─┐   SAML/OIDC genérico ─┐   gov.br (cidadão)
                 │             │           │                        │        │
                 ▼             ▼           ▼                        ▼        ▼
          ┌───────────────────────────────────────────────────────────────────────┐
          │ Keycloak (1 realm por tenant): corretor de identidade + federação LDAP │
          │ SSO OIDC/SAML → aplicativos (Dokploy, portal, painel, BETA Control)    │
          └───────────────▲───────────────────────────────────────────────────────┘
                          │ LDAP(S) leitura + Kerberos/SPNEGO
          ┌───────────────┴──────────────┐
          │ Servidor de domínio do tenant │  UCS (padrão, a validar em PoC)
          │ (provedor de máquina)         │  ou Samba AD (alternativa) | FreeIPA | OpenLDAP | AD existente
          └───────────────▲──────────────┘
                          │ Kerberos, LDAP, DNS SRV
                 Estação Beta (SSSD)  → spec identidade/identidade-na-estacao
```

Em diagrama (duas camadas: login da máquina e login de aplicação):

```mermaid
flowchart BT
  EST["Estação Beta (SSSD)"]
  DOM["Servidor de domínio: UCS ou Samba AD"]
  KC["Keycloak (um realm por tenant)"]
  ORI["Provedores de origem: AD, Entra, Google, SAML/OIDC, gov.br"]
  APP["Aplicativos: Dokploy, portal, painel, BETA Control"]
  EST -->|"Kerberos, LDAP, DNS SRV"| DOM
  KC -->|"LDAP(S) leitura, conta de serviço"| DOM
  ORI -->|"federação"| KC
  KC -->|"SSO OIDC e SAML"| APP
  EST -.->|"login da máquina com Entra ou Google passa pelo Keycloak"| KC
```

- **Dois níveis.** O diretório atende o login da máquina (Kerberos, LDAP, DNS SRV, SMB). O Keycloak atende o login de aplicação (OIDC e SAML) e faz a ponte para provedores de nuvem. O Keycloak lê o diretório por uma conta de serviço somente leitura.
- **Provedores de nuvem.** Entra e Google entram no Keycloak como IdP externo. O login da máquina com Entra e Google é **suportado** e passa pelo Keycloak. O mecanismo é escolhido na PoC entre os candidatos do §3.9.
- **Montagem por código.** O `tenant.yaml` (contrato em `gestao/configuracao-como-codigo`) escolhe diretório, provedores e realm. Os módulos OpenTofu (versão 1.0, junto da edição servidor) criam as VMs, o Ansible instala e configura o servidor de domínio, e o keycloak-config-cli aplica o realm. Tudo roda no pipeline do tenant. Uma instância de servidor de domínio por prefeitura.
- **Sem peça nova de código.** A Beta escreve configuração, módulos e testes. Nenhum serviço próprio é criado (ADR `produto/desenvolver-o-minimo`).

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Manutenção contínua | Observação |
|---|---|---|---|---|
| **UCS** (Univention Corporate Server/Nubus), edição gratuita | Servidor de domínio padrão: diretório LDAP, Samba como DC compatível com AD, Keycloak integrado desde a 5.2, portal e App Center | AGPL-3.0 no código próprio, base Debian com licenças mistas | A medir na PoC. Menor que montar as peças à mão (o diretório, o Samba e o SSO já vêm integrados) | Primeira opção, pendente da PoC de 2 semanas. Termos para vários tenants não verificados. Evolução gira em torno do Nubus |
| Samba AD DC | Alternativa se o UCS reprovar: diretório, Kerberos, DNS interno, GPO, SMB | GPL-3.0 | Média. É a peça mais delicada (DNS, replicação, nome de domínio) | Automatizada por Ansible. Domínio em subdomínio dedicado (Samba Wiki, "Active Directory Naming FAQ") |
| FreeIPA | Diretório alternativo "só Linux" (HBAC, sudo central, OTP, CA) | GPL-3.0 | Média | Domínio DNS exclusivo, sem confundir com AD |
| OpenLDAP / 389-ds | Só legado a federar | OpenLDAP Public License / GPL-3.0 | Baixa, porque a Beta não opera | Sem Kerberos por padrão |
| Keycloak | SSO, corretor, federação | Apache-2.0 | Média. Atualizações de versão | Um por tenant ou um mínimo como corretor |
| keycloak-config-cli | Aplicar realm declarativo | Apache-2.0 | Baixa | Substituição de variáveis (`$(env:...)`) mantém segredo fora do Git |
| Provider OpenTofu `keycloak/keycloak` | Alternativa ao config-cli para realm | Apache-2.0 (confirmado em 16/12/2026; v5.11.0, mantido pela organização Keycloak) | Baixa | Provado no laboratório de `alicerce/infra`. O config-cli segue como alternativa |
| Himmelblau | Candidato de apoio ao login de máquina com Entra (§3.9) | GPL-3.0 | Alta (projeto pequeno) | Só entra se a PoC o escolher. Sem apoio oficial da Microsoft |
| Google Secure LDAP | Candidato de apoio ao login de máquina com Google (§3.9) | Serviço do Google | Baixa | Só nas edições do Google que o incluem |
| FreeIPA com IdP externo (OAuth 2.0, fluxo de dispositivo) | Candidato ao login de máquina com Entra e Google via Keycloak (§3.9) | GPL-3.0 | Média | Suporte do SSSD e do FreeIPA a Keycloak como IdP **não verificado**. Só no cenário FreeIPA |
| oauth2-proxy | Proxy de autenticação para sistema web legado | MIT | Baixa | Só quando o legado não fala OIDC/SAML |

Custo zero: todos os componentes do caminho padrão são livres e sem assinatura (ADR `produto/custo-zero-de-licenca`). Os custos de provedores de nuvem (Entra Domain Services, edição Google com Secure LDAP) pertencem ao órgão e são listados no tenant (R10).

## 3. Contratos (esta spec é a dona)

Versão do contrato: `beta.identidade/v1`. Mudança incompatível cria `v2` e um guia de migração. As specs consumidoras só referenciam esta seção.

### 3.1 Realms

- Nome do realm: `beta-<ibge>` para município. Para outras esferas, `beta-<slug-do-orgao>`. O valor vem de `tenant.yaml` (`identidade.realm`), derivado de `ibge` ou `orgao`.
- O realm `master` só tem administradores da plataforma. Nunca contém usuário de órgão.
- Clientes OIDC padrão por realm: `beta-portal`, `beta-painel` (painel de configuração), `beta-control` (UEM), `app-<nome>` (um por aplicativo do Dokploy). Todo cliente usa authorization code com PKCE S256, `state` e `nonce`, e URI de redirecionamento fixa (sem curinga).
- Sessões: tempo máximo e ociosidade configuráveis por tenant. Padrão proposto: 8 h de sessão ociosa de 30 min (a validar com `setores/*`).
- Eventos de login e de administração ficam ligados, com exportação ao log do tenant.

### 3.2 Protocolos

| Uso | Protocolo | Regra |
|---|---|---|
| Login da máquina | Kerberos 5; LDAP sobre TLS (636 ou StartTLS); DNS SRV (`_kerberos._tcp`, `_kerberos._udp`, `_ldap._tcp`, `_kpasswd._udp`) | LDAP sem TLS é proibido. Realm Kerberos em maiúsculas do domínio |
| Arquivos e impressão | SMB com Kerberos | Fora do contrato de login, só consome |
| Login de aplicação | OIDC (preferido), SAML 2.0 (legado) | Sem OAuth implícito. Sem senha direta (password grant) |
| Cidadão | OIDC com gov.br como IdP externo no Keycloak | Somente para cidadão |
| Federação Keycloak → diretório | LDAP(S) com conta de leitura; Kerberos/SPNEGO opcional | Conta de serviço com privilégio mínimo |

### 3.3 Atributos do usuário

Origem (diretório ou provedor) → atributo canônico Beta. O Keycloak faz o mapeamento por mapper. O contrato proíbe acrescentar atributos pessoais sem revisão de `gestao/inventario-auditoria-lgpd`.

| Atributo canônico | Origem AD/LDAP | Obrigatório | Observação |
|---|---|---|---|
| `uid` | `sAMAccountName` / `uid` | Sim | Login. Minúsculas, sem espaços, único no tenant |
| `mail` | `mail` | Sim | Institucional |
| `displayName` | `displayName` | Sim | |
| `givenName`, `sn` | `givenName`, `sn` | Sim | |
| `employeeNumber` | `employeeID` / `employeeNumber` | Não | Matrícula. Útil para RH. Não identifica a pessoa fora do órgão |
| `beta_secretaria` | Grupo `sec-*` ou `department` | Sim, para servidor | Slug da secretaria (`saude`, `educacao`) |
| `beta_tenant` | Constante do realm | Sim | Igual a `identidade.realm` |

Não entram por padrão: CPF, data de nascimento, telefone pessoal, endereço. O CPF só existe no fluxo do cidadão (gov.br) e só nos aplicativos que o exigirem por lei, com decisão registrada na política de dados.

### 3.4 Claims dos tokens OIDC

| Claim | Valor |
|---|---|
| `sub` | Identificador estável do Keycloak. Não é e-mail |
| `preferred_username` | `uid` |
| `email`, `email_verified` | `mail` |
| `name` | `displayName` |
| `beta_tenant` | Realm do tenant |
| `beta_secretaria` | Slug da secretaria |
| `groups` | Lista dos grupos Beta do usuário (nomes do §3.5, sem caminho) |
| `acr`, `amr` | Nível e método de autenticação (senha, TOTP, WebAuthn, certificado) |

SAML usa os mesmos nomes como atributos. O contrato de claims é validado por teste (CA5).

### 3.5 Vocabulário de grupos e papéis

Dois tipos de grupo, ambos criados no diretório do tenant (ou sintetizados pelo Keycloak a partir de grupos de Entra e Google).

**Papéis padrão** (prefixo `beta-`):

| Grupo | Significado | Quem consome |
|---|---|---|
| `beta-servidor` | Servidor público comum. Perfil padrão da secretaria | Estação, apps |
| `beta-gestor` | Chefia. Aprova pedidos de baixo risco da secretaria | Painel (`gestao/configuracao-como-codigo`) |
| `beta-ti` | Equipe de TI do órgão. `sudo` na estação e papel de operador no UEM | Estação, BETA Control |
| `beta-estagiario` | Perfil restrito (sem exceções, sem instalação) | Estação |
| `beta-admin-tenant` | Administração do tenant (responsável do órgão). Aprova pedidos de risco alto | Painel, Keycloak |
| `beta-suporte` | Operador do consórcio ou da Fundação, com acesso delegado e registrado | UEM, painel, estação (sudo sob auditoria) |
| `beta-auditor` | Leitura de relatórios e logs (controladoria, encarregado) | BETA Control, relatórios |

**Grupos de secretaria:** `sec-<slug>` (ex.: `sec-saude`, `sec-educacao`). O slug é o mesmo usado em `tenant.yaml` (`secretarias.<slug>.grupo_ldap`). Perfis de software e navegador são atribuídos por esses grupos, não por pessoa.

**Mapeamento:** `tenant.yaml` traz `identidade.mapeamento_grupos`, que liga grupos nativos do provedor aos grupos Beta. Exemplo: grupo `TI-Prefeitura` do AD → `beta-ti`; grupo do Entra com ID tal → `beta-servidor`. O órgão pode acrescentar papéis próprios com prefixo `org-`. Eles não podem afrouxar os papéis `beta-*`. Grupo desconhecido não concede nada.

### 3.6 Bloco `identidade` do `tenant.yaml`

A posição e a validação do arquivo pertencem a `gestao/configuracao-como-codigo`. Este é o conteúdo do bloco.

```yaml
identidade:
  contrato: beta.identidade/v1
  realm: beta-3550308
  maquina:                       # provedor do login da máquina
    provedor: ucs                # ucs | samba-ad | freeipa | openldap | ad-existente
    dominio: ad.exemplo.sp.gov.br
    kerberos_realm: AD.EXEMPLO.SP.GOV.BR
    login_nuvem: entra           # nenhum | entra | google | entra+google (via Keycloak, §3.9)
    nivel_suporte: suportado     # derivado pelo esquema, não editável
    replicas: 1                  # 1 (porte P, com backup) | 2 ou mais (M e G)
  aplicacao:                     # provedores federados no Keycloak
    provedores:
      - { tipo: ldap, ref: maquina }
      - { tipo: entra, tenant_id: "…", segredo_ref: sops://identidade/entra-cliente }
      - { tipo: google, segredo_ref: sops://identidade/google-cliente }
    govbr: { habilitar: true, cliente_por: tenant }   # tenant | intermediario
  mfa: { aplicacao: [totp, webauthn], exigir_para: [beta-ti, beta-admin-tenant, beta-suporte] }
  mapeamento_grupos:
    beta-ti: ["TI-Prefeitura"]
    beta-servidor: ["Servidores"]
  cache_offline_dias: 30         # proposta; validar (ver identidade/identidade-na-estacao)
```

Regras entre campos (aplicadas no esquema): `govbr.habilitar` exige o Keycloak (que é sempre instalado); `nivel_suporte` é derivado do provedor; `exigir_para` só aceita grupos `beta-*` ou `org-*`; `segredo_ref` aponta para segredo cifrado (SOPS), nunca valor.

### 3.7 Provedores e nível de suporte

| Provedor de origem | Login de aplicação | Login da máquina | Nível proposto no 1.0 |
|---|---|---|---|
| UCS (padrão, a validar) | Keycloak integrado e federado | SSSD + realmd (domínio compatível com AD) | Suportado, se a PoC aprovar |
| Samba AD (alternativa) | Keycloak federa LDAP/Kerberos | SSSD + realmd | Suportado |
| AD Microsoft existente | Igual | Igual | Suportado |
| FreeIPA | Igual | SSSD + `ipa-client` | Suportado (opção "só Linux") |
| OpenLDAP / 389-ds | Keycloak federa | SSSD (LDAP, e Kerberos se existir) | Suportado com ressalva (TLS e política de bloqueio obrigatórios) |
| Entra ID | Keycloak corretor (OIDC/SAML) | Via Keycloak, mecanismo do §3.9 | Suportado (decisão do dono) |
| Google Workspace | Keycloak corretor (OIDC) | Via Keycloak, mecanismo do §3.9 | Suportado (decisão do dono) |
| SAML/OIDC genérico | Keycloak corretor | Não se aplica | Suportado por teste de conformidade por IdP |
| gov.br | Keycloak, OIDC | Não se aplica | Somente cidadão |

### 3.9 Login da máquina com Entra e Google, passando pelo Keycloak

Decisão do dono: suportado. Entra e Google não falam Kerberos nem LDAP próprio de forma geral (o Secure LDAP do Google só existe em algumas edições). O mecanismo exato é por isso escolhido na PoC (tarefa T3 e T19). Candidatos, em ordem de preferência:

1. **Conta no domínio provisionada pelo Keycloak.** O Keycloak (corretor) autentica na nuvem, e o servidor de domínio mantém a conta e os grupos (provisionamento por SCIM ou script). A senha da máquina é definida por fluxo do Keycloak (autoatendimento) e fica só no domínio. Duplica a identidade, mas mantém Kerberos, SMB e `sudo` iguais para todos os provedores. Custo operacional baixo.
2. **FreeIPA com IdP externo** (OAuth 2.0, fluxo de dispositivo) apontando para o Keycloak. Só vale no cenário FreeIPA. Suporte **não verificado**.
3. **Himmelblau** (Entra, direto) e **Secure LDAP do Google** (edições que incluem). Entram apenas onde o item 1 não couber, com a ressalva do mantenedor pequeno e do custo do órgão.

Todos passam pelo mesmo teste CA13 (perda de rede, revogação) e pelo mesmo vocabulário de grupos. Se nenhum cumprir sem custo extra, o resultado vai ao dono (pergunta 9 da spec).

Fonte da verdade com dois provedores: quando AD e Entra coexistem (híbrido), manda o AD local no cadastro e na senha, e o Entra é federado no Keycloak. Proposta, sujeita à pergunta 7 da spec.

### 3.8 Ingresso e contas de serviço

- UCS e Samba AD: conta de ingresso **delegada** (só pode criar objeto computador em uma OU e nada mais). FreeIPA: ingresso com **senha de uso único (OTP)** por máquina.
- Keycloak lê o diretório com conta de leitura. Escrita só se o órgão pedir (fora do 1.0).
- A custódia de todas essas contas é a classe B/A de segredos definida em `gestao/configuracao-como-codigo` (cofre do tenant, nunca no pacote nem na imagem).

## 4. Decisões

ADRs referenciadas:

- `identidade/servidor-de-dominio-ucs`: UCS como primeira opção de servidor de domínio, com PoC de 2 semanas e Samba AD + Keycloak como alternativa.
- `identidade/identidade-multiprovedor-keycloak`: Keycloak como corretor para Google, Entra, SAML, OIDC e LDAP.
- `servidores/edicoes-servidor-keycloak-dokploy`: edições Identidade e Aplicação.
- `gestao/tudo-como-codigo` e `gestao/opentofu-em-vez-de-terraform`: montagem por código.
- `produto/custo-zero-de-licenca`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`.
- `produto/politica-de-licencas-osi-fsf`: componentes críticos só OSI/FSF. Todos os do caminho padrão atendem.

Escolhas locais do plano:

- **L1.** O contrato pertence a esta spec e é versionado (`beta.identidade/v1`). As demais specs só o citam.
- **L2.** UCS é o servidor de domínio padrão sem legado (decisão do dono, delegada). Motivo: traz diretório, Samba compatível com AD e Keycloak já integrados, o que reduz a manutenção da equipe pequena. Gatilho de troca: reprovar qualquer critério da PoC (R16). Alternativa: Samba AD + Keycloak montados por Ansible e OpenTofu, com teste de restauração. FreeIPA continua opção só Linux.
- **L3.** Realm por tenant, em vez de "Organizations" (isolamento de chaves e políticas; reavaliar após teste).
- **L4.** Uma instância de UCS por prefeitura. Isso contorna a dúvida sobre multi-tenant nos termos da Univention, mas a PoC ainda confirma por escrito a permissão de a Fundação ou o consórcio operarem as instâncias. O hard fork do UCS só como seguro de último caso.
- **L5.** Um só mecanismo para aplicar o realm. O PoC escolhe entre keycloak-config-cli e provider OpenTofu. O outro não é mantido.
- **L8.** Módulos OpenTofu de identidade na 1.0: um módulo `identidade` com variantes `ucs` e `samba-ad`, e o mesmo contrato de saída (endereços, realm, segredos por referência).
- **L6.** Alta disponibilidade: porte P com uma instância mais backup e restauração testada. Portes M e G com duas réplicas do diretório. Keycloak em cluster só no porte G, e só se a medição exigir.
- **L7.** O 1.0 não opera o diretório de órgão que já tem AD. Ele só ingressa a estação e federa.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| UCS: termos de uso para consórcio, mudança de rumo da Univention (foco no Nubus), atualizações fora do nosso controle | PoC com leitura dos termos e confirmação escrita, versão fixada por tenant, canal piloto, saída documentada para Samba AD + Keycloak, hard fork só como último caso |
| Samba AD (alternativa) exige conhecimento fino e a equipe é 1 IA mais 1 a 2 pessoas | Módulo Ansible único, PoC com teste de restauração e de falha de DC, runbook no repositório, parceiro do consórcio para o porte M e G |
| DNS errado derruba Kerberos e login | Domínio em subdomínio dedicado, testes de SRV no pipeline, spec `servidores/dns-e-filtragem` define o resolvedor |
| Login de máquina com Entra e Google é suportado, mas depende de mecanismo que a PoC ainda deve provar | Candidato 1 (§3.9) usa só componentes do domínio e do Keycloak. Himmelblau e Secure LDAP só como apoio. Resultado de CA13 vai ao dono |
| Google sem Secure LDAP na edição do órgão | O candidato 1 não depende dele. Custos do órgão listados (R10) |
| Keycloak com atualização frequente quebra o realm | Versão fixada por tenant, teste de importação do realm em CI, canal piloto |
| Vazamento de segredo de federação | Segredos só no cofre (classe A de `gestao/configuracao-como-codigo`), varredura de segredo no CI, rotação trimestral |
| gov.br: cadastro por serviço trava o cronograma | Tarefa [humano] de cadastro em homologação no início, uso do ambiente de homologação enquanto isso |
| Multi-tenant: tenant vê dados de outro | Realm por tenant, teste de isolamento (CA4), conta de plataforma separada |
| Conta de ingresso com privilégio alto | Delegação mínima (CA9), OTP no FreeIPA |
| Servidor de identidade único no porte P | Backup externo, restauração medida, estação mantém login offline por cache |

## 6. Estratégia de teste

1. **Estáticos (PR):** esquema do bloco `identidade`, regras entre campos, varredura de segredos, `yamllint`/`jq` no realm exportado.
2. **Unidade de papel:** Molecule/Testinfra para o módulo do servidor de domínio (UCS e, se acionada a alternativa, Samba AD: DC sobe, SRV responde, usuário de teste autentica por `kinit`) e para o papel Keycloak (realm importado, clientes presentes). Teste dos módulos OpenTofu em libvirt.
3. **VM efêmera de ponta a ponta:** servidor de domínio + Keycloak + estação de teste (SSSD). Cobre login da máquina, SSO em app de teste, token com os claims do contrato, isolamento de dois realms, ingresso com conta delegada.
4. **Matriz de provedores no laboratório (`laboratorio/laboratorio-e-benchmarks`):** AD de teste (UCS e Samba AD; AD Microsoft só se houver licença de avaliação sem custo), OpenLDAP, FreeIPA, tenant de teste do Entra, conta de teste do Google, gov.br homologação. Resultado registrado como "funciona", "com ressalva" ou "não funciona".
5. **Falhas:** queda de um DC, restauração de backup, revogação de conta com a estação offline.
6. **Conformidade do contrato:** teste que lê tokens e SSSD e confere com `beta.identidade/v1`.
