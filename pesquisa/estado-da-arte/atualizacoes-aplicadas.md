# Atualizações de versão aplicadas ao BETA Alicerce

Data: 2026-12-21. Aplica itens de `atualizacoes-propostas-alicerce.md`. Cada linha é uma troca com a prova que a sustenta. Tudo foi provado em contêiner arm64 (Docker Desktop, macOS). Digests de imagem são do índice multi-arquitetura, lidos com `docker buildx imagetools inspect`.

| Peça | Antes | Depois | Fonte | Verificação | Resultado |
|---|---|---|---|---|---|
| Keycloak | `quay.io/keycloak/keycloak:26.4` (26.4.7 provada) | `quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504` | `gh api repos/keycloak/keycloak/security-advisories` (`GHSA-6qm4-x97f-55fh`, `CVE-2026-18963`, crítico, tomada de conta sem login no fluxo de reset de credenciais; corrigido em 26.4.15, 26.6.6, 26.7.2 e acima) e `releases` (última: 26.8.4, 2026-12-21) | `docker buildx imagetools inspect quay.io/keycloak/keycloak:26.4.15` | **Não existe imagem 26.4.15.** As tags 26.4.8 a 26.4.19 existem só no Git, e `26.4.16` a `26.4.19` também não estão no Quay. A última imagem pública da linha 26.4 é a 26.4.7, vulnerável. A linha 26.4 não tem imagem corrigida, então a menor mudança segura é a série atual 26.8.4. |
| keycloak-config-cli | `adorsys/keycloak-config-cli:6.6.0-26.5.5` | `adorsys/keycloak-config-cli:6.6.0-26.8.1` | Docker Hub (a tag `6.6.0-26.8.4` não existe; 26.8.1 é a mais próxima) | `scripts/06-keycloak.sh` | O log do CLI reconheceu `Using version: 26.8.4` e importou o realm sem erro. |
| Blocky | `ghcr.io/0xerr0r/blocky:v0.28.2` (módulo) e `ghcr.io/0xerr0r/blocky` sem tag (`lab/dns/dns/run-blocky.sh`) | `ghcr.io/0xerr0r/blocky:v0.38.0@sha256:04a5467be7b950b04e0070a50bf6d5e8b701f60ca58dc5753f514390dc884092` | `gh api repos/0xERR0R/blocky/releases` (v0.29.0 a v0.38.0). Nove avisos médios corrigidos na v0.37.0 e na v0.38.0. | `dig` contra o contêiner com a configuração do módulo (`blockType: zeroIp`, lista em linha com quebra de linha final) | Bloqueado devolve `0.0.0.0`; `example.com` resolve. As notas das 11 versões não declaram quebra de configuração. Mudanças de comportamento: v0.32.0 junta estruturalmente os arquivos de uma pasta de configuração (o módulo usa um arquivo só) e passa a existir cache de listas em disco (opcional). |
| Stalwart | `stalwartlabs/stalwart:latest` (1.3.1, `sha256:da0483a0…`) | `stalwartlabs/stalwart:v1.3.2@sha256:387e8b7a1ff8b51356c67b7f9df2e4832d6f9015ed17237324a5d0207619028a` | `atualizacoes-propostas-alicerce.md` (`GHSA-qx64-f4gw-9jmj` na 1.3.2) | `BETA_COM_DOCKER=1 sh alicerce/workspace/poc/testar.sh` | Ver "Prova do Workspace" abaixo. |
| Jitsi (`web`, `prosody`, `jicofo`, `jvb`) | `jitsi/*:stable` | `jitsi/*:stable@sha256:…` com os digests da prova de 17/12 | `ESTUDO.md` do workspace, seção 9. `docker buildx imagetools inspect jitsi/web:stable` ainda devolve o mesmo digest. | `BETA_COM_DOCKER=1 sh alicerce/workspace/poc/testar.sh` | Ver "Prova do Workspace" abaixo. |

Digests do Jitsi: web `2183593b…c233`, prosody `926c508c…3523`, jicofo `1f78fb0c…eb98`, jvb `3460de35…0f51` (completos em `alicerce/workspace/poc/compose.yaml`). A tag `stable` ficou junto do digest só para leitura. O digest é quem decide. Não achei a tag de versão equivalente no Docker Hub (as tags `web-1.0.9268-1` e `jicofo-1.0-1183-1` existem mas têm outro digest, e `jvb-2.3-295*` e `prosody-*` não existem), então a versão vai em comentário no `compose.yaml`.

## Onde a troca entrou

- Keycloak: `alicerce/infra/modulos/keycloak-servidor/variables.tf`, `alicerce/identidade/laboratorio-ad/scripts/06-keycloak.sh`, `alicerce/control/poc/fleet/keycloak-saml.sh`, `alicerce/senhas/lab/provar-sso.sh`, `alicerce/senhas/sincronizador/provar.sh`, `alicerce/servidor/poc/proxy-subir.sh`, `alicerce/workspace/poc/compose.yaml`, `lab/deteccao/subir.sh`.
- Blocky: `alicerce/infra/modulos/dns-filtro/variables.tf`, `lab/dns/dns/run-blocky.sh`.
- Stalwart e Jitsi: `alicerce/workspace/poc/compose.yaml`.
- Os textos de ESTUDO e resultados que citam "Keycloak 26.4.7" descrevem medições antigas e não foram reescritos.

## Prova de identidade (Keycloak 26.8.4)

Roteiro: `01-subir-dc.sh`, `02-criar-diretorio.sh`, `06-keycloak.sh`, e a conferência de `07-verificar-keycloak.sh`. O estado anterior (contêineres e `/tmp/beta-ident-estado`) não existia mais, então o DC Samba AD foi reconstruído. A estação Debian (`03` a `05`) não foi reconstruída, e o `07` roda `kc_api.py` dentro dela; a mesma API foi chamada de um contêiner temporário da imagem do DC, e a comparação do `07` foi executada sem alteração.

- Keycloak 26.8.4 federou o AD por LDAPS e o keycloak-config-cli importou o realm gerado por `config/renderizadores/keycloak.py`.
- Sincronização: 14 usuários adicionados, 0 falhas.
- Grupos e papéis (`beta-ti`, `beta-servidor`): 12 linhas `OK`, nenhuma `DIFF` nem `FALTA`.
- O renderizador `config/renderizadores/identidade.py` não depende da versão do Keycloak. `sh alicerce/identidade/laboratorio-ad/testar.sh` passou (`identidade-lab: ok`).

## Prova de DNS (Blocky v0.38.0)

Configuração do módulo `dns-filtro` com upstream `1.1.1.1` no lugar do Unbound (o Unbound não mudou). Porta 15353/udp no hospedeiro.

```
bloqueado.exemplo     -> 0.0.0.0
example.com           -> 104.20.23.154 172.66.147.243
```

`www.bloqueado.exemplo` não é bloqueado na v0.38.0: a lista em linha casa o nome exato. Não comparei com a v0.28.2.

## Prova do Workspace

Comando: `BETA_COM_DOCKER=1 sh alicerce/workspace/poc/testar.sh` (Keycloak 26.8.4, Stalwart v1.3.2 e Jitsi por digest). A máquina estava com carga média entre 130 e 380 por causa de outras frentes, e a execução completa deu 2 falhas, ambas por tempo:

- Fase e-mail: 17 de 19 verificações passaram. Os dois envios SMTP com anexo deram `535 5.7.8 OAuth token expired`, porque o token tirado no início do script venceu antes do envio (as verificações anteriores levaram vários minutos).
- Força bruta atrás de NAT: a primeira rajada levou 617 s, contra 0 s na prova de 17/12, e as requisições seguintes do Nextcloud devolveram 401 por tempo.

Com a carga em torno de 54, reexecutei só `prova_stalwart.py` e `prova_nat.py` com os mesmos contêineres:

- Stalwart: 19 de 19 OK, inclusive EICAR recusado com `550 5.7.1` e anexo limpo aceito (`alicerce/workspace/poc/resultados/stalwart.txt`).
- NAT: 8 de 8 OK (`resultados/nat.txt`).
- Jitsi: 18 verificações OK na execução completa (`resultados/jitsi.txt`).
- Nextcloud: a fase de arquivos passou, assim como o controle "sem editor no navegador" e o R2 (Stalwart sem chave Enterprise).

Mudança de comportamento do Keycloak 26.8.4: o endpoint de token devolve `400` para credencial inválida, onde a 26.4.7 devolvia `401`. A prova de NAT aceita os dois códigos e passou. Um cliente que trate só o `401` precisa ser revisto.

As medições de RAM (`resultados/ram-*.txt`) desta execução foram feitas sob carga e não entram no commit.
