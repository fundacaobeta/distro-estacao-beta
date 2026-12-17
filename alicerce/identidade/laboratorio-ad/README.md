# alicerce/identidade/laboratorio-ad

Laboratório de identidade da estação contra um Samba AD DC em contêiner arm64 (substituto de AD real até a PoC do UCS). Tarefas: T1, T3, T4, T5, T7, T9 de `identidade/identidade-na-estacao` e a federação LDAP do Keycloak (#65).

**Estado: parcial.** Só o renderizador (T5, parte estática) está provado. O roteiro em contêiner não rodou: o Docker Desktop caiu para somente-leitura quando o disco do host chegou a 1,7 GB (ver ESTUDO.md).

| Caminho | O que é | Estado |
|---|---|---|
| `render/render_identidade.py` | `sssd.conf`, `krb5.conf`, `sudoers.d/beta`, pam-config de home 0700, `identidade.json`, `perfis-por-grupo.tsv` | testado (determinismo, conteúdo); `sssctl config-check` e `visudo -c` não rodaram |
| `dc/` e `scripts/01-subir-dc.sh` | imagem Debian 13 com Samba AD, provisionamento único, LDAPS com SAN | escrito; a imagem não terminou o build |
| `testes/`, `testar.sh` | 6 testes unitários, determinismo, `sh -n` dos scripts | verde, sem rede e sem Docker |

```sh
sh alicerce/identidade/laboratorio-ad/testar.sh
.venv/bin/python alicerce/identidade/laboratorio-ad/render/render_identidade.py --tenant config/tenants/exemplo-betim --saida /tmp/id
```

Senhas de laboratório são geradas na hora e ficam em `$BETA_IDENT_ESTADO` (padrão `/tmp/beta-ident-estado`), nunca no repositório.
