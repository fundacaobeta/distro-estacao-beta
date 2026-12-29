# Como contribuir

Resumo das regras do [AGENTS.md](AGENTS.md), que é a fonte canônica.

## Antes de começar
- Leia o `AGENTS.md` e as ADRs do domínio que você vai mexer (`docs/adr/<dominio>/`).
- Mudança de feature, estrutura ou contrato começa por spec: `docs/specs/<dominio>/<feature>/` com `spec.md`, `plan.md` e `tasks.md`. Uma spec por feature e um plano por spec.
- Decisão nova primeiro vira comentário "Decisão do dono" na issue de discussão e depois ADR. Não mude uma ADR *Aceita* por conta própria.
- Uma mudança de contrato entra no mesmo PR que os consumidores.

## Commits
- **Assinados** por quem fez o trabalho (`git commit -S`), com a identidade do seu `git config`. Não use `--author` nem `--no-gpg-sign` para trocar a autoria.
- Quando uma IA contribuiu, ela entra só como trailer no rodapé: `Co-Authored-By: <Agente> <noreply@...>`.
- Sem arquivo grande ou de terceiros no repositório. Corpus, imagens e dados brutos entram por manifesto (URL + sha256). Caminhos sempre relativos à raiz.

## Pull requests
- Abra o PR a partir de uma branch própria. Nada de push direto em `main`.
- Rode antes `make test-<area>` das áreas que você alterou (`make test` roda todas). Cada área tem um `testar.sh` sem rede.
- Explique o que mudou, a evidência (saída dos testes) e o que ficou de fora.
- Quem revisa é uma pessoa. O merge e a publicação externa dependem da aprovação do dono.
- Ações do GitHub Actions entram fixadas por SHA completo. Dependências de CI entram com hash (`.github/requisitos-ci.txt`).

## Regras do produto
Custo zero de licença, desenvolver o mínimo e integrar o existente, toda configuração é código. No ArtCraft vale a sala limpa: sem medições de outras suítes e sem capturas.

## Licença
O código é MIT ([`LICENSE`](LICENSE)) e o conteúdo (textos, documentação, ilustrações) é CC BY 4.0 ([`LICENSE-CONTEUDO`](LICENSE-CONTEUDO)). Ao contribuir, você aceita que sua contribuição entre sob essas mesmas licenças. Veja [docs/LICENCAS.md](docs/LICENCAS.md).

## Vulnerabilidades
Não use issue pública. Veja [SECURITY.md](SECURITY.md).
