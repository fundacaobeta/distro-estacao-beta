# config/assinatura/

Assinatura do pacote e do ponteiro de canal, cadeia de confiança Fundação → tenant, revogação, verificação da tag do núcleo, agente de pull de referência e segredos com SOPS + age. Contrato dono: [`gestao/configuracao-como-codigo`](../../docs/specs/gestao/configuracao-como-codigo/plan.md) (3.4, 3.5 e 3.7). Estudo, escolhas e lacunas: [ESTUDO.md](ESTUDO.md).

**Ferramenta escolhida: minisign (Ed25519), chaves próprias.** Cosign keyless fica de fora (depende do Sigstore público e grava metadados em log público).

## Programas necessários

| Para | Programa | Licença |
|---|---|---|
| Assinar (`assinar.sh`) | `minisign` (C, ISC, ou Go, MIT) | livre |
| Verificar (`verificar.py`, `puxar.sh`) | Python 3 e `curl` (só para https). Pacote `.tar.zst` pede Python 3.14+ ou o programa `zstd` | livre |
| Segredos | `age` (BSD-3), `sops` (MPL-2.0) | livre |
| Tag do núcleo | `git` e, para tag com chave SSH, `ssh-keygen` | livre |

Nada é instalado globalmente por estes scripts. Para testar sem instalar, compile em uma pasta e aponte `BETA_BIN`:

```sh
GOBIN=/tmp/beta-bin go install aead.dev/minisign/cmd/minisign@latest \
  && GOBIN=/tmp/beta-bin go install filippo.io/age/cmd/age@latest \
  && GOBIN=/tmp/beta-bin go install filippo.io/age/cmd/age-keygen@latest \
  && GOBIN=/tmp/beta-bin go install github.com/getsops/sops/v3/cmd/sops@latest
BETA_BIN=/tmp/beta-bin sh config/assinatura/testar.sh
```

(`go install` precisa de rede e do Go. Em Debian e Fedora, `minisign`, `age` e `sops` podem vir do repositório da distro; a disponibilidade e a versão não foram verificadas.) As dependências Python são as de `config/ferramentas/requirements.txt` (PyYAML, jsonschema); o verificador em si usa só a biblioteca padrão.

## Arquivos

| Arquivo | Função |
|---|---|
| `assinar.sh` | `gerar-chave`, `autorizacao`, `revogacao`, `pacote` (assina `pacote-*.tar.*` e `canais/*.json`) |
| `emitir.py` | Gera o JSON da autorização do tenant e da lista de revogação (chamado por `assinar.sh`) |
| `minisign_py.py` | Verificação minisign e Ed25519 em Python puro, só biblioteca padrão |
| `verificar.py` | `cadeia`, `nucleo` (tag assinada), `extrair`, `trocar` (troca atômica de link) |
| `puxar.sh` | Agente de pull de referência (ciclo de plan.md 3.5, passos 2 a 7) |
| `segredos/segredos.sh`, `segredos/refs.py` | Fluxo `sops://` com age |
| `tests/` | 25 testes de assinatura e 14 de segredos; chaves geradas em pasta temporária a cada execução |
| `testar.sh` | Roda tudo (sem rede, sem Docker) |

## Fluxo de ponta a ponta

```sh
# 1. cerimônia (uma vez; chave com senha, offline, duas pessoas [humano])
sh config/assinatura/assinar.sh gerar-chave fundacao  /cofre/fundacao    # fundacao.key (secreta) e fundacao.pub (vai na imagem)
sh config/assinatura/assinar.sh gerar-chave tenant-betim /cofre/betim    # chave do tenant

# 2. a Fundação autoriza a chave do tenant e publica a lista de revogação (validade curta)
sh config/assinatura/assinar.sh autorizacao --chave-fundacao /cofre/fundacao/fundacao.key --tenant prefeitura-betim-exemplo \
    --pub /cofre/betim/tenant-betim.pub --dias 365 --serial 1 --saida espelho-fundacao/
sh config/assinatura/assinar.sh revogacao --chave-fundacao /cofre/fundacao/fundacao.key --serial 1 --dias 7 --saida espelho-fundacao/

# 3. o pipeline do tenant gera, assina e publica
.venv/bin/python config/ferramentas/gerar_pacote.py --tenant DIR --saida saida/ --renderizar
sh config/assinatura/assinar.sh pacote --chave /cofre/betim/tenant-betim.key --tenant prefeitura-betim-exemplo --saida saida/
#    copie saida/pacote-*.{tar.zst,minisig} e saida/canais/ para o espelho HTTPS do tenant

# 4. a estação puxa (timer systemd chama isto; o atraso aleatório fica no timer)
sh config/assinatura/puxar.sh --tenant prefeitura-betim-exemplo --canal piloto --fundacao-pub /etc/beta/fundacao.pub \
    --estado /var/lib/beta/pacote --espelho-tenant https://espelho.exemplo/tenant --espelho-fundacao https://espelho.exemplo/fundacao \
    --simular 'beta-aplicar --check' --aplicar 'beta-aplicar' --saude 'beta-saude'
```

O `minisign -S` pede a senha da chave no terminal. Em CI use uma chave sem senha **apenas** de tenant de baixo risco, ou um token de hardware `[humano]`; a chave da Fundação nunca fica em CI.

### Códigos de saída de `puxar.sh`

`0` aplicado ou nada novo · `1` uso · `2` recusado pela verificação (nada mudou) · `3` simulação, aplicação ou saúde falhou (voltou ao anterior) · `4` sem rede e sem cache válido · `5` outro `puxar` em curso.

Estado em `--estado`: `versoes/<hash>`, `atual` e `anterior` (links), `meta/` (cache dos metadados da Fundação), `emitido_em` e `revogacao.serial` (marcas que só avançam), `relato.json` (hash, hora, resultado e tenant; sem nome de usuário).

**Limites do agente de referência:** não aplica a configuração (chama o `--aplicar`), não decide "mais de X itens apagados" (plan.md passo 4: o gancho `--simular` decide), não retira um pacote já aplicado que uma revogação nova proíba (só recusa os próximos) e não sorteia atraso. O agente de produção é o BETA Agente (Rust); veja a recomendação no ESTUDO.

## Tag assinada do núcleo

```sh
python3 config/assinatura/verificar.py nucleo --lock tenant/nucleo.lock --repo-nucleo /caminho/do/clone \
    --allowed-signers /etc/beta/allowed_signers
```

Confere `git tag -v v<versao>` (assinatura SSH das chaves em `allowed_signers`; sem `--allowed-signers` usa o GPG) e que o sha256 de `config/nucleo` na tag é o do `nucleo.lock`. O CI do tenant deve rodar isso antes de empacotar.

## Segredos (SOPS + age)

Convenção: `sops://ARQUIVO/CHAVE` fica em `segredos/ARQUIVO.sops.yaml`, chave `CHAVE`. O valor em claro nunca entra no tenant: o validador (`config/ferramentas/validar.py`) recusa campo sensível sem `sops://`.

```sh
S=config/assinatura/segredos/segredos.sh
sh $S gerar-chave /cofre/tenant/ci.agekey                  # imprime a chave PÚBLICA (age1...)
sh $S gerar-chave /cofre/guarda/guarda.agekey              # segunda chave: guarda dupla (plan.md 3.7)
sh $S iniciar TENANT_DIR age1...CI age1...GUARDA           # grava .sops.yaml (só chaves públicas)
printf '%s' "$VALOR" | sh $S definir TENANT_DIR sops://backup/credencial-s3   # cria ou atualiza; valor pela entrada padrão
SOPS_AGE_KEY_FILE=/cofre/tenant/ci.agekey sh $S ler TENANT_DIR sops://backup/credencial-s3
SOPS_AGE_KEY_FILE=... sh $S editar TENANT_DIR backup       # abre no $EDITOR, decifrado
sh $S rotacionar TENANT_DIR                                # depois de mudar os destinatários do .sops.yaml
sh $S checar TENANT_DIR                                    # sem chave privada: toda referência existe e está cifrada
```

O `checar` deve rodar no CI do tenant. O tenant de exemplo (`config/tenants/exemplo-betim`) cita `sops://identidade/entra-cliente` e `sops://backup/credencial-s3` e **não** traz os arquivos cifrados de propósito; por isso `checar` falha nele (há teste que cria os dois e confirma que passa). O runner decifra com `sops exec-env` e entrega ao `keycloak-config-cli` as variáveis listadas em `keycloak/variaveis-de-ambiente.json` (veja [`../renderizadores/`](../renderizadores/README.md)). O pacote assinado **não** leva `segredos/` nem `.sops.yaml` (há teste).

## O que os testes cobrem

`sh config/assinatura/testar.sh` (ou `make test-config`): 52 testes, ~50 s. Rodei com `/bin/sh` do macOS e com `dash` (`BETA_SH=dash`), mais `shellcheck -s sh` sem avisos. Sem `minisign`, `age` ou `sops` no PATH, os testes que dependem deles são pulados com aviso (`BETA_EXIGIR_FERRAMENTAS=1` transforma em erro, para o CI).

**Só em máquina real `[humano]`:** cerimônia de chaves e guarda dupla; teste de `puxar.sh` contra espelho HTTPS com `curl`; revogação em máquina offline por semanas; aplicação real (Ansible local) e saúde (login ainda funciona); `git tag -v` com a chave da Fundação de verdade; verificação em Rust.
