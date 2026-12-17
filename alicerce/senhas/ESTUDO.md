# Estudo: senhas na Estação (Bitwarden, issue #70)

Data: 16/12/2026, retomado em 17/12/2026. Frente `beta-senhas-`. Cada afirmação tem um rótulo: **[provado]** (comando e resultado nesta sessão), **[fonte]** (lido na fonte, com URL) ou **[não verificado]**.

## 0. Estado da execução

Retomada em 17/12/2026, depois do reinício do Docker Desktop. Decisões do dono nessa data: servidor Vaultwarden; extensão em todas as edições; app desktop só na Comum (Lite e Escolar só com a extensão).

| Item | Estado | Evidência |
|---|---|---|
| Vaultwarden 1.37.5 com TLS, `bw` 2026.11.2, duas contas, organização, coleção, convite e confirmação | **provado** (16/12 e de novo em 17/12) | `fontes/prova-servidor.log` |
| Compartilhar item com `bw share` e o segundo usuário ler o item | **provado** em 17/12. Bob lista "Sistema de protocolo" na organização e lê o usuário `fiscal` | `fontes/prova-servidor.log` |
| SSO OIDC com Keycloak 26.4.7 | **provado** em 17/12, até o `/connect/token` devolver `access_token` e `Key` | `fontes/prova-sso.log` |
| Chromium 156 (Debian 13) com política e managed storage | **provado** em 17/12 | `fontes/prova-chromium.log` |
| RAM do app desktop parado (arm64, Xvfb) | **medido** em 17/12: 256 MiB de PSS | `fontes/medicao-ram-desktop.log` |
| Sincronizador `sec-*` → coleções | **protótipo provado** em 17/12 | `fontes/prova-sincronizador.log` |
| Política por edição (`politica/gerar.py --edicao`) | **testado** offline | `testar.sh` |

Correções feitas na retomada:
- `provar-servidor.sh`: a 1ª rodada de 17/12 repetiu o erro "You do not have permission to add items to this collection" mesmo com `manage:true`. A causa era o `bw` da Alice não ter sincronizado depois de criar a coleção, então ele não conhecia a coleção nem o papel de gestão. Um `bw sync` antes do `bw share` resolveu.
- `provar-sso.sh`: o trecho que reaproveitava o `/ssl` do contêiner não funcionava, porque o `trap` do `provar-servidor.sh` apaga esse diretório ao terminar. O script agora gera TLS próprio e recria o Vaultwarden com SSO. Usa e-mail único por rodada, porque o volume de dados é reaproveitado.
- `sso.mjs`: o `/connect/token` do Vaultwarden 1.37.5 exige `scope` também no `authorization_code` (log do servidor: "Missing scope", HTTP 400).
- `lab/chromium/teste.py`: navegar a aba para `chrome-extension://` derrubava o websocket do CDP, e o alvo do service worker recusa conexão direta ("Target is not inspectable"). O teste agora anexa ao service worker pela conexão do navegador. A origem da instalação vem de `chrome.management.getSelf()` em vez de `Secure Preferences`, que não registrou `location` no headless.

## 1. Servidor e custo zero

Licenças lidas (SHA-256 em `fontes/licencas.sha256`):

- `bitwarden/server` `LICENSE.txt`: o código é AGPL v3.0, exceto o diretório `/bitwarden_license`, que é Bitwarden License v1.0. **[fonte]** https://github.com/bitwarden/server/blob/main/LICENSE.txt
- `bitwarden/clients` `LICENSE.txt`: GPL v3.0, exceto `/bitwarden_license`, em Bitwarden License v1.0. **[fonte]**
- `LICENSE_BITWARDEN.txt` §2.1: licença "limitada, não exclusiva, intransferível, sem royalties" para os módulos comerciais, **só para desenvolvimento e teste internos, em ambiente de não produção**. **[fonte]** Ou seja, usar esses módulos em produção sem contrato é proibido.
- Em `bitwarden/server`, `bitwarden_license/src/` contém `Sso`, `Scim`, `Commercial.Core`, `Commercial.Infrastructure.EntityFramework` e `Services`. **[fonte]** (árvore do repositório via `gh api`)
- Vaultwarden: `LICENSE.txt` é AGPL-3.0. **[fonte]** A última versão é 1.37.5 (01/11/2026), com web-vault 2026.10.1 embutido. **[provado]** (`--version` no contêiner)

Preços e planos (https://bitwarden.com/pricing/business/ e https://bitwarden.com/help/about-organizations/, lidos em 16/12/2026):

- Gratuito: cofre pessoal. Organização "Free": **2 usuários e até 2 pastas compartilhadas**.
- Families: US$ 3,99/mês (até 6 usuários).
- Teams: US$ 4 por usuário/mês. Inclui logs de evento, sincronização de diretório e SCIM.
- Enterprise: US$ 6 por usuário/mês. Acrescenta SSO, políticas empresariais, controle granular e self-host.
- Self-host de organização: a licença vem da nuvem e só **Families e Enterprise** podem ser importados para servidor próprio (https://bitwarden.com/help/self-host-an-organization/). Políticas ("Set policies (Enterprise-only)") e SSO são Enterprise.

| Função | Bitwarden cloud grátis | Bitwarden cloud pago | Bitwarden self-host | Vaultwarden 1.37.5 |
|---|---|---|---|---|
| Organização | só Free (2 usuários) | sim, por usuário | só com licença Families/Enterprise | **sim, sem limite** (README) |
| Coleções por secretaria | até 2 pastas | ilimitadas (Teams/Ent.) | com licença | **sim** [provado: coleção criada pelo `bw`] |
| Convite por e-mail | limitado a 2 | sim | com licença | sim, exige SMTP. Sem SMTP o convidado fica "aceito" na hora [provado] |
| Políticas da organização | não | Enterprise | Enterprise | listadas no README (não testei) |
| SSO | não | Enterprise | Enterprise (código em `bitwarden_license`) | **OIDC nativo**, ver §2 |
| Diretório (LDAP) | não | Teams/Enterprise | idem | README lista Directory Connector (não testei) |
| Custo | 0 | US$ 4 a 6 por usuário/mês | licença + operar | 0 |

Recomendação: **Vaultwarden** é o único dos três que cumpre a ADR `produto/custo-zero-de-licenca` com organizações, coleções e SSO. A cloud paga viola a ADR (7 mil estações a US$ 6/mês seriam cerca de US$ 504 mil por ano, a preço de tabela). O self-host oficial exige licença paga para organização e SSO, e suas partes comerciais não podem rodar em produção sem contrato. Nota de aderência: Vaultwarden é projeto de terceiros, não afiliado à Bitwarden (README). Os clientes oficiais (GPL) funcionam contra ele, mas a Bitwarden não dá suporte a essa combinação. Risco: dependência de mantenedores voluntários (ver §5).

Cliente no desktop: os releases trazem dois conjuntos, `bit-*` (inclui módulos Bitwarden License) e `oss-*` (só GPL). **A Estação deve usar `oss-*`**. **[fonte]** `gh release view desktop-v2026.11.1`. O Flathub marca o Bitwarden como `LicenseRef-proprietary` (`is_free_license: false`) **[fonte]** https://flathub.org/api/v2/appstream/com.bitwarden.desktop.

## 2. Vaultwarden com `bw`, e SSO

### Provado (`lab/provar-servidor.sh`, saída em `fontes/prova-servidor-parcial.log`)

- Vaultwarden 1.37.5 em contêiner arm64 com TLS (Rocket TLS, certificado de AC de teste gerado na hora).
- O `bw` 2026.11.2 não registra conta, não cria organização e não convida. Esses três passos usam `lab/api.mjs`, que reproduz a criptografia do cliente web (PBKDF2, HKDF-Expand, AES-CBC+HMAC, RSA-OAEP). O registro hoje exige `send-verification-email` e `register/finish` (a rota antiga `/identity/accounts/register` devolve 404).
- Login das duas contas com `bw login`. Organização criada. Coleção "Secretaria de Saude" criada com `bw create org-collection`, e o `bw` decifra o nome ("Geral" e "Secretaria de Saude" na lista).
- Convite: sem SMTP o membro fica com status 1 (aceito) de imediato. `bw confirm org-member` o leva a status 2 (confirmado).

- `bw share` do item para a coleção (exige `bw sync` depois de criar a coleção) e leitura pelo segundo usuário com `bw list items --organizationid` e `bw get username`. **[provado]** 17/12.

### Não provado

- Convite com e-mail real. `axllent/mailpit` está baixado, mas não foi usado.

### SSO (OIDC) com Keycloak 26.4

Estado real em 16/12/2026, pela documentação e pelo código **[fonte]**:

- O Vaultwarden 1.37.5 tem SSO OIDC nativo (variáveis `SSO_ENABLED`, `SSO_AUTHORITY`, `SSO_CLIENT_ID`, `SSO_CLIENT_SECRET`, `SSO_SCOPES`, `SSO_PKCE`, `SSO_ONLY`). A página oficial tem seção específica para Keycloak e sugere `SSO_SCOPES=openid profile email offline_access`, `Access Token Lifespan` de pelo menos 10 min e `SSO_AUTHORITY=https://<host>/realms/<realm>`. Wiki: https://github.com/dani-garcia/vaultwarden/wiki/Enabling-SSO-support-using-OpenId-Connect
- **A senha mestra continua obrigatória** e não é controlada pelo SSO. O SSO só decide quem entra.
- Ligação por `{iss}/{sub}` em tabela `sso_users`. Cadastro novo exige e-mail verificado pelo IdP.
- **Não há mapeamento de grupos nem de papéis por claim.** `src/sso.rs` não lê `groups`. Portanto `beta-*` e `sec-*` do Keycloak não viram coleções sozinhos. A associação de membros a coleções fica com o administrador da organização, por convite, `bw` ou API. Isso é lacuna para a spec de identidade.
- Faltam recursos do SSO corporativo da Bitwarden: dispositivo confiável (PR aberto #7534), `SSO_ONLY` com passkey (#8047), `enforceOnLogin` da política de senha mestra.
- PRs de ajuste de SSO ainda abertos no projeto (por exemplo #8044, #7694, #7465), sinal de área em movimento.

**[provado]** 17/12 (`fontes/prova-sso.log`), com Keycloak 26.4.7 em `start-dev`: `/authorize` redireciona ao Keycloak (307), o login devolve a `/identity/connect/oidc-signin` (302), o Vaultwarden redireciona ao cliente com `code` (307), e `/connect/token` responde 200 com `access_token`, `Key`, `PrivateKey` e `MasterPasswordPolicy`. O token traz o e-mail da Carla. A presença de `Key` indica que o SSO ligou o login à conta já registrada com senha mestra (o cliente ainda precisa da senha mestra para abrir o cofre). Não testei o cadastro de conta nova direto pelo SSO, nem o Keycloak com TLS. No laboratório o `SSO_AUTHORITY` é `http://`, e em produção deve ser `https://`.

Roteiro: `lab/provar-sso.sh` sobe `quay.io/keycloak/keycloak:26.4` (imagem já local), cria realm `beta`, cliente `vaultwarden`, usuário `carla` e o grupo `sec-saude`, reinicia o Vaultwarden com SSO e `lab/sso.mjs` percorre authorize, login no Keycloak, `oidc-signin` e `connect/token`. A conta de Carla é criada antes, com senha mestra, para o SSO a associar pelo e-mail.

Cofre pessoal e coleção: cada usuário tem cofre pessoal cifrado pela senha mestra dele. Coleções por secretaria pertencem à organização e cifram com a chave da organização. O que o servidor público precisa guardar de uso compartilhado (sistema de protocolo, por exemplo) deve ir para coleção. Item pessoal some quando a pessoa sai e não passa para o órgão, a menos que ela o mova.

## 3. Estação

### 3.1 Política do Chromium

`politica/gerar.py` gera `/etc/chromium/policies/managed/beta-senhas.json` (determinístico, testado por `testar.sh`):

```json
{
  "3rdparty": {"extensions": {"nngceckbapebfimnlniiiahkandclblb": {"environment": {"base": "https://<servidor>"}}}},
  "ExtensionInstallBlocklist": ["*"],
  "ExtensionInstallForcelist": ["nngceckbapebfimnlniiiahkandclblb;https://clients2.google.com/service/update2/crx"],
  "PasswordManagerEnabled": false
}
```

- O ID `nngceckbapebfimnlniiiahkandclblb` e a URL de atualização vêm da página oficial https://bitwarden.com/help/browserext-deploy/ (que também recomenda `PasswordManagerEnabled=false`). Edge: `jbkfoedolllekgbhcbcoahefnbanhhlh;https://edge.microsoft.com/extensionwebstorebase/v1/crx`. **[fonte]**
- A extensão suporta managed storage. `apps/browser/src/managed_schema.json` (cópia em `fontes/`) define `environment` com `base`, `webVault`, `api`, `identity`, `icons`, `notifications`, `events`. A extensão 2026.11.1 (Manifest V3) declara `managed_schema` e tem o aplicador `browser-managed-environment-applier.ts`. **[fonte]** Só `base` costuma bastar. Ele aplica a mudança de política, mas não desfaz uma URL escolhida pelo usuário depois (comentário do código).
- **[provado]** 17/12 no Chromium 156.0.8078.149 do Debian 13, headless, contêiner arm64 (`fontes/prova-chromium.log`). Só com o arquivo de política em `/etc/chromium/policies/managed/` e acesso à Chrome Web Store, a extensão Bitwarden Password Manager 2026.11.1 se instala sozinha em menos de 150 s e sobe o service worker. `chrome.storage.managed.get()` devolve `{"environment": {"base": "https://beta-senhas-vw"}}`. `chrome.management.getSelf()` devolve `installType: "admin"` e `mayDisable: false`. `chrome://policy` mostra `ExtensionInstallForcelist` como Machine/Mandatory/OK. A política `ExtensionInstallBlocklist: ["*"]` estava junto e não impediu a instalação forçada.
- Achado: o padrão do Chromium (`DeveloperToolsAvailability` = 0) proíbe o DevTools em extensão instalada por política. O CDP devolve "Not allowed" no `Target.attachToTarget`. Para o teste, só no laboratório, foi acrescentado `DeveloperToolsAvailability: 1`. A Estação deve manter o padrão, que impede o usuário de inspecionar a extensão.
- Não provado: a extensão aberta numa sessão com interface gráfica usando a URL no login (o teste lê o managed storage, mas não abre o popup nem faz login).
- Pendência de desenho para o `estacao/navegador-gerenciado` (R6, extensões bloqueadas por padrão): a força-instalação da Chrome Web Store exige que a estação alcance `clients2.google.com`. Em órgão com saída restrita, o catálogo da TI deve hospedar um espelho do CRX com `update.xml` próprio (já existe `alicerce/extensao-navegador/politicas/atualizacoes.xml` como modelo). Isso também fixa a versão. **[não verificado]** se o Chromium do Debian 13 aceita instalar da Web Store por política em máquina não gerenciada por domínio. O Chromium para Linux aceita `ExtensionInstallForcelist` pelo diretório de políticas (a própria doc do Bitwarden usa `/etc/opt/chrome/policies/managed` no Chrome).

### 3.2 App desktop: formatos

Versão: desktop 2026.11.1 (release de 10/12/2026). Os números abaixo vêm dos ativos do release e do código **[fonte]**.

| Formato | Origem e assinatura | Atualização | fapolicyd e `nenhuma-instalacao-sem-ti` | Veredicto |
|---|---|---|---|---|
| `.deb` `oss-` (só amd64 no release) | GitHub Releases. **Sem assinatura destacada nem atestado**: `gh attestation verify` deu 404. Só há o sha512 em `oss-latest-linux.yml` (do mesmo release) | Nenhuma automática: no Linux o atualizador está desligado no código (`linuxCanUpdate = false` em `updater.main.ts`). Só muda quando a TI publicar outro `.deb` | Instalado por dpkg, entra na base de confiança do `fapolicyd` (spec `travas-shadow-ti` R6/CA4). O usuário não instala | **Escolhido**. A Beta confere o sha512, reempacota no repositório apt assinado da Beta (`seguranca/cadeia-de-software-segura`) e define `BITWARDEN_NO_UPDATER=1` por garantia |
| AppImage `oss-` | Mesma origem, sem assinatura | O código desativa a atualização de AppImage (PM-41518). Roda de `$HOME` ou `/tmp` por FUSE | Executa fora do dpkg: o `fapolicyd` nega e o ADR proíbe AppImage | Fora |
| Flatpak (`com.bitwarden.desktop`) | Flathub, verificado. Mas o Flathub o marca proprietário (`LicenseRef-proprietary`, não livre) | Pelo Flatpak do sistema | A spec só aceita remote fixo da Beta. Licença proprietária não passa na ADR de custo zero | Fora |
| snap (`oss-bitwarden_*_{amd64,arm64}.snap`) | Snap Store e Releases. Assinatura do snapd | Auto-refresh do snapd (pode ser retido, exige proxy ou `refresh.hold`) | Exige `snapd` e montagens squashfs em `/snap`, fora do dpkg e da base de confiança. Não está na base Debian 13. Precisa conectar `password-manager-service` | Fora (custo operacional sem ganho) |
| tar.gz arm64 (`oss-`) | Release | Nenhuma | Binário solto | Só para laboratório arm64 |

O release só tem `.deb` amd64. Para estação arm64 o caminho é tar.gz reempacotado ou snap. Hoje a Estação é x86 (Lite com CPU antiga).

Integração com o navegador: o app grava o manifesto de mensagens nativas para a extensão (desbloqueio biométrico e "integração com o navegador"). O diretório `/etc/chromium/native-messaging-hosts` e a permissão do manifesto na Estação são **[não verificados]**.

### 3.3 RAM do app desktop e edições

Decisão do dono (17/12): o app entra só na Comum. Lite e Escolar ficam só com a extensão. `politica/gerar.py --edicao <comum|lite|escolar> --componentes` devolve `app_desktop: true` só na Comum. A política do Chromium é a mesma nas três edições.

**[provado]** 17/12 (`lab/medir-ram-desktop.sh`, `fontes/medicao-ram-desktop.log`): build `oss-` 2026.11.1 arm64 (tar.gz, sha256 `fda3cf09…c1840a` igual ao `digest` do ativo no GitHub), Debian 13 arm64 em contêiner com Xvfb, sem GPU, app parado 40 a 60 s depois de abrir, sem login. Resultado: 8 processos, **256 MiB de PSS somado** nas três leituras (RSS somado entre 677 e 680 MiB, que conta mais de uma vez as bibliotecas compartilhadas). A soma inclui o `sh` que lançou o app (menos de 1 MiB).

Limites da medição: é arm64 e não x86, roda em contêiner e não na Estação com LXQt, não houve conferência visual da tela de login e o cofre estava vazio. O log mostra que o app tentou criar o socket de mensagens nativas em caminhos de vários navegadores (Edge, por exemplo). Em relação à Lite de 2 GB, que já usa cerca de 1,13 GB com LXQt e Chromium, 256 MiB seriam cerca de 12 % da RAM. Isso confirma a decisão do dono.

## 4. Windows e macOS (só documentação, **[fonte]** https://bitwarden.com/help/browserext-deploy/)

- Windows, Chrome: GPO "Configure the list of force-installed apps and extensions" com `nngceckbapebfimnlniiiahkandclblb;https://clients2.google.com/service/update2/crx` (Computer Configuration → Administrative Templates → Google Chrome → Extensions). Edge: o mesmo, com o ID `jbkfoedolllekgbhcbcoahefnbanhhlh` e a URL do Edge. Necessita o ADMX do navegador. Equivale às chaves `HKLM\SOFTWARE\Policies\Google\Chrome\ExtensionInstallForcelist` e `...\Edge\...` **[não verificado]** (a página usa a GPO, não o registro).
- URL do servidor no Chrome/Edge para Windows: managed storage em `3rdparty` por registro (`...\Policies\Google\Chrome\3rdparty\extensions\<id>\policy`). **[não verificado]**. O kit Windows (`estacao/kit-windows`) deve gerar GPO e testar em VM.
- App no Windows: instalador NSIS (`Bitwarden-Installer-*.exe`), portátil, appx e `nupkg`. Não há MSI oficial no release. winget e Chocolatey têm o pacote **[não verificado]**. Para o kit: pacote próprio da TI com `.exe` silencioso e hash conferido.
- macOS: Chrome por perfil de configuração `.plist` (a doc mostra o plist com `ExtensionInstallForcelist`), distribuído por MDM. App: `.dmg`, `.zip` e `.pkg.archive`. Pelo BETA Control: perfil de configuração mais pacote. O Mac App Store desliga o autoupdate por padrão.
- Todas as plataformas: o catálogo é o do tenant (`gestao/configuracao-como-codigo`), a URL do servidor vem do contrato do tenant, e o BETA Control entrega e confere conformidade.

## 5. Recuperação, backup, exportação, LGPD, saída

- **Recuperação de conta.** A chave do cofre é derivada da senha mestra. Sem ela, o servidor não decifra nada, e nem a Beta recupera. Opções: acesso de emergência entre pessoas (README do Vaultwarden lista) e redefinição de senha pelo administrador da organização (README lista "Admin Password Reset"; **não testei** e na Bitwarden é recurso Enterprise ligado a política). Código de recuperação do 2FA fica com o usuário. Recomendação: política de que item de uso do órgão vive em coleção, nunca só no cofre pessoal, e dois administradores com acesso à organização.
- **Backup (fonte: wiki do Vaultwarden, "Backing up your vault").** Dados em `/data`: `db.sqlite3` (+`-wal`, `-shm`), `attachments/`, `sends/`, `rsa_key*`, `config.json`. SQLite: `sqlite3 data/db.sqlite3 ".backup '<destino>'"` (ou `VACUUM INTO`), não copiar o arquivo ao vivo. Anexos e `rsa_key*` por cópia de arquivo. Postgres: `pg_dump` mais cópia do diretório de dados **[não verificado]** (a wiki foca em SQLite). Evitar snapshot de VM como único backup. Cifrar o backup (contém `config.json` com o token de admin). Teste de restauração periódico faz parte do critério de aceite.
- **Exportação.** `bw export --format encrypted_json` (e `csv`/`json`) para o cofre pessoal. Para a organização, `bw export --organizationid`. **[não testado nesta sessão]**.
- **LGPD.** O servidor guarda: e-mail e nome do usuário, IPs e dispositivos de login, nomes de organização e coleção, metadados. O conteúdo dos itens é cifrado no cliente, e a Beta/órgão não o lê. A prefeitura é controladora e a Beta é operadora quando hospeda. Ver `gestao/inventario-auditoria-lgpd` para registro de operações, retenção dos logs (`EVENTS_DAYS_RETAIN`) e o fluxo do titular. Não gravar CPF. Itens com dados pessoais de cidadãos ficam sob a política do órgão.
- **Saída do fornecedor.** Protocolo e cofres são compatíveis com o Bitwarden oficial: o mesmo cliente aponta para outro servidor, e `bw export` e a importação levam os dados ao Bitwarden self-host licenciado, à nuvem ou a outro gerenciador (KeePass, por exemplo). Como a URL vem do managed storage, trocar de servidor é mudar uma linha no repositório do tenant. Risco do Vaultwarden: projeto comunitário com ritmo alto de versões (1.37.1 a 1.37.5 em 3 meses). A Beta fixa versão, acompanha o SECURITY e o changelog, e mantém o plano de saída testado.

## 6. Achados que mudam o desenho

1. Não existe SSO com grupos: `sec-*` não vira coleção sozinho. O protótipo do sincronizador (§9) mostra que a ponte é pequena, com cerca de 110 linhas de Node e só a API de organização.
5. O padrão `DeveloperToolsAvailability` = 0 já protege a extensão forçada contra inspeção pelo usuário. A política do navegador não deve mudar esse padrão.
2. O `bw` não cria conta nem organização, o que obriga a criar a organização por API ou pela interface web do Vaultwarden. O provisionamento por tenant precisa de um passo de bootstrap.
3. O `.deb` oficial não tem assinatura verificável nem versão arm64.
4. Use as builds `oss-` e não a Flathub.

## 7. Itens [humano]

- Medir a RAM do app na Comum em máquina x86 real com LXQt e cofre em uso (a medida de 17/12 é arm64 em contêiner).
- Decidir se o sincronizador vira serviço agendado do BETA Alicerce e quem confirma membros novos.
- Confirmar com a Bitwarden, ou aceitar por escrito, o uso dos clientes oficiais contra Vaultwarden (suporte não oficial).

## 8. Limpeza

Ver `README.md`.

## 9. Sincronizador de grupos `sec-*` (protótipo)

Arquivos: `sincronizador/sincronizar.mjs` (cerca de 110 linhas, reaproveita a criptografia de `lab/api.mjs`) e `sincronizador/provar.sh`.

Desenho:
- Fonte da verdade: grupos do Keycloak com prefixo `sec-`, lidos por um cliente de serviço (`client_credentials`) com os papéis `view-users` e `query-groups` do `realm-management`, ou seja, só leitura.
- Alvo: a organização do tenant no Vaultwarden, acessada com a conta de um administrador. A ligação entre os dois lados é o `externalId` da coleção, igual ao nome do grupo. Assim o sincronizador não precisa decifrar nomes.
- Ações: cria a coleção que falta (o nome é cifrado com a chave da organização, que vem de `/api/sync`), convida quem está no grupo e não está na organização, e ajusta os membros diretos da coleção. Quem continua mantém as permissões. Quem entra ganha leitura e escrita sem gestão.
- Não faz: confirmar membro (a confirmação entrega a chave da organização e cabe a um administrador conferir a impressão digital), remover da organização, apagar coleção ou mexer em dono ou administrador. Um grupo que some no Keycloak gera aviso, e a coleção fica.
- Simulação por padrão. Só muda alguma coisa com `--aplicar`.

**[provado]** 17/12 (`fontes/prova-sincronizador.log`): Keycloak 26.4.7 com `sec-saude` (carla), `sec-educacao` (davi e eva) e `beta-ti`, que foi ignorado. Vaultwarden 1.37.5 com a dona diana, e carla e davi com conta. Eva não tinha conta. Etapas:
1. A simulação lista as ações sem mudar nada.
2. O `--aplicar` cria as duas coleções e convida os três.
3. A diana confirma carla e davi com o `bw`.
4. Uma nova rodada não tem ações, o que mostra que o sincronizador é idempotente.
5. Carla vai para `sec-educacao` e a rodada seguinte a tira de `sec-saude` e a põe em `sec-educacao`.
6. O grupo apagado gera só o aviso.

Não provado: que a carla lê itens da nova coleção pelo cliente (o caminho de leitura está provado em §2), escala com muitos grupos, paginação acima de 1000 grupos e 10 000 membros, e Keycloak com TLS. Alternativa a avaliar: os grupos da organização do Vaultwarden (`ORG_GROUPS_ENABLED`, marcado experimental), com grupo `sec-x` ligado à coleção. Nesse caso o sincronizador mexeria em membros de grupo e não em membros diretos da coleção.
