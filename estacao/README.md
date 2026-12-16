# estacao/

A distro **Estação Beta**, com as edições client Lite, Comum e Escolar ([estacao/edicoes-lite-comum-escolar](../docs/adr/estacao/edicoes-lite-comum-escolar.md)).

| Diretório | Conteúdo | Spec |
|---|---|---|
| `imagens/` | Containerfiles das bases finalistas e das edições | [estacao/base-e-build](../docs/specs/estacao/base-e-build/spec.md) |
| `politicas/` | Chromium personalizado, desktop e travas contra shadow TI | [estacao/navegador-gerenciado](../docs/specs/estacao/navegador-gerenciado/spec.md), [estacao/politicas-da-estacao](../docs/specs/estacao/politicas-da-estacao/spec.md), [estacao/travas-shadow-ti](../docs/specs/estacao/travas-shadow-ti/spec.md) |
| `pacotes/fontes/` | Fontes métricas livres e regras do fontconfig | [estacao/edicoes-e-ambiente-grafico](../docs/specs/estacao/edicoes-e-ambiente-grafico/spec.md) |
| `instalador/` | Instalador que pergunta o uso da máquina (ainda sem código) | [estacao/instalador-e-provisionamento](../docs/specs/estacao/instalador-e-provisionamento/spec.md) |
