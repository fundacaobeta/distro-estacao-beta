# alicerce/identidade/laboratorio-ad

Laboratório de identidade da estação contra um Samba AD DC em contêiner arm64 (substituto de AD real até a PoC do UCS). Tarefas: T1, T3, T4, T5, T7, T9 de `identidade/identidade-na-estacao` e a federação LDAP do Keycloak (#65).

**Estado: provado em contêiner arm64** (T1 sem a parte gráfica, T3, T4, T5, T7, T9 só o home local, CA9, federação do Keycloak 26.4 e RAM). Resultados, medidas, achados e o que não rodou estão em [ESTUDO.md](ESTUDO.md).

| Caminho | O que é |
|---|---|
| `../../../config/renderizadores/identidade.py` | `sssd.conf`, `krb5.conf`, `sudoers.d/beta`, pam-config de home 0700, `identidade.json`, `perfis-por-grupo.tsv` (movido de `render/`; rode com `renderizar.py --so identidade`) |
| `dc/`, `scripts/01-subir-dc.sh` | Samba AD DC (Debian 13) com DNS interno e LDAPS |
| `scripts/02-criar-diretorio.sh` | grupos, usuários, OU de máquinas, `svc-ingresso` delegada, `MachineAccountQuota=0`, zona reversa |
| `estacao/`, `scripts/03-subir-estacao.sh` | Debian 13 com systemd, realmd, SSSD, adcli |
| `scripts/04-aplicar-render.sh` | aplica o renderizador na estação e valida (`sssctl config-check`, `visudo -c`) |
| `scripts/05-testes-estacao.sh` | T3 (offline) e T4 (revogação) com tempos |
| `scripts/06-keycloak.sh`, `07-verificar-keycloak.sh`, `kc_api.py` | Keycloak 26.4 + keycloak-config-cli e conferência dos grupos pela API admin |
| `scripts/08-medir-ram.sh` | PSS do SSSD, cgroup do DC e do Keycloak |
| `testar.sh` | roda `config/renderizadores/tests/test_identidade.py`, determinismo, `sh -n` (sem rede e sem Docker) |

Roteiro completo (precisa de Docker; `ingresso` é feito à mão, ver abaixo):

```sh
cd alicerce/identidade/laboratorio-ad
sh scripts/01-subir-dc.sh && sh scripts/02-criar-diretorio.sh && sh scripts/03-subir-estacao.sh
. scripts/lib.sh   # ingresso: realm join com a conta delegada
docker exec $EST sh -c "printf '%s' '$(senha svc-ingresso)' | realm join -U svc-ingresso --computer-ou=OU=Estacoes,$BASE_DN $DOMINIO"
sh scripts/04-aplicar-render.sh && sh scripts/05-testes-estacao.sh
sh scripts/06-keycloak.sh && sh scripts/07-verificar-keycloak.sh && sh scripts/08-medir-ram.sh
```

```sh
sh alicerce/identidade/laboratorio-ad/testar.sh
.venv/bin/python config/renderizadores/renderizar.py --tenant config/tenants/exemplo-betim --saida /tmp/id --so identidade
```

Senhas de laboratório são geradas na hora e ficam em `$BETA_IDENT_ESTADO` (padrão `/tmp/beta-ident-estado`), nunca no repositório.
