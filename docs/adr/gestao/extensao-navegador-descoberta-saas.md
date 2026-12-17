# Extensão de navegador para descoberta de SaaS e shadow TI

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito (existência); Aceito (delegado) (escopo de coleta)
- **Fontes:** issues #7, #9, #6 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer uma extensão de navegador no estilo da Torii (toriihq), que descobre os SaaS e aplicativos web usados na organização para combater shadow TI. O navegador padrão é o Chromium gerenciado (`estacao/chromium-navegador-padrao`). Monitorar a navegação de servidores públicos é tratamento de dados pessoais sujeito à LGPD.

## Decisão
A Beta desenvolve uma **extensão Manifest V3**, instalada de forma forçada pela política do navegador, que identifica **quais serviços web são usados**: domínio do serviço, eventos de login e uso de conta, e autorizações OAuth quando detectáveis. Ela envia os eventos ao BETA Agente por mensagens nativas. **Escopo de coleta aprovado como está (decisão D26, 17/12/2026):** coletar só o domínio registrável (eTLD+1) e contadores agregados. Nunca coletar URL completa, conteúdo de página, texto digitado, senha ou dado de formulário. A extensão fica visível ao usuário, com aviso de transparência.

## Status
Aceito (existência). Escopo de coleta (eTLD+1, logins e contadores): Aceito (delegado) em 17/12/2026, por delegação do dono. O dono pode revê-la a qualquer momento.

## Consequências
- Exige Relatório de Impacto à Proteção de Dados (RIPD), base legal, aviso aos servidores e definição de quem acessa os dados por prefeitura `[humano]`.
- Com a coleta mínima, a extensão já serve para shadow TI (catálogo aprovado contra o uso real) sem virar vigilância de navegação.
- Funciona no Chromium (Estação Beta), no Chrome e no Edge (máquinas Windows em convivência). O Firefox não é alvo, porque a Estação não o usa (`estacao/chromium-navegador-padrao`).
