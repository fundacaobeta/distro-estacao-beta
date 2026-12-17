# Extensão de navegador: escopo de coleta

- **Domínio:** gestao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado) em 17/12/2026 (decisão D26), por delegação do dono. O dono pode revê-la a qualquer momento.
- **Fontes:** issues #7, #9, #6 (fundacaobeta/distro-estacao-beta)

## Contexto
`gestao/extensao-navegador-descoberta-saas` (Aceito) decide que a Beta desenvolve uma extensão Manifest V3 que identifica quais serviços web são usados. Monitorar a navegação de servidores públicos é tratamento de dados pessoais sujeito à LGPD, e o que a extensão coleta precisava de limite explícito.

## Decisão
**Escopo de coleta aprovado como está (decisão D26, 17/12/2026):** coletar só o domínio registrável (eTLD+1) e contadores agregados. Nunca coletar URL completa, conteúdo de página, texto digitado, senha ou dado de formulário.

## Status
Aceito (delegado) em 17/12/2026, por delegação do dono. O dono pode revê-la a qualquer momento. A existência da extensão está Aceita em `gestao/extensao-navegador-descoberta-saas`.

## Consequências
- Com a coleta mínima, a extensão já serve para shadow TI (catálogo aprovado contra o uso real) sem virar vigilância de navegação.
