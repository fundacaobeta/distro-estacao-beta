# Plano: produto/release-0-1-0

## 1. Arquitetura
Sem código novo de produto. A versão tem quatro peças:
- **Fonte da versão:** arquivo `VERSION` na raiz.
- **Texto:** `CHANGELOG.md` (resumo por área) e `docs/RELEASE-0.1.0.md` (evidências, limites, pendências).
- **Conferência:** `ci/release/preparar.sh` lê as três fontes e os manifestos de componente, confere a árvore limpa, roda os testes rápidos e imprime o comando de tag. `ci/release/testar.sh` testa o próprio script em repositórios temporários.
- **Decisão:** ADR [produto/versao-0-1-0-e-versionamento](../../../adr/produto/versao-0-1-0-e-versionamento.md).

Fluxo da versão:

```mermaid
flowchart TD
  F["VERSION, CHANGELOG.md e docs/RELEASE-0.1.0.md"] --> PRE["ci/release/preparar.sh"]
  MAN["Manifestos de componente"] --> PRE
  PRE --> C1["Confere árvore limpa"]
  C1 --> C2["Roda testes rápidos"]
  C2 --> OUT["Imprime o comando da tag"]
  OUT --> H["Pessoa cria a tag assinada vX.Y.Z"]
  H --> PUBL["Publicação: depende de pessoa"]
```

## 2. Contratos
- **Versão do repositório:** `VERSION`, SemVer 0.y.z, tag `vX.Y.Z`.
- **Núcleo do tenant e contratos:** inalterados (1.0.0, `beta.*/v1`, `beta.pendrive/v2`). Os contratos continuam definidos nas specs dos seus domínios donos.
- **`preparar.sh`:** `sh ci/release/preparar.sh [--rapido]`. Código 0 se tudo bate, 1 se algo diverge. Variável `BETA_RELEASE_RAIZ` troca a raiz (usada nos testes). `--rapido` salta os testes de área e só confere os arquivos.

## 3. Decisões
- O script não usa rede nem `gh` e não cria tag. A tag assinada local é impressa para a pessoa executar, porque a assinatura usa a chave dela (regra do repositório: commits e tags assinados por quem fez).
- Os testes rápidos são `python3 ferramentas/docs/validar.py` e `sh ci/testar.sh config`. Os demais testes ficam com `make test`, que o CI roda.
- O `ci/testar.sh ci` já executa `ci/*/testar.sh`; por isso `ci/release/testar.sh` entra no CI sem mudar o Makefile.
- Sem workflow de publicação (R9). O workflow `pendrive.yml` existente já publica só como rascunho e não é alterado.

## 4. Riscos
- O gate da cadeia está vermelho na `main` por achados de ShellCheck fora desta spec. Precisa ser corrigido por quem é dono de `alicerce/servidor/imagem/` antes da tag.
- O Scorecard de linha de base é antigo e mede 4,0. A nota nova depende de proteção de branch, revisão de código e arquivo de licença, que são decisões do dono.
