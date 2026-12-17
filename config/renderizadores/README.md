# config/renderizadores/

Gera, a partir do tenant composto e validado, os arquivos que cada componente consome. Contrato dono: [`gestao/configuracao-como-codigo`](../../docs/specs/gestao/configuracao-como-codigo/plan.md) (seção 3). Estudo e lacunas: [ESTUDO.md](ESTUDO.md).

```sh
.venv/bin/python config/renderizadores/renderizar.py --tenant config/tenants/exemplo-betim --saida /tmp/saida \
    [--so chromium,desktop,identidade,keycloak,opentofu,perfis] [--tema-id ID] [--tema-update-url URL]
```

O comando valida o tenant primeiro (mesmas regras de `config/ferramentas/validar.py`) e não grava nada se houver erro ou se alguma saída tiver padrão de segredo. Cada renderizador é determinístico: mesma entrada, mesmos bytes (há teste). A saída inclui `renderizados.json` com o sha256 de cada arquivo.

| Renderizador | Saída | Consumidor |
|---|---|---|
| `chromium.py` | `chromium/<secretaria>/managed/*.json`, `initial_preferences`, `navegador.origem.json` | `estacao/navegador-gerenciado`. Chama `estacao/politicas/chromium/render.py` (não duplica a lógica) |
| `desktop.py` | `desktop/<secretaria>/dconf/db/beta.d/10-tenant` e `locks/10-tenant`, `xfce/kioskrc`, `xfce/xfconf/xfce4-screensaver.xml`, `kde/kdeglobals`, `kde/kscreenlockerrc` | `estacao/politicas-da-estacao`. Mesmo layout de `estacao/politicas/desktop/`, somando-se ao `00-travas` do núcleo |
| `identidade.py` | `etc/sssd/sssd.conf`, `etc/krb5.conf`, `etc/sudoers.d/beta`, `usr/share/pam-configs/beta-mkhomedir`, `etc/beta/*` e `modos.json` | `identidade/identidade-na-estacao` (SSSD, sudo e home da estação). Provado contra o Samba AD de `alicerce/identidade/laboratorio-ad` |
| `keycloak.py` | `keycloak/realm-<realm>.json` e `keycloak/variaveis-de-ambiente.json` | `identidade/servidor-de-identidade` (keycloak-config-cli). Federação LDAP por tipo de diretório (AD ou LDAP POSIX), com mapeadores de `username`, e-mail, nome e grupos; `mapeamento_grupos` vira papel Beta |
| `tfvars.py` | `opentofu/tenant.auto.tfvars.json` e uma cópia do esquema em `opentofu/tfvars.schema.json` | `alicerce/infra` (OpenTofu). Contrato `beta.tfvars/v1` **definido pelo infra** (`alicerce/infra/CONTRATO-TFVARS.md` e `tfvars.schema.json`); o renderizador projeta o tenant sobre esse esquema e valida a saída contra ele |
| `pacotes.py` | `perfis/<perfil>.json` (módulos, apps, pacotes por família de distro) e `perfis/indice.json` | `estacao/instalador-e-provisionamento` |

## No pacote assinado

```sh
.venv/bin/python config/ferramentas/gerar_pacote.py --tenant DIR --saida DIR --renderizar
```

Põe tudo em `renderizados/` dentro do pacote, com hash no manifesto. Sem `--renderizar` o pacote é o mesmo de antes.

## Regras que os renderizadores seguem

- **Nunca afrouxam uma trava do núcleo.** Só acrescentam chaves que restringem (o desktop omite uma chave que seria `false` onde o núcleo fixa `true`).
- **Nenhum segredo na saída.** O realm usa `$(env:BETA_...)`; a lista de nomes fica em `variaveis-de-ambiente.json`. O keycloak-config-cli só substitui se `IMPORT_VARSUBSTITUTION_ENABLED=true`. Os valores vêm do SOPS (veja [`../assinatura/`](../assinatura/README.md)): `sops exec-env segredos/identidade.sops.yaml '...'`, com os nomes das chaves do arquivo iguais aos nomes das variáveis.
- **O realm é validado contra a documentação oficial do Keycloak.** `keycloak/representacoes.json` guarda nomes e tipos extraídos do OpenAPI oficial; para atualizar, rode `python3 keycloak/extrair_representacoes.py > keycloak/representacoes.json` (precisa de rede).
- **O contrato de tfvars é do infra.** O renderizador lê `alicerce/infra/tfvars.schema.json`: copia só o que o esquema lista, na ordem dele, e recusa a saída se o esquema recusar. Campo novo do tenant só chega ao OpenTofu depois que o infra o listar. `tenant.tfvars.schema.json` desta pasta é um rascunho obsoleto (marcado `deprecated`), a remover.

## Como acrescentar um renderizador

1. Crie `meunome.py` com `renderizar(ctx) -> dict[str, bytes]` (caminho relativo para conteúdo). Sem relógio, sem ambiente, sem ordem de dicionário não fixada.
2. Registre em `RENDERIZADORES` de `renderizar.py`.
3. Acrescente teste em `tests/test_renderizadores.py` (inclua o de determinismo, que cobre todos).

## Testes

```sh
sh config/renderizadores/testar.sh        # ou: make test-config
```

Roda `unittest` (47 testes, sem rede e sem Docker) e uma renderização do tenant de exemplo. Dependências: `config/ferramentas/requirements.txt` (PyYAML, jsonschema). Não há dependência nova.

**O que só se confirma em máquina real `[humano]`:** `dconf update` e efeito das chaves em sessão GNOME, Xfce e KDE; importação do realm em um Keycloak real; `tofu validate` com o módulo raiz de `alicerce/infra` (ainda sem código); nomes de pacote nas bases Debian 13 e Fedora.
