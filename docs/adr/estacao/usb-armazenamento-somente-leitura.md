# USB: armazenamento somente leitura por padrão, escrita por pedido à TI

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issue #7 (fundacaobeta/distro-estacao-beta); decisão D23 delegada

## Contexto
A spec `estacao/travas-shadow-ti` bloqueava o armazenamento USB por padrão. Bloqueio total impede tarefas legítimas, como ler um documento trazido por um cidadão, e gera exceções em excesso.

## Decisão
O **armazenamento USB fica só leitura por padrão**. A **escrita é liberada por pedido à TI**, com prazo e registro. **HID (teclado, mouse) e token são sempre permitidos.** Perfis de dados sensíveis (`config/nucleo/perfis.yaml`, módulo `dados-sensiveis`) podem manter o bloqueio total.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O USBGuard passa a ter regra de leitura para a classe de armazenamento, e a exceção de escrita segue o esquema de exceção com `ate` obrigatório.
- O risco de entrada de código por mídia removível continua coberto por `noexec` e pela allowlist de execução (`estacao/travas-shadow-ti`).
- A regra de USB do token (`50-token.conf`) não muda.
- O nível isolado do kit Windows (7 e XP) continua com o armazenamento USB desligado.
