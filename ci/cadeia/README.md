# ci/cadeia

Varredura da cadeia de software (spec `seguranca/cadeia-de-software-segura`).

- `varrer.sh ALVO`: gitleaks, Grype (CVE), Checkov (configuração), ShellCheck, hadolint, zizmor e actionlint em contêineres com digest fixado (`versoes.env`). Saída em SARIF/JSON mais `achados.tsv` e `resumo.tsv`. Códigos: 0 sem bloqueio, 1 bloqueio, 2 erro de ferramenta.
- `plantar.sh`: materializa os casos de `fixtures/` (sufixo `.plantado`) num diretório. O segredo falso é gerado na hora.
- `permitidos.toml`: lista de permissão do gitleaks (2 dados de teste, presos a arquivo e valor) e `[[cadeia.excecoes]]` dos demais scanners (ferramenta, regra, caminho e motivo obrigatórios; o achado vira classe `isenta`). Hoje: `CKV_DOCKER_3` isento em `lab/`, `testes/`, `tests/` e na imagem de teste da extensão; `Containerfile.trecho` fora do hadolint (sem `FROM`).
- `classificar.py`: aplica a política R4 (bloqueia ou avisa).
- `testar.sh`: estático por padrão. `BETA_COM_DOCKER=1` roda os casos plantados (precisa de Docker e de rede para a base de CVE do Grype; inclui `sbom.sh`).
- `scorecard-linha-de-base.json`: Scorecard v5.7.0 do repositório (T1).

Ver `ESTUDO.md` para medições e o que não foi verificado.
- `sbom.sh [-s SAIDA] [DIR]`: SBOM (Syft, SPDX e CycloneDX), cargo-audit, cargo-deny (`deny.toml`) e assinatura minisign com chave efêmera, verificada offline num contêiner sem rede.
- `reproduzir-deb.sh FONTES [SAIDA]`: constrói o `.deb` de `estacao/pacotes/fontes` em dois builders e compara o sha256. Imagem auxiliar: `Containerfile.ferramentas`.
- `gate.py` e `base/achados.json`: gate por linha de base. `varrer.sh --gate [-H] ALVO` só bloqueia achado que excede a base; o que sumiu da base vira aviso. `--atualizar-base` regrava a base (não grava se uma ferramenta falhou). Impressão digital: ferramenta, regra, arquivo e trecho normalizado, sem número de linha (nas regras de Dockerfile do Checkov o trecho é vazio). Segredo (gitleaks) e CVE crítico/alto corrigível (Grype) sempre bloqueiam e nunca entram na base. O job `cadeia` de `.github/workflows/ci.yml` roda o gate.
