# config/: contrato executavel do tenant (`beta.tenant/v1`)

Esta pasta torna executavel o contrato definido em
[`docs/specs/gestao/configuracao-como-codigo`](../docs/specs/gestao/configuracao-como-codigo/plan.md) (secao 3).
Configuracao invalida e rejeitada antes de chegar a qualquer maquina, com mensagem em portugues.

| Pasta | Conteudo |
|---|---|
| `esquema/tenant.v1.schema.yaml` | Esquema JSON Schema 2020-12 (escrito em YAML) com `x-descricao`, `x-impacto` e `x-risco` em cada campo |
| `nucleo/` | Nucleo Beta: `padroes.yaml` (substituiveis), `travas.yaml` (so reforcaveis), `estados/<UF>.yaml`, `VERSAO` |
| `tenants/exemplo-betim/` | Tenant ficticio de homologacao (sem dado pessoal e sem segredo; segredos so como `sops://...`) |
| `ferramentas/` | `compor.py`, `validar.py`, `gerar_pacote.py` e `tests/` |

## Fluxo: PR, validacao, pacote, estacao

```
Pessoa tecnica --------> PR no repositorio do tenant <-------- bot do painel (so abre PR)
Orgao sem TI -> formulario -/              |
                                           v
   CI (scripts portateis, iguais em GitHub, Forgejo ou GitLab)
     1. validar.py        compoe as camadas, confere travas, esquema, regras entre campos,
                          segredos, excecoes e nucleo.lock
     2. gerar_pacote.py   gera pacote-<sha256>.tar.zst + indice + ponteiro do canal
     3. assinar           minisign (ou cosign com chave local) - passo do pipeline de release [humano guarda a chave]
     4. publicar          espelho HTTP estatico: pacote + canais/<canal>.json
                                           |
                                           v
   Estacao (agente de pull, timer systemd): busca o ponteiro, baixa se o hash mudou,
   verifica assinatura e validade, simula, aplica em ordem fixa, volta se a saude falhar, relata o hash.
```

A estacao nunca clona o Git. A verdade humana e o Git; a verdade da maquina e o pacote assinado.

### Camadas e travas

`nucleo -> estado -> consorcio (opcional) -> orgao -> secretaria -> maquina`.

* **Padrao**: qualquer camada inferior pode substituir (dicionarios fundem, listas substituem, `null` remove).
* **Trava**: so pode ser reforcada. As regras ficam em `nucleo/travas.yaml`: `fixo`, `ordem`,
  `numero_minimo`, `numero_maximo`, `conjunto_minimo`, `conjunto_maximo`. Afrouxar ou remover uma trava
  reprova a composicao e a mensagem diz a camada, o campo, o valor antigo e o novo.
* **Escopo**: `secretaria` so mexe em `perfil`, `grupos`, `impressoras`, `navegador`, `travas` e `apps`;
  `maquina` nao mexe em `apps`.
* **Travas do nucleo (1.0.0)**: nenhuma instalacao sem TI, sem Flatpak de usuario, USB bloqueado por padrao,
  sem sudo local, sem boot por pendrive, sem LDAP sem TLS, Chromium como navegador, ArtCraft como escritorio,
  custo zero de licenca, RAM minima de 2 GB e 64 bits, MFA para `beta-ti`, `beta-admin-tenant` e `beta-suporte`.
  Os limites numericos marcados `proposta: true` (sessao, cache offline, retencao minima) ainda nao foram confirmados pelo dono.

### Excecoes

`excecoes/<nome>.yaml` registra `alvo`, `justificativa`, `dono` e `vencimento`. Vencida reprova; a 15 dias do
vencimento a validacao avisa. Nesta fase a excecao e so registro validado: ainda nao relaxa nenhuma trava.

### Painel

O painel nao edita o servidor. Ele le o esquema (`x-descricao`, `x-impacto`, `x-risco`) para montar formularios
e explicar o efeito em portugues, e abre um PR no repositorio do tenant (piloto: formulario de issue mais bot).
O bot so abre PR; nao faz merge e nao le segredo. Campo de `x-risco: alto` e trava pedem dois aprovadores.
O PR passa pelas mesmas verificacoes de qualquer edicao manual. A parte do painel e do bot nao esta
implementada aqui.

## Uso

Testado somente com Python 3.15. O codigo nao usa recurso novo alem do zstd (embutido a partir do 3.14; antes disso o pacote sai em `tar.gz`).

```sh
python3 -m venv .venv && . .venv/bin/activate
pip install -r config/ferramentas/requirements.txt

python config/ferramentas/validar.py --tenant config/tenants/exemplo-betim
python config/ferramentas/compor.py  --tenant config/tenants/exemplo-betim --maquina bt-saude-0002
python config/ferramentas/compor.py  --tenant config/tenants/exemplo-betim --atualizar-lock   # apos mudar o nucleo
python config/ferramentas/gerar_pacote.py --tenant config/tenants/exemplo-betim --saida SAIDA \
       --data-emissao 2026-01-15T12:00:00Z --raiz-politicas .
python config/ferramentas/gerar_pacote.py --verificar SAIDA/pacote-<hash>.tar.zst
python -m pytest config/ferramentas/tests          # ou: cd config/ferramentas && python -m unittest discover -s tests
```

Caminhos padrao: a pasta `config/` do script, ou a variavel `BETA_CONFIG_RAIZ`. Todos aceitam argumentos.
Use `--raiz-politicas .` (raiz do repositorio) para conferir e embutir os arquivos de `estacao/politicas/`.
Sem essa opcao o pacote lista as politicas como `politicas_pendentes` no manifesto.

## Pacote

`pacote-<sha256>.tar.zst`, onde `<sha256>` e o hash do tar sem compressao (nao depende da versao do compressor).
Dentro: `manifest.json` (hash por arquivo, versao e hash do nucleo, tenant, emissao e validade), `orgao.json`,
`secretarias/*.json`, `maquinas/*.json`, `travas.json` e as politicas. O tar usa nomes ordenados, mtime da emissao,
dono 0 e formato GNU. Mesma entrada e mesma `--data-emissao` geram os mesmos bytes.
O renderizador recusa o pacote se achar chave privada, token, credencial em URL, CPF ou campo sensivel em texto claro.

### Assinatura (nao feita aqui)

O pacote e o ponteiro `canais/<canal>.json` saem **sem assinatura**. O pipeline de release assina, com a chave do
tenant guardada offline (cadeia: chave da Fundacao autoriza a chave do tenant) [humano]. Exemplo com minisign (ISC):

```sh
minisign -Sm pacote-<hash>.tar.zst canais/piloto.json     # gera .minisig ao lado de cada arquivo
minisign -Vm pacote-<hash>.tar.zst -p tenant.pub          # verificacao na estacao
```

Com cosign (Apache-2.0), somente com chave local, sem Sigstore publico:
`cosign sign-blob --key tenant.key --output-signature pacote-<hash>.sig pacote-<hash>.tar.zst`.
A escolha final da ferramenta e de `seguranca/cadeia-de-software-segura`.

## Divergencias e limites desta fase

* **JSON Schema em vez de CUE.** O CUE nao estava instalado e a spec o trata como candidato sujeito a PoC. A
  composicao e as travas ficaram em Python (`compor.py`); a spec preve a alternativa (JSON Schema + regras de trava).
* Os renderizadores da CA4 (politica do Chromium, dconf, regras de dispositivo, realm do Keycloak, `tfvars`) nao
  existem. O pacote leva a configuracao composta em JSON canonico.
* Nao ha verificacao de assinatura, SBOM (`sbom: null`), lista de revogacao nem verificacao de que a tag do nucleo e assinada.
  `nucleo.lock` confere versao e hash contra o nucleo local.
* Dos criterios de aceite: CA2, CA3 e a parte reprodutivel de CA4 (pacote) tem teste. CA1 tem um tenant (Betim, porte G);
  os portes P e M e os invalidos sao gerados por mutacao nos testes, nao como tenants publicados.
