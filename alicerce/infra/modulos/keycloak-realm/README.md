# keycloak-realm

Realm por tenant conforme `beta.identidade/v1`: clientes OIDC `beta-portal`, `beta-painel`, `beta-control` e `app-<nome>` (code + PKCE S256, sem implícito, sem password grant, URI fixa); escopo `beta` com os claims `groups`, `beta_tenant` e `beta_secretaria`; grupos; fluxo de MFA por papel para os grupos de `mfa.exigir_para`; IdPs Entra, Google e gov.br (criados só com segredo informado); federação LDAP somente leitura. **Grupos do diretório:** `ldap.grupo_classes`, `grupo_membro_atributo` e `grupo_membro_tipo` dizem como o grupo lista os membros (padrão `posixGroup`, `memberUid`, `UID`; para `groupOfNames`, `groupOfUniqueNames` e AD use `member` ou `uniqueMember` com `DN`). **Limites:** o mapeamento `mapeamento_grupos` não é aplicado aqui (aninhe o grupo do diretório no grupo Beta); o atributo `beta_secretaria` depende do perfil de usuário do diretório; os endpoints do gov.br não foram verificados em ambiente real.

**Provedores:** keycloak/keycloak

**Teste:** `alicerce/infra/tofu.sh modulos/keycloak-realm test`
