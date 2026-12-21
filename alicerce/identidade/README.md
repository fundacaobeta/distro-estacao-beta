# alicerce/identidade

Diretório (UCS ou Samba AD) e Keycloak como broker de identidade do BETA Alicerce.

**Estado: protótipo provado em contêiner arm64.** Existe código e laboratório, mas nada rodou em servidor real, em máquina de 2 GB nem em x86-64. O UCS, que a spec prefere como diretório, **não** tem prova de conceito: o laboratório usa um Samba AD DC como substituto.

## O que existe

| Caminho | O que é | Nível de prova |
|---|---|---|
| [`laboratorio-ad/`](laboratorio-ad/README.md) | Samba AD DC 4.22 (Debian 13), estação Debian 13 com SSSD 2.10, realmd e adcli, e Keycloak 26.4.7 com federação LDAP. Oito scripts numerados e `testar.sh` | Provado em contêiner arm64 (resultados em [`laboratorio-ad/ESTUDO.md`](laboratorio-ad/ESTUDO.md)) |
| `../../config/renderizadores/identidade.py` e `keycloak.py` | Geram `sssd.conf`, `krb5.conf`, `sudoers.d/beta`, pam-config de home 0700 e o realm do Keycloak a partir do `tenant.yaml` | Testados e aplicados no laboratório; o `ESTUDO.md` registra defeitos achados e corrigidos |
| `../infra/modulos/diretorio/` | OpenTofu: GLAuth (LDAP de teste) ou ligação ao UCS ou Samba AD, com `vm_spec` | `tofu test`; GLAuth aplicado no laboratório da prefeitura. A ligação a UCS e Samba real não foi aplicada |
| `../infra/modulos/keycloak-realm/` e `keycloak-servidor/` | OpenTofu: realm `beta-<IBGE>`, clientes OIDC, grupos, MFA, provedores externos, federação LDAP; contêiner do Keycloak | `tofu test`; aplicados no laboratório da prefeitura (`../infra/ambientes/laboratorio/`) |

## Provado no laboratório de contêiner

- Ingresso da estação ao domínio com a conta delegada `svc-ingresso`, com `MachineAccountQuota=0` e recusas medidas fora da OU.
- Grupos e `sudo` por grupo, home 0700 no primeiro login, login offline com cache (14 dias lidos pelo SSSD) e tempo de revogação (3 a 4 s online; 5 a 9 s depois que a estação volta à rede).
- Keycloak 26.4.7 sincroniza 14 usuários do AD sem falha e os grupos batem com o diretório. RAM medida: SSSD 33,5 a 60,9 MiB, Samba AD DC 278 MiB, Keycloak em `start-dev` 682 MiB.

## O que não foi provado

- UCS (prova de conceito ausente) e AD real; Samba em disco de produção (o laboratório usa um `eadb.tdb` que não vale para produção).
- Login gráfico, automount SMB com Kerberos, dia 15 do cache offline, login de usuário pelo fluxo de senha do Keycloak e provedores externos (gov.br, Entra), com segredos fictícios.
- RAM em máquina de 2 GB (`[humano]`, #55), x86-64 e escala de produção.

**Specs**
- [identidade/servidor-de-identidade](../../docs/specs/identidade/servidor-de-identidade/spec.md)
- [identidade/identidade-na-estacao](../../docs/specs/identidade/identidade-na-estacao/spec.md)

**ADRs**
- [identidade/servidor-de-dominio-ucs](../../docs/adr/identidade/servidor-de-dominio-ucs.md)
- [identidade/identidade-multiprovedor-keycloak](../../docs/adr/identidade/identidade-multiprovedor-keycloak.md)
