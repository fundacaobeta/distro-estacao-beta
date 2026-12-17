# ci/cadeia

Varredura da cadeia de software (spec `seguranca/cadeia-de-software-segura`).

- `varrer.sh ALVO`: gitleaks, Grype (CVE), Checkov (configuração), ShellCheck, hadolint, zizmor e actionlint em contêineres com digest fixado (`versoes.env`). Saída em SARIF/JSON mais `achados.tsv` e `resumo.tsv`. Códigos: 0 sem bloqueio, 1 bloqueio, 2 erro de ferramenta.
- `plantar.sh`: materializa os casos de `fixtures/` (sufixo `.plantado`) num diretório. O segredo falso é gerado na hora.
- `permitidos.toml`: lista de permissão do gitleaks (2 dados de teste, presos a arquivo e valor).
- `classificar.py`: aplica a política R4 (bloqueia ou avisa).
- `testar.sh`: estático por padrão. `BETA_COM_DOCKER=1` roda os casos plantados (precisa de Docker e de rede para a base de CVE do Grype; inclui `sbom.sh`).
- `scorecard-linha-de-base.json`: Scorecard v5.7.0 do repositório (T1).

Ver `ESTUDO.md` para medições e o que não foi verificado.
- `sbom.sh [-s SAIDA] [DIR]`: SBOM (Syft, SPDX e CycloneDX), cargo-audit, cargo-deny (`deny.toml`) e assinatura minisign com chave efêmera, verificada offline num contêiner sem rede.
- `reproduzir-deb.sh FONTES [SAIDA]`: constrói o `.deb` de `estacao/pacotes/fontes` em dois builders e compara o sha256. Imagem auxiliar: `Containerfile.ferramentas`.
