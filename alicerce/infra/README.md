# alicerce/infra

Módulos OpenTofu que montam uma prefeitura a partir do tenant. O HCL é compatível com Terraform e usa só providers livres. Estudo, fontes e licenças em [ESTUDO.md](ESTUDO.md). Contrato do arquivo de entrada em [CONTRATO-TFVARS.md](CONTRATO-TFVARS.md).

**Specs:** [gestao/configuracao-como-codigo](../../docs/specs/gestao/configuracao-como-codigo/spec.md), [identidade/servidor-de-identidade](../../docs/specs/identidade/servidor-de-identidade/spec.md), [servidores/servicos-de-base](../../docs/specs/servidores/servicos-de-base/spec.md), [servidores/dns-e-filtragem](../../docs/specs/servidores/dns-e-filtragem/spec.md), [servidores/servidor-de-aplicacao](../../docs/specs/servidores/servidor-de-aplicacao/spec.md), [servidores/beta-workspace](../../docs/specs/servidores/beta-workspace/spec.md).
**ADRs:** [gestao/opentofu-em-vez-de-terraform](../../docs/adr/gestao/opentofu-em-vez-de-terraform.md), [gestao/tudo-como-codigo](../../docs/adr/gestao/tudo-como-codigo.md), [servidores/edicoes-servidor-keycloak-dokploy](../../docs/adr/servidores/edicoes-servidor-keycloak-dokploy.md), [servidores/cloudflare-somente-workers-e-access](../../docs/adr/servidores/cloudflare-somente-workers-e-access.md), [identidade/servidor-de-dominio-ucs](../../docs/adr/identidade/servidor-de-dominio-ucs.md).

## Árvore

```
alicerce/infra/
├── README.md  ESTUDO.md  CONTRATO-TFVARS.md
├── tfvars.schema.json        contrato beta.tfvars/v1 (JSON Schema)
├── validar_tfvars.py         valida um tfvars contra o esquema
├── tofu.sh                   roda o OpenTofu pela imagem oficial (sem instalar nada)
├── testar.sh                 `make test-infra`
├── testes/                   tfvars inválidos que o esquema precisa rejeitar
├── modulos/
│   ├── tenant-base/          valida e normaliza o tenant (sem recursos)
│   ├── keycloak-realm/       realm, clientes OIDC, grupos, MFA, IdPs, federação LDAP
│   ├── keycloak-servidor/    contêiner Keycloak (laboratório e nó único)
│   ├── diretorio/            LDAP de teste ou ligação ao UCS/Samba AD + vm_spec
│   ├── servicos-base/        espelho OCI (Zot), Samba, CUPS; dhcp_config
│   ├── dns-filtro/           Blocky + Unbound
│   ├── backup/               restic
│   ├── aplicacao/            Dokploy (núcleo Apache), desligado por padrão
│   ├── workspace/            esqueleto opcional
│   └── cloudflare-opcional/  só Workers e Access
├── tenants/exemplo-betim/    root do tenant de exemplo (porte G); só validado
└── ambientes/laboratorio/    root da prefeitura de laboratório em Docker; aplicado e destruído
```

Cada módulo tem `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `README.md` e `tests/*.tftest.hcl`.

## Contrato

O root recebe uma variável `tenant`, preenchida por `tenant.auto.tfvars.json`. O renderizador de `config/renderizadores/` gera esse arquivo a partir do `tenant.yaml`. Os campos são os do `tenant.yaml`, sem segredos (só `sops://`). O esquema rejeita campo desconhecido. Detalhes em [CONTRATO-TFVARS.md](CONTRATO-TFVARS.md). Segredos entram por `TF_VAR_segredos` (mapa) e `TF_VAR_<nome>`, vindos do SOPS da CI.

## Como usar

```
# Estático (sem Docker): esquema do tfvars e estrutura dos módulos
sh alicerce/infra/testar.sh

# Com Docker: fmt -check, validate e tofu test de todos os módulos e roots
BETA_COM_DOCKER=1 sh alicerce/infra/testar.sh

# Prefeitura de laboratório em contêineres (CA7: um comando sobe tudo)
alicerce/infra/ambientes/laboratorio/lab.sh subir
alicerce/infra/ambientes/laboratorio/lab.sh verificar
alicerce/infra/ambientes/laboratorio/lab.sh destruir
```

`lab.sh` gera as senhas de laboratório em `ambientes/laboratorio/.segredos-lab/` (fora do Git), liga a cifra de estado (`pbkdf2` + `aes_gcm`, `enforced`) e roda o `tofu` pela imagem `ghcr.io/opentofu/opentofu:1.13` com o socket do Docker montado. Variáveis: `BETA_TOFU_IMAGEM`, `BETA_LAB_PORTA_KEYCLOAK` (18080), `BETA_LAB_PORTA_DNS` (15353), `BETA_LAB_PORTA_REGISTRO` (15000). Todos os recursos levam o prefixo `beta-3106705`.

O laboratório sobe: Keycloak (realm `beta-3106705` com 5 clientes, 10 grupos, fluxo de MFA e federação LDAP), GLAuth (LDAP de teste), Blocky + Unbound, Zot (espelho OCI) e restic.

## Como a CI do tenant usaria

1. O renderizador gera `tenant.auto.tfvars.json` a partir do `tenant.yaml` no repositório do tenant, e `validar_tfvars.py` o valida.
2. `tofu fmt -check`, `tofu validate` e `tofu test` rodam no núcleo (esta pasta, por tag assinada) e no root do tenant.
3. `tofu plan -out` com `TF_ENCRYPTION` vindo do SOPS. O plano é cifrado (`plan { enforced = true }`) e publicado na revisão.
4. Merge aprovado pelo dono do tenant dispara `tofu apply` do plano. O estado fica no runner (`local` cifrado) ou em S3 compatível.
5. Análise estática (tflint, Checkov, `trivy config`) entra como etapa extra. Ainda não foi rodada (ver ESTUDO.md, seção 4).
6. `make test-infra` roda `testar.sh` sem Docker no CI do monorepo, e com `BETA_COM_DOCKER=1` num job separado.

O root de um tenant real copia `tenants/exemplo-betim/` e aponta `source` para o núcleo na tag assinada (`config/` define a herança). O repositório do tenant guarda só o tfvars gerado e o root.

## O que foi verificado

Ver a tabela na resposta da tarefa e em ESTUDO.md. Resumo: `fmt -check`, `validate` e `tofu test` passam em 10 módulos e no root de exemplo. O laboratório rodou `apply`, `verificar`, `plan` sem deriva e `destroy` em contêineres reais. Instalar UCS ou Samba AD, Dokploy com Swarm, Samba com Kerberos, CUPS, DHCP e a cópia imutável **não foram provados** e dependem de máquina real `[humano]`.

## Limites conhecidos

- A federação LDAP do laboratório sincroniza usuários e associa aos grupos (`lab.sh verificar` falha se `ana.teste` e `ti.teste` não estiverem nos grupos esperados). O mapeamento com AD (`member`, tipo `DN`) usa a mesma configuração, mas não foi exercitado contra um AD real `[humano]`.
- O fluxo de MFA existe e está ligado como `browserFlow`. O login com segundo fator **não foi exercitado**.
- Entra, Google e gov.br não foram criados no laboratório (sem segredos). Os recursos só passaram por `tofu test` com provider simulado.
- `prevent_destroy` não é usado: o destroy de laboratório precisa funcionar. Em produção, proteger o volume do espelho e do Keycloak por política da CI (`[humano]`).
