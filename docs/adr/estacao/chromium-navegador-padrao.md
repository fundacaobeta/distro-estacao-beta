# Chromium como navegador padrão

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #6, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
Na medição de #60, com 3 sites de governo abertos, o Chromium usou cerca de 665 MiB e o Firefox ESR cerca de 1.155 MiB. O dono escolheu o Chromium (pergunta 19).

## Decisão
O **Chromium** é o navegador padrão nas duas edições, gerenciado por políticas (`/etc/chromium/policies/managed`). O Firefox ESR só entra como exceção por perfil, para sistema legado que o exija, também gerenciado (`policies.json`).

## Status
Aceito.

## Consequências
- DoH desligado, para o filtro de DNS funcionar. Extensões e PWAs só da lista aprovada.
- Atualizações de segurança frequentes do Chromium precisam de canal rápido no pipeline.
- Web apps de Microsoft 365 ou Google são instalados por `WebAppInstallForceList` só para o órgão que já tem esses serviços.
