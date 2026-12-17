# Spec servidores/senhas — Gerenciador de senhas Bitwarden com servidor Vaultwarden

> Rascunho para o dono decidir onde entra (sugestão: `docs/specs/servidores/senhas/spec.md`, com `plan.md` e `tasks.md` próprios).

## 1. Contexto
A #70 decidiu o Bitwarden em toda estação, em extensão e aplicativo desktop. O estudo `alicerce/senhas/ESTUDO.md` compara servidores e conclui pelo Vaultwarden (ver `proposta-adr.md`).

## 2. Objetivo
Entregar um serviço de senhas por prefeitura, com extensão forçada no Chromium e app desktop controlado pela TI, sem custo de licença.

## 3. Requisitos
- **R1. Servidor.** Vaultwarden com versão fixada, TLS e backup, uma instância por tenant.
- **R2. Clientes oficiais `oss-`.** Extensão e app desktop das builds GPL. Nunca a build `bit-` nem Flathub.
- **R3. Extensão forçada.** `ExtensionInstallForcelist` e `environment.base` em `3rdparty`, gerados por `alicerce/senhas/politica/gerar.py` a partir do tenant. Catálogo da TI com espelho do CRX em órgão sem saída para a loja.
- **R4. App desktop.** `.deb` conferido pelo sha512 e publicado no repositório apt assinado da Beta. `BITWARDEN_NO_UPDATER=1`. Sem AppImage, Flatpak de usuário ou snap.
- **R5. Identidade.** SSO OIDC com o Keycloak do tenant. A senha mestra é do usuário.
- **R6. Estrutura.** Uma organização por tenant e uma coleção por secretaria. Um sincronizador (a especificar) liga grupos `sec-*` a coleções, ou a gestão é manual.
- **R7. Recuperação.** Sem recuperação da senha mestra. Pelo menos dois administradores da organização. Itens de uso do órgão ficam em coleção.
- **R8. Backup.** `sqlite3 .backup` mais `attachments/`, `sends/`, `rsa_key*`, `config.json`, cifrado, com teste de restauração.
- **R9. LGPD e saída.** Retenção de logs definida, registro no inventário de LGPD e plano de saída testado com `bw export`.
- **R10. Windows e macOS.** GPO ou perfil de configuração para a extensão e pacote do app pelo kit Windows e pelo BETA Control.

## 4. Critérios de aceite
- **CA1 (R1).** Contêiner sobe com TLS e responde em `/alive`. Evidência parcial: `lab/provar-servidor.sh`.
- **CA2 (R6).** Com `bw`: criar organização e coleção, convidar, confirmar e compartilhar item, com o segundo usuário lendo o item. Provado até a confirmação. O compartilhamento está por provar.
- **CA3 (R5).** Login SSO de um usuário já registrado, via Keycloak 26.4 (`lab/provar-sso.sh`).
- **CA4 (R3).** No Chromium do Debian 13, a extensão `nngceckbapebfimnlniiiahkandclblb` aparece instalada por política e `chrome.storage.managed` devolve a URL do servidor (`lab/chromium/teste.py`).
- **CA5 (R4).** Uma estação com `fapolicyd` executa o app instalado por dpkg e nega o mesmo binário solto em `/home`. O app não tenta se atualizar.
- **CA6 (R4, edição Lite).** RAM do app parado, medida em máquina real de 2 GB, registrada em `estacao/edicoes-e-ambiente-grafico`.
- **CA7 (R8).** Restauração do backup em instância nova e login bem-sucedido.
- **CA8 (R10).** GPO testada em VM Windows e perfil testado em Mac.

## 5. Fora de escopo
- Bitwarden Secrets Manager e segredos de máquina (outro caso de uso).
- Esquema do tenant (`gestao/configuracao-como-codigo`) e regras do Keycloak (`identidade/servidor-de-identidade`).
- Política geral do navegador (`estacao/navegador-gerenciado`).

## 6. Dependências
Specs: `estacao/navegador-gerenciado`, `estacao/travas-shadow-ti`, `estacao/edicoes-e-ambiente-grafico`, `estacao/kit-windows`, `identidade/servidor-de-identidade`, `gestao/beta-control-uem`, `gestao/configuracao-como-codigo`, `gestao/inventario-auditoria-lgpd`, `seguranca/cadeia-de-software-segura`. ADRs: `produto/custo-zero-de-licenca`, `estacao/nenhuma-instalacao-sem-ti`, `gestao/tudo-como-codigo`, e a proposta `servidores/vaultwarden-e-bitwarden-oss` (`proposta-adr.md`).

## 7. Perguntas abertas
- Sincronizador de grupos para coleções: escrever ou gerir à mão? (SSO do Vaultwarden não lê grupos.)
- O app desktop entra na Lite de 2 GB antes da medição?
- Espelhar o CRX da extensão no catálogo ou usar a loja?
