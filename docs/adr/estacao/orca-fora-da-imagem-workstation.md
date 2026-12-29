# Orca fora da imagem Workstation: cada pessoa o instala no próprio ambiente

- **Domínio:** estacao
- **Data:** 2026-12-28
- **Status:** Aceito (delegado)
- **Fontes:** ADRs `estacao/vscodium-modulo-opcional`, `estacao/nenhuma-instalacao-sem-ti`, `estacao/edicao-workstation`, `produto/custo-zero-de-licenca`; spec `estacao/edicao-workstation` (R3, R13)

## Contexto
O Orca é o orquestrador de agentes e worktrees que os desenvolvedores usam. A ADR `estacao/vscodium-modulo-opcional` deixou em aberto se ele entra nas máquinas de desenvolvimento, pendente de conferir licença e custo zero na fonte. Essa conferência não foi feita.

## Decisão
1. O Orca **não** entra na imagem Workstation nem em módulo da Beta.
2. Cada pessoa o instala no próprio ambiente (conta e diretório do usuário, fora da imagem), sob sua responsabilidade e sem exigir mudança na imagem.
3. O VSCodium segue como módulo opcional ligado pela TI, conforme `estacao/vscodium-modulo-opcional`. Nenhuma das duas ferramentas é padrão do perfil `desenvolvimento`.

## Status
Aceito (delegado), por delegação expressa do dono de 17/12/2026, revisável por ele a qualquer momento.

## Consequências
- A imagem não depende de binário de terceiros nem exige conferência de licença do Orca.
- Em máquina gerenciada, a instalação no ambiente do usuário continua sujeita às travas de `estacao/nenhuma-instalacao-sem-ti`. Se as travas impedirem, o pedido vai à TI como exceção por perfil (`estacao/workstation-excecoes-as-travas`).
- Se o dono quiser o Orca na imagem, será outra ADR, antecedida da conferência de licença e do custo zero.
- Fecha a pergunta sobre o Orca deixada em `estacao/vscodium-modulo-opcional`.
