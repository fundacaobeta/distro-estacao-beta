# Versão 0.1.0 e esquema de versionamento

- **Domínio:** produto
- **Data:** 2026-12-20
- **Status:** Aceito (delegado)
- **Fontes:** [produto/monorepo](monorepo.md) ("uma release do ecossistema é uma tag única"), [gestao/configuracao-como-codigo](../../specs/gestao/configuracao-como-codigo/spec.md)

## Contexto
O repositório vai ter a primeira versão. Hoje há números de versão com papéis diferentes: o agente Beta, a extensão e os dois sites já estão em 0.1.0; o núcleo do tenant (`config/nucleo/VERSAO`) está em 1.0.0 e aparece em `nucleo.lock` e `tenant.yaml` dos tenants de exemplo, em hashes do pacote assinado, no manifesto do instalador (`nucleo_versao`) e em testes (`config/ferramentas/tests/test_pacote.py`, `config/assinatura/tests/test_assinatura.py`). Os contratos têm versão própria no nome (`beta.telemetria/v1`, `beta.bancada/v1`, `beta.pendrive/v2`). Sem regra, três números diferentes podem ser lidos como "a versão".

## Decisão
1. **Versão do repositório (produto).** SemVer na forma `0.y.z`, arquivo `VERSION` na raiz, tag assinada `vX.Y.Z`. A primeira é a **0.1.0**. Enquanto for 0.y.z, qualquer mudança de `y` pode quebrar compatibilidade, e `z` é só correção.
2. **Versão do núcleo do tenant.** `config/nucleo/VERSAO` é a versão do contrato entre o núcleo e os repositórios de tenant, que a fixam em `nucleo.lock`. Ela tem ciclo próprio e **não** acompanha a do repositório. Fica em **1.0.0**. Baixá-la para 0.1.0 quebraria a ordem de versões que os tenants de exemplo já fixam, mudaria hashes e exigiria reescrever testes sem ganho para o leitor. Ela só muda por mudança do próprio núcleo, e cada release do repositório registra qual núcleo contém.
3. **Contratos.** Os sufixos `v1` e `v2` dos contratos (`beta.*/v1`, `beta.pendrive/v2`) são versões de esquema, decididas na spec do domínio dono. Um esquema só ganha novo sufixo por mudança incompatível. A versão do repositório não toca neles.
4. **Componentes.** Agente (`alicerce/agente/Cargo.toml`), extensão (`manifest.json`, `package.json`) e sites (`apps/*/package.json`) seguem a versão do repositório enquanto o repositório for 0.y.z. Cada release confere que estão iguais a `VERSION`.
5. **Quando vira 1.0.0.** Quando as três condições valerem: (a) pelo menos uma instalação provada em máquina real, na bancada x86 ou em Betim; (b) imagens publicadas com assinatura verificável; (c) as ADRs *Proposto* que mudam contrato (base da distro, telemetria, manifesto do pendrive) decididas pelo dono. A passagem para 1.0.0 é decisão do dono.

## Status
Aceito (delegado). Decidido pelo coordenador por delegação do dono (17/12/2026), revisável por ele a qualquer momento.

## Consequências
- `VERSION`, `CHANGELOG.md` e `docs/RELEASE-0.1.0.md` precisam concordar. `ci/release/preparar.sh` confere isso.
- O núcleo 1.0.0 dentro de um repositório 0.1.0 pode surpreender. As notas da versão explicam, e não há erro.
- Se o dono preferir alinhar o núcleo a 0.1.0, o custo é: `config/nucleo/VERSAO`, os quatro `tenant.yaml` e `nucleo.lock`, o `nucleo_versao` dos manifestos de exemplo do instalador e três testes, tudo no mesmo PR (regra de contrato do monorepo).
