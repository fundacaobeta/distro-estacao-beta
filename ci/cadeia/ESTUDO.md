# Estudo: cadeia de software segura (frente cadeia)

## Provado (comando e resultado)
Decisão D7 (17/12): Grype (CVE) e Checkov (configuração); o Trivy saiu. Pinos em `versoes.env`: Grype v0.122.1, Syft v1.58.0, Checkov 3.4.15.
- **`BETA_COM_DOCKER=1 sh ci/cadeia/testar.sh`, completo, 17/12:** 26 verificações ok, "tudo ok" (cerca de 2 min).
  - segredo: status 1, gitleaks `aws-access-token`;
  - CVE crítico corrigível: status 1, Grype `GHSA-`;
  - CVE alto sem correção (`ip@2.0.1`, GHSA-2p57-rm9w-gvfp, o CVE-2024-29415): status 0, Grype só avisa (R4);
  - Dockerfile: status 1, Checkov `CKV_DOCKER_3` e hadolint `DL3020`;
  - ação sem SHA: status 1, zizmor `unpinned-uses` e Checkov `CKV2_GHA_1`;
  - shell: status 1, ShellCheck `SC2045`;
  - conjunto limpo: status 0;
  - lista de permissão: o valor `AKIAABCDEFGHIJKLMNOP` em `config/ferramentas/tests/test_pacote.py` passa (status 0) e outro segredo no mesmo arquivo bloqueia (status 1);
  - `sbom.sh`: SBOM assinado e verificado sem rede.
- **Checkov sem severidade:** sem a API da Prisma o campo `severity` vem nulo. `classificar.py` bloqueia só os IDs de `CHECKOV_ALTA` e avisa o resto.
- **Varredura do monorepo inteiro** (`varrer.sh -s DIR .`, 3 min, snapshot dos arquivos versionados ou não ignorados): status 1, 137 bloqueios.

| Ferramenta | Bloqueia | Avisa | Observação |
|---|---|---|---|
| gitleaks (arquivos e histórico) | 0 | 0 | |
| Grype | 0 | 0 | só há `alicerce/agente/Cargo.lock`; conferido com Grype direto: "No vulnerabilities found" |
| Checkov | 25 | 32 | 24 são `CKV_DOCKER_3` (Dockerfile sem `USER`); 1 é `CKV_GHA_7` em `.github/workflows/pendrive.yml:20` |
| ShellCheck | 106 | 559 | bloqueios: SC2034 (43), SC2337 (17), SC2046 (13), SC1007 (8), SC2155 (6), SC2148 (5), outros |
| hadolint | 6 | 56 | os 6 são DL3061 em `estacao/instalador/firstboot/Containerfile.trecho` (trecho sem `FROM`; provável falso positivo) |
| zizmor | 0 | 9 | 4 `artipacked`, 5 `dependabot-cooldown` |
| actionlint | 0 | 0 | |

  Bloqueios de ShellCheck por área: estacao/politicas 29, lab/bancada-x86 24, alicerce/identidade 22, lab/dns 13, ferramentas/avaliacao 3, lab/antivirus 3, lab/wine 3, alicerce/control 2, lab/deteccao 2, e 1 em cada: alicerce/senhas, estacao/imagens, estacao/instalador, lab/office, lab/pendrive. Checkov (Dockerfiles sem `USER`): estacao/politicas 5, lab/deteccao 4, alicerce/control 2, alicerce/identidade 2, alicerce/senhas 2, lab/desktop 2, lab/office 2, e 1 em cada: alicerce/extensao-navegador, lab/agentes, lab/antivirus, lab/bancada-x86, lab/dns. Muitos desses Dockerfiles são de laboratório e rodam como root de propósito; a decisão é do dono de cada área (corrigir ou isentar por caminho).
- **SBOM do `alicerce/agente`** (`sh ci/cadeia/sbom.sh`): Syft v1.58.0, 189 pacotes em SPDX e 189 componentes em CycloneDX, sem rede. cargo-audit 0.22.2: 0 vulnerabilidades. cargo-deny 0.20.2 com `deny.toml`: advisories, licenses e sources ok; bans com 7 avisos (versões duplicadas). Assinatura minisign com chave efêmera (sem senha, apagada no fim): verificada num contêiner sem rede que só recebe chave pública, SBOM e assinatura; um byte acrescentado ao SBOM é rejeitado.
- **`.deb` de `estacao/pacotes/fontes`** (`reproduzir-deb.sh`, fontes de `baixar_fontes.py`: 37 arquivos, 0 divergências): dois builders com fuso, umask e ordem diferentes.
  - sem `SOURCE_DATE_EPOCH`: DIFERENTE (`control.tar.gz` e `data.tar.gz` mudam de tamanho);
  - com `SOURCE_DATE_EPOCH` = data do último commit de `estacao/pacotes/fontes`: IDÊNTICO, sha256 `eb0edd8e...5ff000`.
- **Antes da queda do Docker:** OSV-Scanner 2.7.1 em `alicerce/agente/Cargo.lock` (188 pacotes, 0 vulnerabilidades) e Scorecard v5.7.0 (nota 4,0; arquivo `scorecard-linha-de-base.json`). Pinned-Dependencies 3/10 (imagens `FROM` sem hash), Branch-Protection, Code-Review e SAST 0. Mede o `main` remoto.

## Gate por linha de base (17/12)
- Correções de ShellCheck sem mudar comportamento em `ferramentas/avaliacao`, `estacao/imagens`, `estacao/instalador`, `lab/dns`, `lab/office`, `lab/wine`, `lab/antivirus` e `alicerce/senhas`: nenhum bloqueio de ShellCheck restou nessas áreas.
- Com as exceções de `permitidos.toml`, o monorepo caiu de 140 para 94 bloqueios (varredura de 17/12 à tarde), todos em áreas de outras frentes (`estacao/politicas`, `lab/bancada-x86`, `alicerce/identidade`, `alicerce/control`, `lab/deteccao`, `lab/pendrive`) mais `CKV_GHA_7` em `pendrive.yml`. Esses ficam na base e saem quando a frente dona corrigir (o gate avisa o ganho).
- Os testes de `testar.sh` cobrem gate, exceções e `--atualizar-base` (estático e com Docker).

## Não verificado
- Assinatura dos digests das imagens (cosign não instalado): os digests foram fixados, não conferidos contra assinatura.
- Grype só foi testado com uma base de CVE baixada na hora; o modo offline (`BETA_CADEIA_OFFLINE=1`) não foi medido.
- Os outros repositórios da Beta não foram medidos no Scorecard.
- `alicerce/extensao-navegador` não tem lockfile nem dependências de execução; o SBOM dela seria vazio.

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
| Trivy | v0.77.0 | Apache-2.0 | removido (D7); fora do gate |
| zizmor / actionlint | 1.33.1 / 1.7.12 | MIT / MIT | sim |
| minisign | 2.0.1 | ISC | sim |
| cargo-deny / cargo-audit | 0.22.3 / 0.24.0 | Apache-2.0 ou MIT | sim |
| Nuclei | v3.11.1 | MIT | sim |

"Redistribuir" aqui significa que a licença permite. Não verifiquei o texto de cada LICENSE além dos marcados, e nada disso é parecer jurídico. A decisão sobre GPL em CI versus na imagem depende da ADR `produto/politica-de-licencas-osi-fsf` (Proposto).

## Achados que mudam o desenho
- **Trivy removido (D7):** substituído por Grype (CVE) e Checkov (configuração) por causa do incidente GHSA-69fq-xp46-6x23.
- **`.deb` só é reproduzível com `SOURCE_DATE_EPOCH`:** o `nfpm.yaml` atual, sem a variável, gera sha256 diferentes. O pacote precisa receber a variável no build.
- **CVE alto sem correção não falha o `varrer.sh`**: a política R4 manda avisar. Se o dono quiser que falhe, mude `classificar.py`.
- O Grype exige rede para a base de CVE. Para o gate offline é preciso espelhar a base.
- Scorecard 3/10 em Pinned-Dependencies mostra o que T9 deve corrigir: `FROM` por digest.
