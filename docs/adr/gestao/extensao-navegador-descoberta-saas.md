# Extensão de navegador para descoberta de SaaS e shadow TI

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #7, #9, #6 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer uma extensão de navegador no estilo da Torii (toriihq), que descobre os SaaS e aplicativos web usados na organização para combater shadow TI. O navegador padrão é o Chromium gerenciado (`estacao/chromium-navegador-padrao`). Monitorar a navegação de servidores públicos é tratamento de dados pessoais sujeito à LGPD.

## Decisão
A Beta desenvolve uma **extensão Manifest V3**, instalada de forma forçada pela política do navegador, que identifica **quais serviços web são usados**: domínio do serviço, eventos de login e uso de conta, e autorizações OAuth quando detectáveis. Ela envia os eventos ao BETA Agente por mensagens nativas. A extensão fica visível ao usuário, com aviso de transparência. O escopo de coleta está em `gestao/extensao-navegador-escopo-de-coleta`.

## Status
Aceito (existência). O escopo de coleta (eTLD+1, logins e contadores) é Aceito (delegado) em 17/12/2026, ver `gestao/extensao-navegador-escopo-de-coleta`.

## Consequências
- Exige Relatório de Impacto à Proteção de Dados (RIPD), base legal, aviso aos servidores e definição de quem acessa os dados por prefeitura `[humano]`.
- Funciona no Chromium (Estação Beta), no Chrome e no Edge (máquinas Windows em convivência). O Firefox não é alvo, porque a Estação não o usa (`estacao/chromium-navegador-padrao`).
