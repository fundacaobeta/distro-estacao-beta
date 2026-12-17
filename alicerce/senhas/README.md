# alicerce/senhas

Estudo e provas do Bitwarden nas estações, com servidor Vaultwarden (issue #70). Leia `ESTUDO.md` primeiro: ele separa o que foi provado do que só foi lido.

- `ESTUDO.md`: comparação de servidores, SSO, formatos do app, RAM, Windows/macOS, backup, LGPD.
- `proposta-spec.md`, `proposta-adr.md`: rascunhos para o dono (não estão em `docs/`).
- `politica/gerar.py`: gera a política gerenciada do Chromium (forcelist e managed storage).
- `lab/`: provas com Docker (`BETA_COM_DOCKER=1`): `provar-servidor.sh`, `provar-sso.sh`, `medir-ram-desktop.sh`, `chromium/`.
- `fontes/`: hashes das licenças lidas, esquema `managed_schema` da extensão e a saída parcial da prova.
- `testar.sh`: testes curtos, sem rede e sem Docker.

Recursos Docker criados (prefixo `beta-senhas-`): contêiner `beta-senhas-vw` (em pé) e `beta-senhas-ram` (parado, de uma execução interrompida), rede `beta-senhas-rede`, volumes `beta-senhas-dados`, `beta-senhas-estado-alice`, `beta-senhas-estado-bob`, imagem `beta-senhas-bw:1`. Imagens baixadas para o estudo e não minhas: `vaultwarden/server:1.37.5`, `node:22-slim`, `quay.io/keycloak/keycloak:26.4` (já usada por outra frente), `axllent/mailpit`. A limpeza espera a lista aprovada pelo dono.
