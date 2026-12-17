# ESTUDO: laboratório de identidade (Samba AD + estação)

## Provado
- Renderizador: duas execuções sobre `config/tenants/exemplo-betim` geram árvores idênticas (`diff -r`). `testar.sh` verde (6 testes).
- `sssd.conf` sai com `offline_credentials_expiration = 14` (do tenant), `access_provider = simple` com `simple_allow_groups`, `use_fully_qualified_names = False`, `enumerate = False`. `sudoers.d/beta` só concede a `beta-ti`, `beta-suporte` e ao grupo nativo `TI-Prefeitura` (mapeado para `beta-ti`).
- No Debian 13 o pacote `samba-ad-dc` sozinho não provisiona: falta `samba-ad-provision` (erro "File ... not found" no `samba-tool domain provision`). Já corrigido em `dc/Dockerfile`.

## Só escrito, não executado
- Build final da imagem do DC, provisionamento, LDAPS, `01-subir-dc.sh`.
- `sssctl config-check`, `visudo -c`, `pam-auth-update` com `etc/pam-configs/beta-mkhomedir`.
- A leitura de `offline_credentials_expiration` na seção `[pam]` vem do man do SSSD, sem teste.

## Não feito (T1, T3, T4, T7 em contêiner, T9, Keycloak, medição de RAM)
Bloqueio: o disco do host chegou a 1,7 GB livres (outros agentes escrevendo) e o Docker Desktop passou a responder `read-only file system` em `docker run` e `docker build`. Depois a folga voltou a 7,1 GB, abaixo do piso de 8 GB das regras, então parei de baixar imagens. Nada de Keycloak 26.4 foi baixado.

## Achados que mudam o desenho
- `config/renderizadores/keycloak.py` gera `connectionUrl = ldaps://<dominio>:636` e `useTruststoreSpi = ldapsOnly` com `$(env:BETA_...)` no bind. Para o Samba de laboratório é preciso certificado com SAN do domínio (`dc/entrada.sh` já gera) e `KC_TRUSTSTORE_PATHS` no Keycloak. O `--import-realm` nativo não substitui `$(env:...)` (isso é do keycloak-config-cli), então o laboratório precisa substituir os valores antes de importar.
- `mapeamento_grupos` não existe no SSSD. O renderizador o aplica em `simple_allow_groups` e no sudoers (grupo nativo vira papel). No Keycloak o módulo não o aplica (README do `keycloak-realm`).
- `MachineAccountQuota` padrão do AD é 10: qualquer usuário autenticado ingressa até 10 máquinas. Para provar CA9 ("conta que só ingressa máquinas") é preciso zerar a quota no DC e delegar `CreateChild computer` na OU de máquinas. Isso ainda não foi testado.

## Sugestão de lugar
`render_identidade.py` expõe `renderizar(ctx)` igual aos de `config/renderizadores/`. Deve virar `config/renderizadores/identidade.py`, registrado em `RENDERIZADORES` (chave `identidade`), com os testes em `config/renderizadores/tests/`. Troca só o cálculo de `RAIZ` e dos imports.

## Retomada
1. Liberar disco e reiniciar o Docker Desktop.
2. `sh scripts/01-subir-dc.sh`, depois criar usuários e grupos (`beta-*`, `sec-*`, `org-gabinete`, `TI-Prefeitura`) e a conta `svc-ingresso` delegada.
3. Estação Debian 13 com systemd, realmd, SSSD, adcli, pamtester; ingresso, offline, revogação, RAM (`smem`/PSS).
4. Keycloak 26.4 com o realm de `config/renderizadores`.
