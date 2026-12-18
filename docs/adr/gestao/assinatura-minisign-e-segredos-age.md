# Assinatura de pacotes com minisign e segredos com SOPS e age

- **Domínio:** gestao
- **Data:** 2026-12-16
- **Status:** Aceito
- **Fontes:** issues #43, #45 (fundacaobeta/distro-estacao-beta)

## Contexto
O pacote que as estações puxam, o ponteiro do canal e a lista de revogação precisam de assinatura verificável por um agente de baixo consumo, sem depender de serviço de terceiros. O protótipo de `config/assinatura/` comparou minisign, cosign (com chave e keyless) e age/SOPS para segredos, com testes de adulteração, chave revogada, ponteiro antigo reapresentado e rollback.

## Decisão
A assinatura usa **minisign com Ed25519** e chaves próprias da Fundação e de cada tenant, com autorização do tenant assinada pela Fundação e lista de revogação com número de série monotônico. O **cosign keyless não é usado**, porque depende do Sigstore público e grava metadados no Rekor público, o que fere a soberania. Cosign com chave local não traz ganho sobre o minisign. Os **segredos** ficam em **SOPS com age**. O BETA Agente verifica com a crate `minisign-verify` (MIT, sem dependências).

## Status
Aceito (decisão do dono, 17/12/2026).

## Consequências
- A regra vale para pacotes, ponteiro do canal e manifestos. As imagens OCI são outro papel: usam cosign com chave própria, sem keyless e sem Rekor público (`seguranca/cosign-com-chave-propria-para-imagens-oci`, Aceito (delegado)).
- O ponteiro do canal só avança e tem `valido_ate`. Sem isso, um espelho malicioso congelaria a estação.
- As versões padrão mudaram: o minisign Go 2.0 gera chave SLH-DSA e o age 1.4 gera chave pós-quântica. Os scripts forçam Ed25519 (`-E`) e `-pq=false`. SLH-DSA fica como migração futura da chave raiz.
- A verificação da tag do núcleo usa `git tag -v`, testada com chave SSH. GPG não foi testado.
- Exige uma cerimônia de geração das chaves, feita por duas pessoas, offline e com senha, e guarda dupla da chave age `[humano]`.
