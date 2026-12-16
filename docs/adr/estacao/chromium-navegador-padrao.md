# Chromium como navegador padrão

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #6, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
Na medição de #60, com 3 sites de governo abertos, o Chromium usou cerca de 665 MiB e o Firefox ESR cerca de 1.155 MiB. O dono escolheu o Chromium (pergunta 19).

## Decisão
O **Chromium** é o navegador padrão e **único** nas edições Lite, Comum e Escolar, gerenciado por políticas (`/etc/chromium/policies/managed`). **O Firefox ESR não é usado** (decisão do dono, 16/12/2026): não há exceção por perfil. Sistema legado que não funcione no Chromium segue o caminho de `aplicativos/compatibilidade-windows-wine`: Wine ou convivência com máquina Windows.

## Status
Aceito.

## Consequências
- DoH desligado, para o filtro de DNS funcionar. Extensões e PWAs só da lista aprovada.
- Atualizações de segurança frequentes do Chromium precisam de canal rápido no pipeline.
- Web apps de Microsoft 365 ou Google são instalados por `WebAppInstallForceList` só para o órgão que já tem esses serviços.
