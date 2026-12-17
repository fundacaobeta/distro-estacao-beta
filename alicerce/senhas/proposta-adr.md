# Vaultwarden como servidor de senhas e Bitwarden como cliente nas estações

- **Domínio:** servidores
- **Data:** 2026-12-16
- **Status:** Aceito (decisão do dono, 17/12: servidor Vaultwarden e app desktop só na Comum).
- **Fontes:** issue #70 (fundacaobeta/distro-estacao-beta); `alicerce/senhas/ESTUDO.md`

## Contexto
O dono decidiu (#70, 17/12) que o servidor é o Vaultwarden, que toda estação tem a extensão do Bitwarden no Chromium e que o aplicativo desktop entra só na edição Comum. Pela ADR `produto/custo-zero-de-licenca`, nenhum componente pode exigir licença paga. A Bitwarden cloud cobra organização (Teams US$ 4 e Enterprise US$ 6 por usuário/mês). O servidor oficial self-hosted só aceita organização com licença Families ou Enterprise, e os módulos de `bitwarden_license` (SSO, SCIM) só podem rodar em desenvolvimento e teste (`LICENSE_BITWARDEN.txt` §2.1). O Vaultwarden 1.37.5 é AGPL-3.0, tem organizações, coleções e SSO OIDC nativo, e fala o protocolo dos clientes oficiais.

## Decisão
1. O servidor de senhas é o **Vaultwarden**, uma instância por prefeitura, versão fixada, atrás de TLS.
2. Os clientes são os oficiais, **só da build `oss-` (GPL)**. A extensão do Chromium (ID `nngceckbapebfimnlniiiahkandclblb`) vai nas edições Comum, Lite e Escolar. O app desktop, em `.deb` reempacotado pela Beta, vai **só na Comum**. Lite e Escolar ficam só com a extensão.
3. A URL do servidor chega à extensão por managed storage (`3rdparty`, `environment.base`), gerada do repositório do tenant.
4. Flatpak, AppImage e snap ficam fora do app desktop. A política gerada (`politica/gerar.py --edicao`) é a mesma nas três edições; a edição só define se o pacote do app entra.
5. Login por SSO OIDC no Keycloak. A senha mestra continua pessoal. Coleções por secretaria são administradas pelos administradores da organização.

## Status
Aceito pelo dono em 17/12. Provados em laboratório na mesma data: compartilhamento com `bw share`, SSO com Keycloak 26.4.7, instalação forçada e managed storage no Chromium 156 do Debian 13, e o protótipo do sincronizador de grupos (`ESTUDO.md` §0). A medição de RAM do app deixou de ser condição da Lite, porque ela não leva o app.

## Consequências
- Custo de licença zero. Custo de operar um serviço por prefeitura (backup, atualização, monitoramento).
- Suporte oficial da Bitwarden não cobre Vaultwarden. Projeto comunitário: a Beta fixa versão, acompanha o changelog e mantém um plano de saída (`bw export` e outro servidor compatível).
- O SSO do Vaultwarden não lê grupos. Os grupos `sec-*` do Keycloak viram coleções por um sincronizador próprio (protótipo em `alicerce/senhas/sincronizador/`), e a confirmação de membro continua manual.
- Sem recursos Enterprise do SSO da Bitwarden (dispositivo confiável).
- O `.deb` oficial não tem assinatura verificável nem versão arm64. A Beta confere o sha512 do release e assina no seu repositório.
- O app desktop não se atualiza no Linux. A TI controla a versão pelo catálogo.
- Lite e Escolar não carregam o app (cerca de 256 MiB de PSS parado, medido em arm64). Sem o app, essas edições perdem o desbloqueio biométrico e a integração do navegador com o app.
