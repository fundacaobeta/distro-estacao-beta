# Contrato `beta.tfvars/v1`: `tenant.auto.tfvars.json`

Este arquivo é a entrada dos módulos OpenTofu de `alicerce/infra`. O renderizador (`config/renderizadores/`) o gera a partir do `tenant.yaml`. **O contrato é definido aqui**: o renderizador se adapta a ele. A forma legível por máquina é [`tfvars.schema.json`](tfvars.schema.json) (JSON Schema 2020-12). Se o documento e o esquema divergirem, vale o esquema.

## Regras

1. **Uma variável só.** O arquivo tem uma chave de topo, `tenant`, que o OpenTofu lê como `variable "tenant"`. O nome do arquivo termina em `.auto.tfvars.json`, então o `tofu` o carrega sem `-var-file`.
2. **Subconjunto do `tenant.yaml`.** Os nomes e a estrutura são os do `tenant.yaml` (`config/esquema/tenant.v1.schema.yaml`). O renderizador copia os campos listados abaixo e descarta o resto. Campos fora da lista são **rejeitados** (`additionalProperties: false`), para que nada entre sem revisão.
3. **Sem segredos.** Um segredo aparece só como referência `sops://...` (`segredo_ref`). O valor chega ao OpenTofu por `TF_VAR_segredos` ou `TF_VAR_<nome>` na CI, vindo do SOPS. O esquema exige o prefixo `sops://` em todo `segredo_ref`.
4. **Sem dados pessoais.** Nenhum campo de pessoa. Contas de teste existem só no laboratório e nascem no `apply`.
5. **Determinismo.** O renderizador não escreve data, hora, nem caminho absoluto. A mesma entrada gera o mesmo arquivo, byte a byte (JSON com chaves na ordem do esquema, recuo de 2 espaços).
6. **Versão.** `tenant.esquema_tfvars` vale `beta.tfvars/v1`. Mudança incompatível cria `v2` e um guia de migração. Campo novo opcional não muda a versão.

## Campos

`obrig.` = obrigatório. Os demais têm padrão no módulo `tenant-base` (`modulos/tenant-base/variables.tf`).

| Caminho em `tenant` | Tipo | Origem no `tenant.yaml` | Uso |
|---|---|---|---|
| `esquema_tfvars` (obrig.) | `"beta.tfvars/v1"` | constante | versão do contrato |
| `orgao` (obrig.) | slug | `orgao` | rótulo e nome de exibição |
| `ibge` | 7 dígitos ou `null` | `ibge` | prefixo de nomes: `beta-<ibge>` |
| `esfera`, `uf`, `topologia` | texto | idem | rótulo |
| `porte` (obrig.) | `P` \| `M` \| `G` | `porte` | dimensionamento das VMs |
| `dominio` (obrig.) | DNS em minúsculas | `dominio` | URIs de retorno OIDC, hosts dos aplicativos |
| `nucleo.versao`, `nucleo.canal` | texto | `nucleo` | rótulo |
| `identidade.realm` (obrig.) | `beta-<ibge>` ou `beta-<slug>` | `identidade.realm` | nome do realm. `master` é recusado |
| `identidade.maquina` (obrig.) | `provedor`, `dominio`, `kerberos_realm`, `login_nuvem`, `replicas` | `identidade.maquina` | módulo `diretorio` |
| `identidade.aplicacao.provedores[]` | `{tipo: ldap\|entra\|google, ref?, tenant_id?, segredo_ref?}` | `identidade.aplicacao.provedores` | IdPs do realm |
| `identidade.aplicacao.govbr` | `{habilitar, cliente_por}` | idem | IdP gov.br (cidadão) |
| `identidade.mfa` | `{aplicacao: [totp, webauthn], exigir_para: [beta-*, org-*]}` | `identidade.mfa` | fluxo de MFA por grupo |
| `identidade.mapeamento_grupos` | mapa grupo Beta → lista de grupos do diretório | idem | documentação e aninhamento no diretório |
| `secretarias` | mapa `slug → {grupo: sec-<slug>, perfil?}` | `secretarias` | grupos `sec-*` |
| `apps` | lista de slugs | `apps` | cliente `app-<nome>` por aplicativo |
| `servicos_base.*` | `arquivos`, `impressao`, `dhcp`, `implantacao`, `espelho`, `backup` | `servicos_base` | módulo `servicos-base` |
| `dns` | `{filtro: blocky, upstream_dot[], listas_bloqueio[{nome,url https}], dominios_bloqueados[], dominios_permitidos[]}` | **novo**, ver abaixo | módulo `dns-filtro` |
| `backup` | `{habilitado, destino, retencao_dias, segredo_ref}` | `backup` | módulo `backup` |
| `cloudflare` | `{workers[], access}` | `cloudflare` | só liga o módulo opcional |

## O que o renderizador precisa fazer

1. **Copiar** os campos acima do `tenant.yaml` já validado e composto (`config/ferramentas/compor.py`), sem alterar valores.
2. **Renomear nada.** Todos os nomes são os do `tenant.yaml`, com uma exceção prevista abaixo.
3. **Omitir** o que não está na tabela: `perfis`, `politicas`, `navegador`, `edicoes`, `uem`, `agente_pull`, `atualizacao`, `travas`, `git`. Eles pertencem a outros renderizadores.
4. **Bloco `dns` (novo).** O `tenant.yaml` ainda não tem `dns`. Até a spec `servidores/dns-e-filtragem` definir o bloco no tenant, o renderizador emite `dns` a partir de `navegador.sites_bloqueados` (para `dominios_bloqueados`) e de `navegador.sites_liberados` sem curinga (para `dominios_permitidos`), e deixa o resto vazio. `filtro` só aceita `blocky`.
5. **Validar** a saída com `alicerce/infra/validar_tfvars.py <arquivo>` antes de gravar. A CI do tenant repete a validação.

## Saídas que o OpenTofu devolve ao tenant

Os módulos expõem, entre outras: `realm`, `clientes` (client_id dos clientes OIDC), `idps_pendentes` (provedores sem segredo, pulados), `vm_servidor_de_dominio` (especificação da VM para o provedor de VMs), `dhcp_config` (opções de DHCP para o Ansible). Segredos de clientes OIDC saem como `sensitive` e vão ao SOPS, nunca ao log.

## Exemplo

[`tenants/exemplo-betim/tenant.auto.tfvars.json`](tenants/exemplo-betim/tenant.auto.tfvars.json) corresponde ao `config/tenants/exemplo-betim/tenant.yaml`. [`ambientes/laboratorio/tenant.auto.tfvars.json`](ambientes/laboratorio/tenant.auto.tfvars.json) é a versão de laboratório (domínio `.invalid`, porte P).
