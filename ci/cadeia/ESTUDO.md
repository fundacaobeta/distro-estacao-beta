# Estudo: cadeia de software segura (frente cadeia)

## Provado (comando e resultado)
- **Casos plantados (T2), antes da queda do Docker.** `BETA_COM_DOCKER=1 sh ci/cadeia/testar.sh`:
  - segredo: status 1, gitleaks `aws-access-token`;
  - CVE crítico corrigível (`pyyaml==5.3`, CVE-2020-14343, corrige em 5.4): status 1, trivy-fs;
  - CVE alto sem correção (`ip@2.0.1`, CVE-2024-29415): status 0, trivy-fs só avisa (política R4/L2: sem correção não bloqueia);
  - Dockerfile: status 1, trivy-config DS-0002 e DS-0029, hadolint DL3020;
  - ação sem SHA: status 1, zizmor `unpinned-uses`;
  - shell: status 1, ShellCheck SC2045 (error) e SC2115.
- **Conjunto limpo:** status 0, zero achados (rodado à mão com o mesmo `varrer.sh`).
- Testes estáticos de `testar.sh` (11): passam.
- **OSV-Scanner 2.7.1** em `alicerce/agente/Cargo.lock`: 188 pacotes, 0 vulnerabilidades.
- **Scorecard v5.7.0** (binário baixado, sha256 `5b9d6850...0202` conferido com o `checksums.txt` da release), repositório privado, token só em variável de ambiente: nota **4,0**.
  - 10: Binary-Artifacts, Contributors, Dangerous-Workflow, Token-Permissions. 9: Vulnerabilities. 3: Pinned-Dependencies (imagens `FROM` sem hash em ~12 Dockerfiles).
  - 0: Branch-Protection, Code-Review, CII-Best-Practices, Dependency-Update-Tool, Fuzzing, License, Maintained (repositório com menos de 90 dias), SAST, Security-Policy. Sem nota: CI-Tests, Packaging, Signed-Releases.
  - Mede o `main` remoto, não o trabalho local. Só os outros repositórios da Beta ficaram por medir (T1).

## Não concluído (bloqueio de ambiente)
O disco do host chegou a 1,7 GB livres, o Docker ficou somente-leitura e as imagens dos scanners (menos o Trivy) sumiram do armazenamento. Pela ordem do coordenador não baixei imagens de novo. Por isso:
- Prova final da lista de permissão (valor permitido passa, outro segredo no mesmo arquivo bloqueia): o teste está escrito em `testar.sh`, nunca rodou com sucesso.
- Item 2 (varredura do monorepo inteiro): não executado.
- Item 3: SBOM com Syft, cargo-deny/audit, minisign: não executados. Só o OSV-Scanner rodou. `alicerce/extensao-navegador` não tem lockfile nem dependências de execução (`package.json` sem `dependencies`); o SBOM dela seria vazio.
- Item 6 (`.deb` reproduzível): não executado.

## Licenças e versões (T4), conferidas em 2026-12-16
Fonte: campo de licença da API do GitHub e, onde marcado, o arquivo LICENSE ou `debian/copyright`.

| Ferramenta | Versão atual | Licença | Redistribuir na distro |
|---|---|---|---|
| gitleaks | v8.30.1 | MIT | sim |
| ShellCheck | v0.12.0 | GPL-3.0 | sim, com fonte; só CI |
| hadolint | v2.16.1 | GPL-3.0 | só CI |
| Bandit | 1.9.4 | Apache-2.0 | sim |
| gosec | v2.30.0 | Apache-2.0 | sim |
| Checkov | 3.4.15 | Apache-2.0 | sim |
| debsecan | 0.4.20.1 (trixie) | GPL-2.0-ou-posterior (`debian/copyright`) | é pacote Debian |
| OSV-Scanner | v2.7.1 | Apache-2.0 | sim |
| Scorecard | v5.7.0 | Apache-2.0 | sim |
| ZAP | v2.17.1 | Apache-2.0 | sim |
| Forgejo (servidor) | LICENSE no Codeberg | GPL-3.0 (arquivo LICENSE) | só se P1 mandar |
| Forgejo Runner | code.forgejo.org | GPL-3.0-ou-posterior (README) | idem |
| Syft / Grype | v1.58.0 / v0.122.1 | Apache-2.0 | sim |
| cosign | v3.1.6 | Apache-2.0 | sim |
| in-toto | v3.1.0 | Apache-2.0 (LICENSE) | sim |
| Trivy | v0.77.0 | Apache-2.0 | fora do gate (plano) |
| zizmor / actionlint | 1.33.1 / 1.7.12 | MIT / MIT | sim |
| minisign | 2.0.1 | ISC | sim |
| cargo-deny / cargo-audit | 0.22.3 / 0.24.0 | Apache-2.0 ou MIT | sim |
| Nuclei | v3.11.1 | MIT | sim |

"Redistribuir" aqui significa que a licença permite. Não verifiquei o texto de cada LICENSE além dos marcados, e nada disso é parecer jurídico. A decisão sobre GPL em CI versus na imagem depende da ADR `produto/politica-de-licencas-osi-fsf` (Proposto).

## Achados que mudam o desenho
- **Trivy no plano:** o plano exclui o Trivy por causa do incidente (GHSA-69fq-xp46-6x23). O pino atual é 0.77.0, posterior ao incidente. O aviso lista como seguras só as 0.69.2 e 0.69.3, e a 0.77.0 não consta lá. Eu a usei por digest, sem verificar a assinatura (cosign não instalado). Alternativa: voltar o pino para 0.69.3 ou substituir por Grype + Checkov, como o plano diz.
- **CVE alto sem correção não falha o `varrer.sh`**: a política R4 manda avisar. Se o dono quiser que falhe, mude `classificar.py`.
- O Trivy exige rede para a base de CVE. Para o gate offline é preciso espelhar a base.
- Scorecard 3/10 em Pinned-Dependencies mostra o que T9 deve corrigir: `FROM` por digest.
