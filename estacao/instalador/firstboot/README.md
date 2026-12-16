# estacao/instalador/firstboot/

Primeiro boot da Estacao Beta. Fecha a lacuna "o manifesto e a política do instalador não chegam ao sistema instalado" (issue #66). Spec dona: [estacao/instalador-e-provisionamento](../../../docs/specs/estacao/instalador-e-provisionamento/spec.md). O estudo das três formas de entrega está em [../ESTUDO.md](../ESTUDO.md) §7.

## Quem entrega o quê

| Item | Quem põe | Onde fica no sistema |
|---|---|---|
| Manifesto `beta.instalacao/v1` (0644) e selo sha256 (0644) | **instalador** (`motor/entregar.sh`, por `bootc install mount`; no Debian, o `late_command` do preseed) | `/etc/estacao-beta/instalacao.json` e `instalacao.sha256` |
| Configuração composta da máquina (0600), pacote do tenant, perfil provisório | instalador | `/etc/estacao-beta/config-composta.json`, `/var/lib/estacao-beta/pacote/`, `/var/lib/estacao-beta/inventario/perfil.json` |
| `beta-firstboot`, `beta-firstboot.service`, esquema do manifesto, catálogo `perfis.yaml`, árvore `estacao/politicas/` | **a imagem** (trecho em [Containerfile.trecho](Containerfile.trecho)) | `/usr/libexec/beta/`, `/usr/lib/systemd/system/`, `/usr/share/estacao-beta/` |
| Política da edição aplicada, perfil definitivo no inventário, marca de conclusão | **`beta-firstboot`**, no primeiro boot | `/etc/...`, `/var/lib/estacao-beta/inventario/perfil.json`, `/var/lib/estacao-beta/firstboot.concluido` |

O instalador não copia a política. Ele só leva o que é da instância (o manifesto e o que depende dela). Quem aplica a política é o firstboot, depois de validar o manifesto: assim um manifesto adulterado não aplica nada.

## O que o `beta-firstboot` faz

1. Se `/var/lib/estacao-beta/firstboot.concluido` existe, sai com 0 (a unidade nem inicia: `ConditionPathExists=!`).
2. **Verifica o manifesto** e recusa (exit 1, grava o motivo em `firstboot.recusado`, não aplica nada) se algum item falhar:
   1. selo: sha256 do arquivo inteiro igual ao de `instalacao.sha256` (cobre `origem`, que fica fora do hash da configuração);
   2. esquema `beta.instalacao.v1.schema.json` (validador próprio do subconjunto usado, porque a imagem bootc não traz `jsonschema`; o teste compara o veredito com o do `jsonschema` em mais de 1 000 mutações do manifesto);
   3. `hash_configuracao` igual ao sha256 do JSON canônico de `configuracao`;
   4. catálogo da imagem: perfil existe e os campos do perfil, os módulos e o `catalogo_sha256` batem com `/usr/share/estacao-beta/catalogo/perfis.yaml`;
   5. coerência (edição × desktop × política), sem avisos de gravidade `bloqueio`;
   6. manifesto `assinado` é recusado: a verificação de assinatura ainda não existe aqui.
3. **Aplica a política da edição** com `estacao/politicas/instalar.sh` (só chama, não o edita): roda numa raiz de preparo em `/var/tmp`, copia `/etc` com o modo de origem (usbguard 0600, sudoers 0440, o resto 0644) e trata `/usr` à parte. Num sistema bootc `/usr` é somente leitura: o arquivo que a imagem já traz é conferido, o que faltar vai para `usr_pendente_na_imagem` em `firstboot.concluido`.
4. Grava o perfil em `/var/lib/estacao-beta/inventario/perfil.json` (esquema abaixo) e a marca `firstboot.concluido`.

Variáveis do tenant para o Chromium: se existir `/etc/estacao-beta/politica.env`, vai como `--vars`. Se não existir, o `instalar.sh` usa o `chromium/exemplo.env` (URLs `exemplo.gov.br`) e `firstboot.concluido` registra `"vars": "exemplo"`. **O pacote do tenant ainda não gera esse arquivo** (lacuna, ver ESTUDO.md §7).

Saídas: 0 concluído; 1 manifesto recusado; 2 sem manifesto ou ambiente; 3 falha ao aplicar a política.

## Unidade `beta-firstboot.service`

`Type=oneshot`, `RemainAfterExit=yes`, `ConditionPathExists=/etc/estacao-beta/instalacao.json` e `=!/var/lib/estacao-beta/firstboot.concluido`, `WantedBy=sysinit.target`, antes de `systemd-user-sessions.service` e `display-manager.service` (ninguém abre sessão antes da política). Se o manifesto for recusado a unidade fica em falha e a estação sobe sem a política da edição; o motivo está no journal e em `firstboot.recusado`. Repete a cada boot até o manifesto ser corrigido ou a TI reinstalar.

## Esquema `beta.inventario.perfil/v1`

[beta.inventario.perfil.v1.schema.json](beta.inventario.perfil.v1.schema.json). Registro do perfil da máquina no inventário local, sem serial nem segredo. Obrigatórios (os mesmos que `beta_plan.py registro-perfil` já gerava): `esquema`, `id_maquina` (pseudônimo), `perfil`, `edicao`, `modulos`, `hash_configuracao`, `via`, `gravado_em`. Opcionais que o firstboot acrescenta: `edicao_desktop`, `base`, `catalogo_sha256`, `politica_aplicada`, `firstboot_versao`. `gravado_em` é o UTC da gravação (primeiro boot). O inventário por série, que lê esse arquivo, pertence a `gestao/inventario-auditoria-lgpd`.

## Limites de segurança (leia antes de confiar)

- O selo e o hash protegem contra **adulteração por engano ou parcial**. Quem tem root na máquina pode alterar o manifesto, refazer o `hash_configuracao` e o selo, e o firstboot aceita. Contra isso só vale a **assinatura do manifesto** (minisign, prevista, não implementada). O firstboot recusa manifesto `assinado` justamente para não fingir que verifica.
- O catálogo da imagem e o do manifesto têm de ter o mesmo sha256: imagem nova com catálogo novo invalida manifestos antigos, e a TI refaz a decisão.
- A política só é aplicada se o manifesto passar. A estação sem política não é uma estação segura: a unidade falha de forma visível (`systemctl --failed`), e o agente deve reportar isso.

## Testes

- `firstboot/testes/test_firstboot.py` (21 testes, sem Docker, sem root): caminho feliz, modos, idempotência, `/usr` somente leitura, e 14 recusas (sem selo, selo errado, hash errado, perfil ou módulo fora do catálogo, esquema, catálogo da imagem mudado, bloqueio, assinado, JSON inválido) mais a equivalência do validador com o `jsonschema`.
- `firstboot/testes/prova-systemd.sh IMAGEM` (`BETA_COM_DOCKER=1`): a unidade sob systemd 258 de verdade em contêiner: manifesto íntegro, adulterado, ausente.
- `motor/testes/prova-disco.sh` (`BETA_COM_DOCKER=1 BETA_LOOPBACK_COMPLETO=1`): monta o arquivo de imagem instalado e roda o firstboot **da imagem instalada**.
