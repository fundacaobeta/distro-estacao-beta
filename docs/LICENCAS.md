# Licenças do repositório

Decisão do dono em 28/12/2026 ([produto/licenca-mit-para-o-codigo](adr/produto/licenca-mit-para-o-codigo.md)). Este texto descreve o escopo e **não é parecer jurídico**; o parecer está na issue #94.

## O que é MIT ([`LICENSE`](../LICENSE))
Código, scripts, configuração e arquivos de infraestrutura do repositório: `alicerce/`, `config/`, `ci/`, `ferramentas/`, `estacao/` (scripts, políticas e instalador), `lab/` (scripts) e o código dos sites em `apps/`. Os manifestos de pacote declaram `MIT`.

## O que é CC BY 4.0 ([`LICENSE-CONTEUDO`](../LICENSE-CONTEUDO))
- Ilustrações em `apps/*/public/img`, geradas por IA, com a procedência registrada em `PROCEDENCIA.md` de cada pasta.
- Textos de conteúdo dos sites (`apps/*/conteudo-manual`).
- Documentação em Markdown: `docs/**` (specs, ADRs, relatórios) e os `README.md`.
- Imagens geradas da distro, quando publicadas.

Quem reutiliza deve dar o crédito: "Fundação Beta e contribuidores", com link para a licença.

## O que é de terceiros
Pacotes e dependências, imagens base, corpus e binários referenciados por manifesto (URL e sha256), Wazuh (AGPL), Vaultwarden, Public Suffix List (MPL-2.0, [texto](../alicerce/extensao-navegador/licencas/PSL-MPL-2.0.txt)) e demais componentes mantêm a licença própria. O repositório só os integra; vale a licença deles.

## Contribuições
Contribuições entram sob essas mesmas licenças: MIT para código e CC BY 4.0 para conteúdo.
