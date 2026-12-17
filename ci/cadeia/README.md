# ci/cadeia

Varredura da cadeia de software (spec `seguranca/cadeia-de-software-segura`).

- `varrer.sh ALVO`: gitleaks, Trivy (fs e config), ShellCheck, hadolint, zizmor e actionlint em contêineres com digest fixado (`versoes.env`). Saída em SARIF/JSON mais `achados.tsv` e `resumo.tsv`. Códigos: 0 sem bloqueio, 1 bloqueio, 2 erro de ferramenta.
- `plantar.sh`: materializa os casos de `fixtures/` (sufixo `.plantado`) num diretório. O segredo falso é gerado na hora.
- `permitidos.toml`: lista de permissão do gitleaks (2 dados de teste, presos a arquivo e valor).
- `classificar.py`: aplica a política R4 (bloqueia ou avisa).
- `testar.sh`: estático por padrão. `BETA_COM_DOCKER=1` roda os casos plantados (precisa de Docker e rede para a base do Trivy).
- `scorecard-linha-de-base.json`: Scorecard v5.7.0 do repositório (T1).

Ver `ESTUDO.md` para medições e o que não foi verificado.
