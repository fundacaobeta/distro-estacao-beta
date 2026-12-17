# Spec servidores/gerenciador-de-senhas — Bitwarden nas estações com servidor Vaultwarden

## 1. Contexto
O dono decidiu que todas as estações terão o Bitwarden (#70) e, em 17/12/2026, que o servidor é o Vaultwarden, uma instância por prefeitura, com os clientes oficiais (ADR `servidores/gerenciador-de-senhas-vaultwarden`). A extensão vai em toda estação. O aplicativo desktop vai só na edição Comum. O estudo `alicerce/senhas/ESTUDO.md` compara as opções de servidor, e `alicerce/senhas/proposta-spec.md` é o rascunho que originou esta spec.

## 2. Objetivo
Entregar um serviço de senhas por prefeitura, com a extensão forçada no Chromium em todas as edições e o app desktop controlado pela TI só na Comum, sem custo de licença.

## 3. Requisitos
- **R1. Servidor.** Vaultwarden com versão fixada, TLS e backup, uma instância por tenant.
- **R2. Clientes oficiais `oss-`.** Extensão e app desktop das builds GPL. Nunca a build `bit-` nem a do Flathub.
- **R3. Extensão forçada em Comum, Lite e Escolar.** `ExtensionInstallForcelist` e `environment.base` em `3rdparty`, gerados por `alicerce/senhas/politica/gerar.py` a partir do tenant. O Chromium liga `PasswordManagerEnabled=false` para não haver dois cofres. A política geral do navegador é de `estacao/navegador-gerenciado`. Catálogo da TI com espelho do CRX em órgão sem saída para a loja.
- **R4. App desktop só na Comum.** Lite e Escolar não o instalam. O `.deb` é conferido pelo sha512 e publicado no repositório apt assinado da Beta. `BITWARDEN_NO_UPDATER=1`. Sem AppImage, Flatpak de usuário nem snap.
- **R5. Identidade.** SSO OIDC com o Keycloak do tenant. A senha mestra é do usuário.
- **R6. Estrutura.** Uma organização por tenant e uma coleção por secretaria. Um sincronizador (a especificar) liga os grupos `sec-*` a coleções, ou a gestão é manual. O bootstrap da organização é por API, porque o `bw` não cria organização.
- **R7. Recuperação.** Sem recuperação da senha mestra. Pelo menos dois administradores da organização. Itens de uso do órgão ficam em coleção.
- **R8. Backup.** `sqlite3 .backup` mais `attachments/`, `sends/`, `rsa_key*` e `config.json`, cifrado, com teste de restauração.
- **R9. LGPD e saída.** Retenção de logs definida, registro no inventário de LGPD e plano de saída testado com `bw export`.
- **R10. Windows e macOS.** GPO ou perfil de configuração para a extensão, e pacote do app pelo kit Windows e pelo BETA Control.
- **R11. Versões fixadas.** A Bitwarden não dá suporte a clientes oficiais contra o Vaultwarden. Servidor e clientes têm versão fixada, e cada atualização passa por teste de compatibilidade (risco #48).

## 4. Critérios de aceite
- **CA1 (R1).** O contêiner sobe com TLS e responde em `/alive`.
- **CA2 (R6).** Com o `bw`: criar organização e coleção, convidar, confirmar e compartilhar um item, com o segundo usuário lendo o item.
- **CA3 (R5).** Login SSO de um usuário já registrado, via Keycloak do tenant.
- **CA4 (R3).** No Chromium do Debian 13, a extensão aparece instalada por política, `chrome.storage.managed` devolve a URL do servidor e `PasswordManagerEnabled` está `false` em `chrome://policy`.
- **CA5 (R4, Comum).** Uma estação com `fapolicyd` executa o app instalado por dpkg e nega o mesmo binário solto em `/home`. O app não tenta se atualizar.
- **CA6 (R4).** `politica/gerar.py --componentes` devolve `app_desktop: true` só para a Comum, e as imagens Lite e Escolar não contêm o pacote do app. A RAM do app parado na Comum fica registrada em `estacao/edicoes-e-ambiente-grafico`.
- **CA7 (R8).** Restauração do backup em instância nova e login bem-sucedido.
- **CA8 (R10).** GPO testada em máquina Windows e perfil testado em Mac.
- **CA9 (R2, R11).** A CI reprova imagem com cliente `bit-`, Flatpak, snap ou AppImage, e o teste de compatibilidade de CA2 e CA3 roda a cada atualização de versão.
- **CA10 (R7, R9).** O procedimento de recuperação e de saída (`bw export`) existe e foi executado em instância de teste.

## 5. Fora de escopo
- Bitwarden Secrets Manager e segredos de máquina (outro caso de uso; ver `gestao/assinatura-minisign-e-segredos-age`).
- Esquema do tenant (`gestao/configuracao-como-codigo`) e regras do Keycloak (`identidade/servidor-de-identidade`).
- Política geral do navegador (`estacao/navegador-gerenciado`).

## 6. Dependências
- Specs: `estacao/navegador-gerenciado`, `estacao/travas-shadow-ti`, `estacao/edicoes-e-ambiente-grafico`, `estacao/kit-windows`, `identidade/servidor-de-identidade`, `gestao/beta-control-uem`, `gestao/configuracao-como-codigo`, `gestao/inventario-auditoria-lgpd`, `seguranca/cadeia-de-software-segura`.
- ADRs: `docs/adr/servidores/gerenciador-de-senhas-vaultwarden.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/gestao/tudo-como-codigo.md`.

## 7. Perguntas em aberto
- Sincronizador de grupos para coleções: escrever ou gerir à mão? O SSO do Vaultwarden não lê grupos.
- Espelhar o CRX da extensão no catálogo ou usar a loja?
- Quanta RAM o app desktop usa parado na Comum? Ainda não foi medido.
