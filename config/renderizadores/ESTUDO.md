# Estudo: renderizadores do tenant

Escopo: gerar, a partir do tenant composto (`beta.tenant/v1`), as políticas do Chromium, o desktop (dconf, Xfce, KDE), o realm do Keycloak, as variáveis do OpenTofu e a lista de pacotes do perfil. Contrato dono: `gestao/configuracao-como-codigo` (plan.md seção 3).

## O que foi verificado e como

| Tema | Fonte primária | Resultado |
|---|---|---|
| Propriedades válidas do realm, cliente, mapper, IdP, componente, papel e grupo | OpenAPI da Admin REST API: https://www.keycloak.org/docs-api/latest/rest-api/openapi.json (baixado; sha256 `64d48f23...b42` registrado em `keycloak/representacoes.json`; versão da API `1.0`) | Extraí nomes e tipos das 10 representações usadas. O teste valida cada chave do realm gerado contra elas e falha em propriedade inventada ou tipo errado. |
| Formato de importação do realm | https://github.com/adorsys/keycloak-config-cli (README) | Aceita JSON ou YAML no formato do export do Keycloak. A substituição `$(env:VAR)` vem **desligada por padrão**: o pipeline precisa ligar `import.var-substitution.enabled=true` (variável de ambiente `IMPORT_VARSUBSTITUTION_ENABLED=true`). O README também cita o prefixo `${`/`$(` por versão: conferir o padrão da versão adotada (não verificado). |
| Licenças | `gh api repos/.../license`: keycloak-config-cli Apache-2.0 (plan.md), OpenTofu MPL-2.0 (plan.md) | Sem mudança no custo zero. |
| Chromium | `estacao/politicas/chromium/render.py` (lido) | Reaproveitado por chamada, sem copiar lógica (ver abaixo). |

Não verifiquei (marcado onde aparece no código):
- Os nomes de chave do dconf e do KDE Kiosk em máquina real. O dconf `10-tenant` não foi compilado (`dconf compile` não existe no macOS). `[humano]`: rodar `dconf update` e `kreadconfig` em uma imagem Debian 13 e outra Fedora.
- O mapper `oidc-advanced-group-idp-mapper` e suas chaves de `config` (`claims`, `are.claim.values.regex`, `group`, `syncMode`). O validador da API só confere os campos do `IdentityProviderMapperRepresentation`, não o conteúdo de `config`.
- Os endpoints do gov.br (`sso.acesso.gov.br/authorize`, `/token`, `/jwk`) e o formato do cliente por tenant. Conferir com a documentação do Login Único antes do piloto.
- Os nomes de pacote em `catalogo-pacotes.yaml` nos repositórios do Debian 13 e do Fedora.
- Validar o `keycloak/realm-*.json` contra um Keycloak real (importação com o keycloak-config-cli). `[humano]` ou VM de laboratório; não rodei Docker.

## Decisões de desenho

1. **Interface com o renderizador do Chromium.** `chromium.py` monta um arquivo `CHAVE=valor` com as variáveis `BETA_*` do tenant e chama `render.main([...])` do arquivo existente (carregado por caminho, sem copiar). Durante a chamada as variáveis `BETA_*` do ambiente do processo são removidas, porque o `render.py` deixa o ambiente vencer o arquivo e isso quebraria a reprodutibilidade (há teste). A edição vem de `edicao_preferida` do perfil da secretaria.
2. **Uma saída por secretaria** para Chromium e desktop, porque a lista de sites e as travas variam por secretaria (a Saúde acrescenta `datasus.saude.gov.br`). Máquinas com `config` própria no inventário **não** têm saída própria ainda (lacuna).
3. **`*.dominio` vira `dominio`** na lista de sites do Chromium. No formato de URL das políticas do Chromium, o domínio sem ponto inicial já cobre subdomínios, e `*.x` não é um padrão válido (não verifiquei na documentação das políticas; a regra está no teste `test_edicao_vem_do_perfil_e_escolar_usa_lista_de_sites`).
4. **O renderizador nunca afrouxa uma trava do núcleo.** O `00-travas` do núcleo fixa `disable-user-switching=true`. O módulo `troca-rapida-usuario` pediria `false`. O renderizador omite a chave em vez de gravar `false`, e o KDE Kiosk fica sempre com `switch_user=false`. Quem quiser troca rápida precisa de uma exceção no núcleo (lacuna anotada abaixo).
5. **Ociosidade por tipo de sessão** (`pessoal` 10 min, `compartilhada` 5, `efemera` e `quiosque` 3). São valores propostos por mim, não decididos pelo dono. Estão em `desktop.py` (`OCIOSIDADE_MIN`).
6. **Realm: PKCE S256, sem fluxo implícito, sem password grant, URIs de redirecionamento sem curinga**, conforme plan.md da identidade (3.1 e 3.2). O caminho de retorno `/oauth2/callback` é o padrão (oauth2-proxy). Exceção por cliente em `CALLBACKS`: `app-nextcloud` usa `/apps/user_oidc/code`, que o `user_oidc` exige (provado no laboratório do Workspace).
7. **Nenhum segredo no JSON.** Segredos viram `$(env:BETA_...)`. A lista dos nomes que o pipeline precisa fornecer sai em `keycloak/variaveis-de-ambiente.json`.
8. **tfvars no contrato do infra.** Na primeira versão escrevi um esquema próprio; depois o agente de `alicerce/infra` publicou `CONTRATO-TFVARS.md` e `tfvars.schema.json` (uma variável `tenant`, subconjunto do `tenant.yaml`, `additionalProperties: false`, chaves na ordem do esquema) e declarou que o renderizador se adapta. Refiz `tfvars.py`: projeta o tenant composto sobre o esquema do infra e valida o resultado contra ele. Um teste confirma que a saída para o tenant de exemplo é igual ao `alicerce/infra/tenants/exemplo-betim/tenant.auto.tfvars.json`, exceto o bloco `dns`. Segredos entram só como `sops://`. O bloco `dns` sai vazio de upstream e listas, derivado de `navegador.sites_*` (regra 4 do contrato do infra).
9. **Pacote de perfil com `sem_mapeamento`.** O que o catálogo ainda não sabe aparece na saída em vez de sumir.
10. **Integração ao pacote:** `gerar_pacote.py --renderizar` (ou `com_renderizados=True`) coloca tudo em `renderizados/` dentro do pacote, com hash no manifesto. Fica desligado por padrão para não mudar o hash dos pacotes existentes.

## Lacunas e ajustes sugeridos às specs

- **Esquema do tenant** não tem: nome legível do órgão (`nome`), ID e URL de atualização do tema Chromium, modo de proxy e PAC, `sites_bloqueados` aplicado (o modelo do Chromium não usa `sites_bloqueados`), domínio hospedado do Google. Hoje: nome vem do slug, tema vem de `--tema-id`/`--tema-update-url` (sem eles sai um ID provisório e um aviso), proxy é `system`.
- **MFA por grupo** (`identidade.mfa.exigir_para`): o renderizador emite o fluxo `beta-navegador` (cookie OU senha + condição `conditional-user-role` + OTP/WebAuthn), o papel `beta-mfa-obrigatorio` ligado aos grupos e o `browserFlow`, igual ao módulo OpenTofu. Importado e conferido num Keycloak 26.4.7 real (árvore de execuções e config da condição). O **login com segundo fator não foi exercitado** `[humano]`.
- **Mapeamento de grupos do LDAP**: ver a seção "Federação LDAP e `mapeamento_grupos`" abaixo (corrigido após o laboratório de 17/12).
- **Troca rápida de usuário** (item 4 acima): exigiria uma regra de exceção do núcleo.
- **Tipos `saml` e `oidc` de provedor** passam no esquema, mas o realm falha com mensagem clara (sem renderizador). O tfvars aceita.
- **Máquina com configuração própria** (`maquinas/inventario.yaml`) ainda não gera saída.
- **Ordem do dconf:** o `10-tenant` redefine `idle-delay` e usa o lock do `00-travas`. Se o dono quiser que o valor do núcleo seja piso (600 s), o renderizador já garante só valores menores ou iguais.

## Importação num Keycloak real (keycloak-config-cli)

`adorsys/keycloak-config-cli:6.6.0-26` (Apache-2.0, `gh api repos/adorsys/keycloak-config-cli/license`; multi-arch) contra `quay.io/keycloak/keycloak:26.4` (26.4.7), com `IMPORT_VARSUBSTITUTION_ENABLED=true`.
- O Keycloak **não recusou nenhuma chave** do realm renderizado. Reimportar é idempotente.
- Conferido pela API admin: propriedades escalares do realm, 5 clientes (PKCE, redirects, flags), 12 grupos, 2 IdPs, fluxo de MFA, componente LDAP e mapeadores. Diferenças: nenhuma.
- `$(env:...)` com a substituição ligada: segredos de clientes e IdPs e o `bindDn` do LDAP chegam com o valor da variável. **Com a substituição desligada**, o segredo do cliente vira a string literal `$(env:BETA_CLIENTE_BETA_PORTAL_SECRET)`: o pipeline precisa sempre ligar a opção. **Variável ausente** com a opção ligada: a importação falha (`Cannot resolve variable`), sem importar nada.
- O import não cria os mapeadores padrão do console; por isso o renderizador agora emite os de e-mail, nome e grupos.

## Federação LDAP e `mapeamento_grupos` (laboratório de 17/12, Samba AD)

O laboratório `alicerce/identidade/laboratorio-ad` achou dois defeitos no realm gerado. Os dois foram corrigidos em `keycloak.py` e provados no mesmo laboratório (Keycloak 26.4.7, keycloak-config-cli 6.6.0, Samba AD 4.22).

**1. Mapper de `username`.** O keycloak-config-cli importa o componente LDAP sem passar pelo `onCreate` do provedor, que no console e na API REST cria os mapeadores padrão. Sem o mapper de `username` o Keycloak não pede o atributo ao diretório e recusa todo usuário (`User returned from LDAP has null username`, 14 de 14 falhas). O renderizador agora emite, por tipo de diretório (`identidade.maquina.provedor`):

| Provedor | vendor | username / RDN | UUID | usuários | grupos |
|---|---|---|---|---|---|
| `ucs`, `samba-ad`, `ad-existente` | `ad` | `sAMAccountName` / `cn` | `objectGUID` | `CN=Users,<base>` | `group`, `member` (DN) |
| `openldap` (LDAP POSIX, GLAuth) | `other` | `uid` / `uid` | `uid` | `<base>` | `ou=groups`, `groupOfUniqueNames`, `uniqueMember` (DN) |
| `freeipa` | sem perfil: o renderizador falha com mensagem clara em vez de gerar um realm que não importa usuário | | | | |

Os mapeadores de e-mail, nome e grupos continuam. O perfil POSIX copia o que o laboratório do `alicerce/infra` provou com o GLAuth (grupos em `ou=groups`, `uniqueMember`, UUID em `uid` porque o GLAuth não publica `entryUUID`). `ucs` segue tratado como AD, igual ao SSSD de `identidade.py`. Não verifiquei o perfil POSIX com um OpenLDAP real nem o `ucs` com um UCS real `[humano]`.

**2. `mapeamento_grupos` no Keycloak.** O renderizador faz duas coisas para cada grupo nativo do órgão (por exemplo `TI-Prefeitura` em `beta-ti`):
1. inclui o `cn` do grupo no filtro do `group-ldap-mapper` (`(|(cn=beta-*)(cn=sec-*)(cn=org-*)(cn=TI-Prefeitura)...)`), então o grupo é sincronizado e o usuário entra nele;
2. declara no realm um grupo de mesmo nome com `realmRoles: [beta-ti]` (e `beta-mfa-obrigatorio` quando `beta-ti` está em `mfa.exigir_para`).

O `group-ldap-mapper` reaproveita o grupo do realm que já existe com o mesmo nome e mantém o papel. O usuário recebe o papel por herança de grupo, então `realm_access.roles` do token traz `beta-ti`, e a regra de MFA por papel vale para ele também.

*Por que não `role-ldap-mapper`.* O mapper de papéis do Keycloak cria um papel de realm com o **mesmo nome** do grupo do LDAP (`TI-Prefeitura`) e não renomeia. Para chegar em `beta-ti` seria preciso criar o papel `TI-Prefeitura` e declará-lo composto de `beta-ti`: um papel extra por grupo nativo, sem mostrar o grupo no claim `groups`, e com um segundo mapper de grupos ou de papéis lendo o mesmo diretório. O papel por grupo usa o mapper que já existe, mantém o grupo visível nos claims e o MFA já se apoia em papel de grupo. É o mecanismo nativo de papéis de grupo do Keycloak (`GroupRepresentation.realmRoles`).

Validações: nome de grupo nativo só com letras, dígitos, `.`, `_`, `-` (impede injetar `(`, `)`, `*` ou `\` no filtro LDAP); nome igual a um grupo Beta do realm é recusado. Chave `org-*` de `mapeamento_grupos` não é papel e só herda o papel de MFA.

**Provado** (laboratório, 17/12, sem acrescentar mapper à mão): `testLDAPConnection` 204; sincronização completa com 14 usuários importados e 0 falhas; os grupos de cada usuário na API admin batem com os membros diretos no AD (9 usuários, incluindo `TI-Prefeitura` e `Servidores`); `tipref.so`, membro só de `TI-Prefeitura`, recebe `beta-ti` e `beta-mfa-obrigatorio` nos papéis efetivos (API `role-mappings/realm/composite`); `ana.ti` idem; `carla.saude` (`Servidores`) recebe `beta-servidor`. **Não provado:** login de usuário do AD pelo Keycloak (fluxo de senha) e o MFA em si `[humano]`.

**Limite do módulo OpenTofu `alicerce/infra/modulos/keycloak-realm`.** O defeito 1 não existe lá: o provedor Terraform cria o federado pela API REST, que roda o `onCreate` e cria o mapper de `username` (o laboratório com GLAuth importou usuários). Não verifiquei isso lendo o código do Keycloak, só pelo resultado do laboratório do infra. O defeito 2 existe lá (o README do módulo já registra que `mapeamento_grupos` não é aplicado). Não alterei o módulo: exigiria `keycloak_group_roles` por grupo nativo e `BETA_COM_DOCKER=1` no teste do infra. Sugestão de tarefa separada.

## Renderizador de identidade da estação (`identidade.py`)

Veio de `alicerce/identidade/laboratorio-ad/render/render_identidade.py` (mesma interface `renderizar(ctx)`, registrado em `RENDERIZADORES`; testes em `tests/test_identidade.py`). Contém as correções que o laboratório validou: sem `config_file_version`, pam-config em `/usr/share/pam-configs/`, `sudo_provider = none`. Acrescentei o responder `ifp` (`services = nss, pam, ifp`): `sssctl domain-status` passou a responder (`Online status: Online`, DC descoberto). O `ifp` precisa do pacote `sssd-dbus` na estação; o `Dockerfile` do laboratório agora o instala e o instalador da estação precisa fazer o mesmo (`estacao/instalador-e-provisionamento`). O `memcache_size_*` ficou no padrão do SSSD até decisão do dono. Custo de RAM do `ifp` não medido.
