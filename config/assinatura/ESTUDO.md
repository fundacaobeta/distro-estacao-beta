# Estudo: assinatura do pacote, cadeia de confiança e segredos

Escopo: assinar e verificar o pacote e o ponteiro de canal, a cadeia Fundação → tenant, a revogação, a tag assinada do núcleo, o agente de pull de referência, e os segredos com SOPS + age. Contrato dono: `gestao/configuracao-como-codigo` (plan.md 3.4, 3.5 e 3.7).

## Escolha da ferramenta de assinatura

| Critério | **minisign** | cosign com chave local | cosign keyless | age/SOPS |
|---|---|---|---|---|
| Serve para assinar arquivo e ponteiro | Sim | Sim (`sign-blob`) | Sim | Não: cifra, não assina |
| Algoritmo | Ed25519 (e SLH-DSA nas versões novas) | ECDSA P-256 por padrão (não verificado) | Certificado efêmero (Fulcio) | X25519 |
| Depende de serviço externo para verificar | Não | Não | Sim: Fulcio, Rekor e raiz TUF do Sigstore | Não |
| Metadado do órgão em log público | Não | Não | **Sim**: identidade e artefato entram no Rekor público | Não |
| Verificador pequeno em Rust | `minisign-verify` (MIT, sem dependências) | `sigstore-rs` (Apache-2.0), mais pesado | idem | n/a |
| Licença | ISC (C), MIT (Go) | Apache-2.0 | Apache-2.0 | BSD-3 (age), MPL-2.0 (SOPS) |

**Decisão proposta: minisign com chaves próprias** (Fundação e cada tenant), em linha com plan.md seção 2 ("Sigstore público não entra") e L4 (chaves próprias, guardadas offline).

Soberania do keyless: a verificação keyless exige a raiz de confiança do Sigstore e, em geral, a consulta ao log Rekor público (https://docs.sigstore.dev/logging/overview/: "A public instance of Rekor can be found at rekor.sigstore.dev"). Isso grava num log público o que foi assinado e por quem, e cria dependência de um serviço fora do controle da Fundação, inclusive para uma estação que volta de férias. Seria possível rodar uma instância privada do Sigstore, mas a manutenção (Fulcio, Rekor, TUF, OIDC) não cabe na equipe de 1 IA e 1 a 2 pessoas. Recusado.

Cosign com chave local resolveria o problema de soberania, mas traz um formato (ECDSA, assinatura em base64 sem comentário amarrado) e um verificador maior que o necessário. Sem ganho sobre o minisign para este uso.

### Ferramentas e versões testadas

| Programa | Versão | Origem do binário no teste | Licença (fonte primária) |
|---|---|---|---|
| minisign (Go) | `2.0.0 [Go]` | `go install aead.dev/minisign/cmd/minisign@latest` | MIT (`gh api repos/aead/minisign/license`) |
| minisign (C, referência do formato) | não instalado aqui | pacote da distro ou `jedisct1/minisign` | ISC (`gh api repos/jedisct1/minisign/license`) |
| age | `v1.4.0` | `go install filippo.io/age/cmd/...@latest` | BSD-3-Clause |
| SOPS | `3.13.3` | `go install github.com/getsops/sops/v3/cmd/sops@latest` | MPL-2.0 |

Os binários foram compilados em `/tmp/beta-assinatura-bin` só para os testes (nada instalado globalmente).

### Achados que mudaram o desenho

1. **O minisign Go 2.0 gera chave SLH-DSA por padrão** (`-G`), com arquivos `minisign2.*` e assinatura `.minisig2`. O `-E` gera Ed25519, no formato clássico. `assinar.sh` detecta o aviso `SLH-DSA` no `-h` e passa `-E`. Escolhi Ed25519 clássico porque o verificador mais enxuto e amplamente empacotado (C e `minisign-verify`) o lê sem dúvida. SLH-DSA (resistente a computador quântico) fica como **opção de migração** da chave raiz da Fundação, que vive anos embutida nas imagens. Decisão do dono.
2. **O formato padrão do minisign é "prehashed"** (`ED`): assina o BLAKE2b-512 do arquivo. O formato legado (`Ed`) assina o arquivo inteiro. `verificar.py` recusa o legado por padrão (há teste).
3. **O comentário confiável** (`trusted comment`) é coberto por uma segunda assinatura. Uso-o para amarrar a assinatura ao tipo, ao tenant e ao hash ou canal: `beta.pacote/v1 tenant=X hash=H`, `beta.canal/v1 tenant=X canal=C`. Sem isso, uma assinatura válida de um ponteiro de outro canal serviria em qualquer lugar.
4. **O age 1.4 gera chave híbrida pós-quântica por padrão** (destinatário `age1pq1...` com mais de 1,5 KB). `segredos.sh gerar-chave` usa `-pq=false` (X25519 clássico) quando o programa aceita a opção, para manter compatibilidade com versões de age mais antigas nas bases e destinatários curtos. Revisar quando Debian 13 e Fedora empacotarem age ≥ 1.3 (não verificado).
5. **Verificação em Python puro** (`minisign_py.py`, só biblioteca padrão): ~15 ms por assinatura. Testada contra o vetor do RFC 8032 e contra assinaturas reais do minisign. Serve para o agente de referência não depender de binário extra. Não é constante no tempo, o que não importa para verificar dados públicos.

## Cadeia de confiança implementada

```
chave pública da Fundação (na imagem; fundacao.pub)
  └─ autorizacao-<tenant>.json   assinada pela Fundação: tenant, chave_publica, id_chave, valido_de/ate, serial
       └─ canais/<canal>.json    assinado pela chave do tenant (ponteiro: tenant, canal, pacote=<sha256>, emitido_em)
       └─ pacote-<hash>.tar.zst  assinado pela chave do tenant; manifest.json dentro, com hash por arquivo e valido_ate
revogacao.json                   assinada pela Fundação: serial, emitida_em, valida_ate, chaves_revogadas,
                                 pacotes_proibidos, nucleo_versoes_proibidas
```

Verificações, nesta ordem (`verificar.py`): lista de revogação (assinatura, validade, serial não regride) → autorização do tenant (assinatura da Fundação, tenant igual ao da máquina, janela de validade, chave não revogada) → ponteiro (assinatura da chave autorizada, comentário assinado igual a tenant e canal, `emitido_em` não menor que o último aplicado) → pacote (assinatura, comentário igual a tenant e hash, hash não proibido, sha256 do conteúdo igual ao nome, manifesto confere arquivo por arquivo, sem arquivo fora do manifesto, tenant do manifesto, `valido_ate`, versão do núcleo não proibida). Extração recusa caminho absoluto, `..` e entrada que não seja arquivo comum.

Ataques cobertos por teste: pacote adulterado, pacote sem assinatura, chave de outro tenant, chave sem autorização da Fundação, autorização de outro tenant copiada com o nome do nosso, autorização assinada por quem não é a Fundação, autorização/pacote/revogação expirados, chave revogada, pacote proibido, lista de revogação antiga reapresentada (serial), ponteiro antigo reapresentado (replay), falha de aplicação e de saúde (rollback), simulação que falha, sem rede com e sem cache.

**Rollback legítimo** é um ponteiro novo (com `emitido_em` novo) apontando para o hash antigo, como diz o plan.md ("voltar o ponteiro"). Um ponteiro antigo reapresentado é recusado.

## Tag assinada do núcleo

`verificar.py nucleo` confere duas coisas: `git tag -v v<versao>` com assinatura válida (SSH com `allowed_signers` da Fundação, ou GPG no chaveiro) e o sha256 do conteúdo de `config/nucleo` **dentro da tag** (via `git archive`) igual ao do `nucleo.lock`. Testado com repositório e chave SSH descartáveis: tag assinada, sem assinatura, assinada por chave fora da lista, hash diferente, tag inexistente. O algoritmo de hash duplica `compor.hash_nucleo`; um teste garante a igualdade. Decisão a confirmar: SSH ou GPG para as tags (o código aceita os dois; só o SSH foi testado).

## O BETA Agente (Rust) verificaria assim

Recomendação: **crate `minisign-verify` 0.3.2** (MIT, sem dependências; lê Ed25519 e SLH-DSA; https://crates.io/crates/minisign-verify, `Cargo.toml` do repositório `jedisct1/rust-minisign-verify`). Alternativa: `ed25519-dalek` 3.0.0 (BSD-3-Clause, crates.io), que exigiria escrever o leitor do formato minisign e o BLAKE2b (mais código para manter, sem ganho). Para o resto da cadeia: `serde_json` (JSON), `sha2` (sha256), `tar` e `zstd` (ou `ruzstd`, Rust puro), todos de licença permissiva (não conferi cada licença nem o tamanho do binário; não verificado). O agente deve repetir exatamente as verificações da seção anterior; os testes de `tests/test_assinatura.py` servem de vetor (gerar o pacote e as assinaturas com `assinar.sh` e exigir o mesmo veredito). O pacote do tenant de teste não é versionado: o teste gera chaves novas a cada execução.

## Segredos: SOPS + age

Convenção `sops://ARQUIVO/CHAVE` → `segredos/ARQUIVO.sops.yaml`, chave `CHAVE` (subchaves com `/`). Ela cabe no que o esquema e o validador já aceitam (`segredo_ref`, valor `sops://...`; o validador recusa campo sensível em claro e já cobre padrões de chave de nuvem). `refs.py checar` prova, **sem a chave privada**, que cada referência do tenant aponta para um arquivo cifrado que contém a chave: o SOPS deixa os nomes em claro e cifra só os valores. Recusa: arquivo sem bloco `sops`, valor em claro misturado, destinatário que não seja age (PGP, KMS), arquivo fora do padrão `*.sops.yaml`.

Alternativas descartadas: `git-crypt` (GPL, chave única para o repositório inteiro), Sealed Secrets (só Kubernetes), Vault/OpenBao como padrão (alta manutenção; fica opcional como diz o plan.md).

## O que mudou no desenho da spec (ajustes sugeridos)

1. **plan.md 3.4:** registrar o formato `.minisig`, a autorização do tenant (campos acima), a lista de revogação (campos acima, com `serial` monotônico) e o comentário confiável que amarra tenant e hash/canal. Acrescentar a regra de que o ponteiro só avança (`emitido_em`), e que rollback é novo ponteiro.
2. **Ponteiro sem validade.** O ponteiro de `gerar_pacote.py` não tem `valido_ate`, então um espelho malicioso pode congelar a estação num pacote antigo até o `valido_ate` do pacote (30 dias por padrão). Sugestão: ponteiro com `valido_ate` curto (dias) e republicação periódica. Não alterei `gerar_pacote.py` além do `--renderizar`.
3. **`nucleo.lock`:** passa a depender da convenção de tag `v<versao>` e do arquivo `allowed_signers` da Fundação (na imagem). Registrar na spec.
4. **ADR:** a ferramenta de assinatura é citada em `seguranca/cadeia-de-software-segura`. Proposta de ADR (a aprovar pelo dono): "minisign com chave Ed25519 própria; cosign keyless recusado por dependência e log público; SLH-DSA como migração futura da raiz".
5. **Cerimônia de chaves `[humano]`** (L4): gerar a chave da Fundação offline com senha, duas pessoas, cópia em mídia guardada; procedimento de rotação e de reemissão da autorização; teste de revogação em máquina offline.
6. **Agente de pull (plan.md 3.5):** o de referência acrescenta ao ciclo: trava de instância única, cache de metadados da Fundação para uso offline enquanto válidos, marca d'água do ponteiro e do serial, simulação por gancho, saúde por gancho e rollback.

## Não verificado

- Interoperabilidade com o minisign em C (`jedisct1/minisign`): não estava instalado. O formato de assinatura é o mesmo (conferi o de `Ed`/`ED` contra a descrição do formato), mas só testei com o Go 2.0.0.
- Verificação em Rust (nenhum código Rust escrito aqui).
- Desempenho e consumo de RAM do agente em máquina de 2 GB.
- Comportamento de `puxar.sh` com `curl` e HTTPS reais (os testes usam pasta local; `curl` não foi exercitado). `[humano]`: teste com espelho HTTPS.
- `git tag -v` com GPG (só SSH testado).

### Execução completa com as ferramentas reais (macOS arm64)

`BETA_EXIGIR_FERRAMENTAS=1 sh config/assinatura/testar.sh`: **52 testes, 52 passaram, 0 pulados** (sem as ferramentas, 36 são pulados). Binários em pasta temporária, só no PATH da execução (`BETA_BIN`), nada instalado:

| Programa | Versão | Origem e conferência |
|---|---|---|
| minisign | 2.0.1 (`jedisct1/minisign`, `minisign-2.0.1-macos.zip`) | sha256 `ee31659a...aea6` igual ao digest publicado pelo GitHub; assinatura `.minisig` do release conferida com o próprio minisign e a chave pública do autor (chave tirada da memória, não de fonte primária nesta sessão: não verificado) |
| age, age-keygen | v1.4.0 (`age-v1.4.0-darwin-arm64.tar.gz`) | sha256 `4df1e454...4876` igual ao digest do GitHub; arquivo `.proof` baixado, prova de transparência (sigsum) não conferida |
| sops | v3.13.3 (`sops-v3.13.3.darwin.arm64`) | sha256 `b97c0d43...9286` igual ao `checksums.txt` e ao digest do GitHub; assinatura sigstore do `checksums.txt` não conferida (sem cosign) |

O `aead/minisign` v0.3.0 (Go) não serve: não tem a opção `-l` (formato legado) e o teste `test_formato_legado_so_com_permissao_explicita` falha com ele. Nenhuma falha real do código apareceu com as ferramentas certas. O teste de segredos mais lento (`test_segredo_nao_entra_no_pacote`) leva cerca de 5 s; o conjunto leva de 40 a 135 s.
