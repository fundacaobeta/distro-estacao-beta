# BETA Workspace: sem editor no navegador, exceção de NAT na força bruta e Jitsi por OIDC

- **Domínio:** servidores
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issue #57; prova em `alicerce/workspace/poc/`; ADRs `servidores/workspace-na-versao-1` e `aplicativos/escritorio-somente-artcraft`

## Contexto
A prova de 17/12/2026 do Workspace levantou três problemas:
- **Editor no navegador:** o Nextcloud 35 vem com os apps `office` e `text` habilitados, e o `text` é um editor de Markdown no navegador.
- **Força bruta atrás de NAT:** a proteção de força bruta do Nextcloud bloqueia por IP. Atrás do NAT de um órgão, uma estação com senha velha travava todas as outras.
- **Jitsi:** ele validava o JWT do Keycloak, mas o navegador não passava pelo Keycloak antes da sala, e o token usava `room=*`.

## Decisão
- **Nextcloud sem editor:** os apps `office` e `text` ficam desabilitados, e a varredura reprova se algum editor no navegador for habilitado. O escritório é só o ArtCraft na estação, por WebDAV.
- **Força bruta:**
  - A proteção do Nextcloud fica ligada, com a faixa de NAT ou de gestão do tenant na lista de exceção.
  - O bloqueio por conta fica no Keycloak, com `bruteForceProtected` no realm.
  - Na prova, 7 senhas erradas bloquearam a conta e não afetaram outras contas do mesmo IP.
- **Jitsi:**
  - O login passa pelo `jitsi-contrib/jitsi-oidc-adapter` (Apache-2.0), com a imagem fixada por digest.
  - O token leva a sala do pedido e nunca `*`. Só o papel `beta-gestor` recebe token, e não há convidados.
  - Se o adaptador for abandonado, a saída é o `nordeck/jitsi-keycloak-adapter-v2`.
- **Stalwart:** nenhuma configuração barra os recursos Enterprise (por exemplo, `Tenant`). O `verificar-sem-enterprise.sh` roda no pipeline e no laboratório e falha se houver `Tenant`, domínio de tenant ou chave Enterprise.

## Status
Aceito (delegado) em 17/12/2026, por delegação do dono. O dono pode revê-lo a qualquer momento.

## Consequências
- O esquema do tenant precisa de um campo para a faixa de NAT (T26). O renderizador precisa do cliente `app-jitsi` e do papel `beta-gestor` (T27).
- O adaptador do Jitsi é um projeto jovem, de março de 2026, com 4 contribuidores. A versão fica fixada, e a saída está documentada.
- A abertura no navegador real, a chamada com áudio e vídeo e o STUN/TURN próprios continuam `[humano]`.
- O uso de recursos Enterprise do Stalwart sem chave pode ferir a licença SELv3. A checagem impede isso na operação da Beta, e o parecer jurídico continua pendente.
