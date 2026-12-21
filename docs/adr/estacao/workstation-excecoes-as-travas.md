# Workstation: exceções às travas só por perfil, com auditoria

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Proposto
- **Fontes:** issue #7 e #21 (fundacaobeta/distro-estacao-beta); ADRs `estacao/nenhuma-instalacao-sem-ti`, `estacao/travas-userns-noexec-run-user-e-doh` e `estacao/usb-armazenamento-somente-leitura`

## Contexto
O perfil `desenvolvimento` usa podman rootless e bubblewrap, que precisam de namespaces de usuário. A trava D25 fecha esses namespaces para o usuário comum porque `unshare -rm` com `tmpfs` próprio burla o `noexec`. Quem compila também precisa executar o que gera, e `/home` é `noexec` e o fapolicyd nega execução ali. Os outros três perfis da Workstation não têm essa necessidade. Pendrives de trabalho (cartão de câmera, mídia de campo) pedem escrita em USB com mais frequência que o escritório.

## Decisão
As exceções valem **por perfil**, nunca pela edição inteira, e a Workstation instalada sem `--perfil` é recusada.
1. **Namespaces de usuário:** só com `perfil=desenvolvimento`. O `instalar.sh` recusa `--userns permitir` para qualquer outro perfil da Workstation. A liberação vem com regras de auditoria (`unshare` com `CLONE_NEWUSER`, `setns`, execução de `newuidmap` e `newgidmap`, chave `beta-userns`).
2. **Execução:** `/home`, `/tmp`, `/var/tmp`, `/dev/shm` e `/run/user` seguem com `noexec` e com a negação do fapolicyd. O perfil `desenvolvimento` ganha uma única área com execução, `/srv/dev` (montagem `nosuid,nodev`, pasta `1777` com uma subpasta `0700` por usuário), com uma regra `allow_log` do fapolicyd só para esse diretório. Toolchains instaladas pela TI ficam em `/opt/beta-toolchains` (só root grava), já permitido, e as que fogem do gerenciador de pacotes entram por arquivo de confiança do fapolicyd com sha256.
3. **USB:** o armazenamento segue somente leitura (D23). A escrita continua por exceção da TI com prazo. A Workstation acrescenta um **teto de prazo por perfil** (propostos: `engenharia-cad` 30 dias, `geoprocessamento` 30, `audiovisual` 90, `desenvolvimento` 7, demais 30). Uma exceção com `ate` além do teto é ignorada.

## Status
Proposto. Os tetos de prazo e a liberação de `/srv/dev` são decisão do dono. A liberação de namespaces reabre o contorno que a D25 fechou, por isso não vale aceitar por delegação.

## Consequências
- A liberação de namespaces é uma troca consciente. Com `kernel.unprivileged_userns_clone=1` (Debian) ou `user.max_user_namespaces=2048` (Fedora e Alma), o usuário do perfil `desenvolvimento` volta a poder fazer `unshare -rm` e montar `tmpfs` próprio. O que resta contra o contorno é `/srv/dev` ser o único lugar de execução permitida, `nosuid`, a auditoria e o fapolicyd. Um `tmpfs` montado dentro de um namespace de usuário **não** foi testado em máquina real.
- O `clone3` não é auditado: o glibc o usa em todo `fork` e thread, e a flag fica numa estrutura que o auditd não filtra.
- O teto de USB exige a pequena alteração no auxiliar `usb-escrita-permitida` (sem o arquivo `/etc/beta/usb-escrita-prazo-max`, nada muda para Lite, Comum e Escolar).
- O navegador gerenciado fica idêntico ao da Comum, inclusive com DevTools bloqueado. Quem desenvolve para web depende de decisão futura do dono.
- Extensões do VSCodium vêm de um marketplace aberto e são código instalado pelo usuário. Isso conflita com `estacao/nenhuma-instalacao-sem-ti`. A regra proposta (marketplace desligado, extensões só do catálogo da TI) está implementada para o marketplace: o módulo opcional `vscodium` (`estacao/vscodium-modulo-opcional`) remove `extensionsGallery` do `product.json`. O catálogo de extensões da TI ainda não existe (T9).
