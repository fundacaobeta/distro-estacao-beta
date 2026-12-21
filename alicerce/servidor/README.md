# alicerce/servidor

Edição servidor: aplicação (Dokploy, núcleo Apache) e serviços de base (arquivos, impressão, DHCP, implantação, espelho, backup).

**Estado: protótipo provado em contêiner.** `poc/` tem a prova de conceito do Dokploy só com o núcleo Apache-2.0 ([README](poc/README.md), [ESTUDO](poc/ESTUDO.md)). `imagem/` tem a imagem do servidor (Fedora bootc construída e verificada; Debian em rootfs OCI; AlmaLinux escrita e não construída) e a composição P com os módulos `aplicacao` e `dns-filtro` ([README](imagem/README.md), [ESTUDO](imagem/ESTUDO.md)). Os serviços de base (arquivos, impressão, DHCP, espelho, backup) vêm dos módulos de `../infra/modulos/`. Nada rodou em servidor real nem em x86-64.

**Specs**
- [servidores/servidor-de-aplicacao](../../docs/specs/servidores/servidor-de-aplicacao/spec.md)
- [servidores/servicos-de-base](../../docs/specs/servidores/servicos-de-base/spec.md)

**ADRs**
- [servidores/edicoes-servidor-keycloak-dokploy](../../docs/adr/servidores/edicoes-servidor-keycloak-dokploy.md)
- [servidores/cloudflare-somente-workers-e-access](../../docs/adr/servidores/cloudflare-somente-workers-e-access.md)
