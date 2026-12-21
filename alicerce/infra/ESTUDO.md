# Estudo: OpenTofu para montar uma prefeitura a partir do tenant

Data da consulta: 16/12/2026. "Verificado" significa consultado em fonte primária ou executado nesta rodada. O que não foi confirmado leva "(não verificado)".

## 1. Resumo do que mudou no desenho

| Pergunta | Achado | Efeito no desenho |
|---|---|---|
| Qual provider Keycloak é o mantido? | `keycloak/keycloak` (Apache-2.0, v5.11.0). O repositório `mrparkers/terraform-provider-keycloak` foi movido para a organização do Keycloak, e o README manda migrar com `state replace-provider mrparkers/keycloak keycloak/keycloak`. | Usado `keycloak/keycloak ~> 5.0`. A spec de identidade diz "MPL-2.0 (a confirmar)": a licença é **Apache-2.0**. |
| Keycloak precisa existir antes do provider configurar? | O provider tem `initial_login = false`: o login só acontece no primeiro recurso. | Um `tofu apply` único sobe o servidor e o realm (CA7). O módulo do servidor espera o healthcheck (`wait = true`). |
| O Terraform e o OpenTofu divergem em algo que usamos? | Validações de variável que citam outra variável exigem OpenTofu 1.9 ou mais. Criptografia de estado só existe no OpenTofu. | `required_version >= 1.9.0` e uso opcional da cifra de estado. Os módulos não usam recurso exclusivo do OpenTofu (ADR). A cifra de estado fica fora deles, em `TF_ENCRYPTION` no root. Terraform não a lê, e quem o usasse perderia a cifra. Compatibilidade com Terraform: **não testada**. |
| VM por código (libvirt, Proxmox)? | Há providers livres. Instalar UCS ou promover Samba AD não é declarativo. | O módulo `diretorio` entrega `vm_spec` (CPU, RAM, disco, réplicas) e o contrato LDAP. Nenhum provider de VM é exigido. Quem tiver Proxmox ou libvirt liga `vm_spec` a um recurso no root do tenant. |
| Cloudflare | Provider oficial v5 cobre Workers e Access. | Módulo `cloudflare-opcional`, fora dos roots por padrão. O Access recusa criar painel sem `acesso_alternativo_vpn = true` (ADR). |
| Falta um módulo? | O brief não listava o servidor Keycloak. Sem ele o laboratório não sobe. | Criado `keycloak-servidor`. |

## 2. OpenTofu

- **Versão atual:** v1.13.11 (`gh api repos/opentofu/opentofu/releases/latest`, verificado). Imagem oficial `ghcr.io/opentofu/opentofu`, usada com a tag `1.13` (verificado: `tofu version` → OpenTofu v1.13.11, linux_arm64).
- **Licença:** MPL-2.0 (`gh api repos/opentofu/opentofu`, verificado). Fork aberto do Terraform, sob a Linux Foundation (não verificado nesta rodada). O ADR `gestao/opentofu-em-vez-de-terraform` segue válido.
- **Cifra de estado e de plano:** bloco `terraform { encryption { ... } }` com provedores de chave (`pbkdf2` com senha, além de provedores de nuvem) e método `aes_gcm`. A configuração também entra pela variável de ambiente `TF_ENCRYPTION`. Fonte: https://opentofu.org/docs/language/state/encryption/ (verificado). Há `enforced = true` para recusar estado sem cifra. **Testado:** o laboratório usa `pbkdf2` + `aes_gcm` com `enforced = true`. O estado resultante tem `encrypted_data` e não contém a senha do administrador em texto claro (`lab.sh estado`).
- **Limite da cifra:** `pbkdf2` depende de uma frase-senha. Em produção a frase vem do SOPS da CI, e a chave fica fora do servidor (mesma regra do backup, R6).
- **Backends sem serviço pago:**
  - `local`: arquivo no runner. Documentado em https://opentofu.org/docs/language/settings/backends/configuration/ (verificado que o backend `local` consta). É o usado no laboratório.
  - `s3` com S3 compatível (MinIO, Garage, Ceph) e `http` (servidor de estado próprio): fazem parte do OpenTofu (conhecimento do autor; **não executados nesta rodada**). Para qualquer um, a cifra de estado vale igual, porque é aplicada antes do envio.
  - Recomendação: runner da CI do tenant com `local` cifrado e cópia do estado no backup restic, ou S3 compatível no nó de serviços. Travamento de estado (`lock`) em `local` é só do processo; uma CI com um job por tenant evita corrida.
- **Comandos de verificação:** `tofu fmt -check`, `tofu validate`, `tofu test` (arquivos `*.tftest.hcl`, com `mock_provider` e `expect_failures`). Todos rodaram. `tofu test` com `mock_provider` não cria nada e não precisa de Docker nem de rede, mas precisa baixar os providers uma vez no `init`.

## 3. Providers

| Provider | Uso | Versão (fonte: `gh api .../releases/latest` e registro OpenTofu) | Licença | Estado |
|---|---|---|---|---|
| `keycloak/keycloak` | realm, clientes, grupos, IdPs, fluxo de MFA, federação LDAP | 5.11.0 | Apache-2.0 | **Usado e aplicado** |
| `kreuzwerker/docker` | contêineres do laboratório e dos serviços de base | 4.7.0 | MPL-2.0 | **Usado e aplicado** |
| `hashicorp/random` | senhas de laboratório e de restic | 3.9.1 | MPL-2.0 | **Usado e aplicado** |
| `hashicorp/null`, `local`, `tls` | disponíveis | 3.3.2, 2.9.1, 4.4.2 | MPL-2.0 | Não usados (nada precisou). `tls` serve para certificados de teste gerados no `apply`. |
| `cloudflare/cloudflare` | só Workers e Access (opcional) | 5.30.0 | Apache-2.0 | Validado e testado com provider simulado. Não aplicado (exige conta) |
| `bpg/proxmox` | VMs em Proxmox | 0.126.0 | MPL-2.0 | Não usado. Alternativa para ligar a `vm_spec` |
| `dmacvicar/libvirt` | VMs em KVM | v0.9.9 no GitHub | **(não verificado)**: a API do GitHub não informou a licença | Não usado. Verificar a licença antes de adotar. O registro do OpenTofu listava versões `0.6.9-pre*`, **não confirmado** se a 0.9.x está lá |

Fontes: https://github.com/keycloak/terraform-provider-keycloak, https://github.com/kreuzwerker/terraform-provider-docker, https://github.com/cloudflare/terraform-provider-cloudflare, https://github.com/bpg/terraform-provider-proxmox, https://github.com/dmacvicar/terraform-provider-libvirt, https://registry.opentofu.org.

O namespace do provider docker é `kreuzwerker` (com "w").

**Cloudflare é opcional (ADR `servidores/cloudflare-somente-workers-e-access`):** os roots não referenciam o módulo. Só um tenant que liste Workers ou Access (`cloudflare.workers` ou `cloudflare.access`) o inclui, e o provider só é baixado nesse caso. DNS, Tunnel e WAF não têm recurso no módulo, de propósito.

**Peculiaridades do provider Keycloak encontradas na prática (todas tratadas no código):**
- `keycloak_openid_client_default_scopes` está obsoleto. Usado `keycloak_client_scope_assignments`, que exige também `optional_scopes`.
- `keycloak_oidc_identity_provider` não tem `pkce_*`. O PKCE entra por `extra_config = { pkceEnabled, pkceMethod }`.
- Ligar o fluxo de navegador no próprio `keycloak_realm` cria ciclo. Usado `keycloak_authentication_bindings`.
- O Keycloak não tem condição de autenticação por grupo. O MFA por grupo usa um papel de realm (`beta-mfa-obrigatorio`) ligado aos grupos e a condição `conditional-user-role`.
- O mapeador de grupos LDAP recusa `preserve_group_inheritance = true` com membership do tipo UID.

## 4. Ferramentas de análise estática

| Ferramenta | Licença (verificada no GitHub, `gh api repos/<r>/license`) | Versão (imagem oficial) | Rodada? | Resultado sobre `alicerce/infra/` |
|---|---|---|---|---|
| tflint (`terraform-linters/tflint`) | MPL-2.0 | v0.66.0, ruleset terraform 0.17.0 | Sim, `--recursive` | 1 aviso: variável `filtro` só usada na própria validação. Corrigido com `tflint-ignore` comentado (reserva para AdGuard e Pi-hole). Depois: 0 |
| Trivy (`aquasec/trivy`) | Apache-2.0 | 0.77.0 | Sim, `trivy config` | 0 achados nos 3 módulos raiz (laboratório, cloudflare-opcional, tenant de exemplo) e nos módulos que eles chamam |
| Checkov (`bridgecrew/checkov`) | Apache-2.0 | 3.4.15 | Sim, `-d . --framework all` | 0 recursos avaliados: as regras do Checkov cobrem nuvens públicas e não os provedores `docker`, `keycloak` e `cloudflare` usados aqui. Ausência de achado não é prova de segurança |

Todas são livres e cabem no custo zero. O Trivy e o Checkov não têm regras para os provedores `docker` e `keycloak`; os riscos reais do laboratório (porta publicada só em `127.0.0.1`, socket do Docker montado no OpenTofu, `start-dev` no Keycloak, senha de administrador em variável de ambiente) são decisões de laboratório e estão no README. Entram na CI do tenant em tarefa posterior.

### 4.1 Defeito de grupos LDAP (issue #65): causa

O GLAuth 2.4 publica cada grupo duas vezes: em `ou=users` como `posixGroup` com `memberUid`, e em `ou=groups` como `groupOfUniqueNames` com `uniqueMember` (DN do usuário), sem `memberUid`. O módulo apontava `groups_dn` para `ou=groups` mas pedia `posixGroup` e `memberUid`: o mapeador não achava nenhum grupo. **O defeito era do módulo, não do GLAuth.** Correção: contrato `grupo_classes`, `grupo_membro_atributo` e `grupo_membro_tipo` no módulo `keycloak-realm`; o laboratório usa `groupOfUniqueNames`, `uniqueMember` e `DN`. Provado pela API admin: `ana.teste` em `beta-servidor` e `sec-saude`; `ti.teste` em `beta-ti` e `sec-administracao`. O caso AD (`group`, `member`, DN) usa o mesmo tipo `DN`, mas **não foi exercitado contra um AD real** (OpenLDAP não foi necessário e não foi rodado).

## 5. Decisões de desenho e por quê

1. **Um módulo por domínio da spec**, sem módulo "prefeitura" que esconda tudo. O root do tenant compõe. Assim o tenant pequeno liga só o que precisa (spec de servidor de aplicação: "nó único e Docker Compose no porte pequeno").
2. **Contêineres Docker como alvo de teste dos serviços de base**, VM só como especificação. O provider docker é o único que roda em qualquer máquina de desenvolvimento e na CI sem hipervisor.
3. **Estado e segredos:** `tenant.auto.tfvars.json` não carrega segredo. Os módulos recebem `segredos` como mapa `sensitive`. Um provedor de nuvem (Entra, Google, gov.br) **sem segredo informado é pulado** e aparece em `idps_pendentes`, em vez de quebrar o `apply` ou criar um IdP com segredo vazio.
4. **Imagens com versão fixa** para Keycloak (26.8.4), Blocky (v0.38.0), Unbound (1.22.0), Zot (v2.1.5), restic (0.18.0) e GLAuth (v2.4.0). O módulo `aplicacao` **não tem imagem padrão**, e recusa `dokploy/dokploy` (que inclui `/proprietary`), a não ser que a varredura da tarefa T1 de `servidores/servidor-de-aplicacao` autorize (`aceitar_imagem_upstream`).
5. **Blocky como único backend de filtro implementado.** A pergunta 1 de `dns-e-filtragem` (AdGuard x Blocky) segue em aberto, e o módulo recusa outro valor de `filtro`. A medição da #51 dá ao Blocky a menor RAM (cerca de 100 MiB) e a maior vazão entre os filtros.
