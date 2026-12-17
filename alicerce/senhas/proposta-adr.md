# Vaultwarden como servidor de senhas e Bitwarden como cliente nas estações

- **Domínio:** servidores
- **Data:** 2026-12-16
- **Status:** Proposto
- **Fontes:** issue #70 (fundacaobeta/distro-estacao-beta); `alicerce/senhas/ESTUDO.md`

## Contexto
O dono decidiu que toda estação terá o Bitwarden em duas formas, a extensão no Chromium e o aplicativo desktop (#70). Pela ADR `produto/custo-zero-de-licenca`, nenhum componente pode exigir licença paga. A Bitwarden cloud cobra organização (Teams US$ 4 e Enterprise US$ 6 por usuário/mês). O servidor oficial self-hosted só aceita organização com licença Families ou Enterprise, e os módulos de `bitwarden_license` (SSO, SCIM) só podem rodar em desenvolvimento e teste (`LICENSE_BITWARDEN.txt` §2.1). O Vaultwarden 1.37.5 é AGPL-3.0, tem organizações, coleções e SSO OIDC nativo, e fala o protocolo dos clientes oficiais.

## Decisão
1. O servidor de senhas é o **Vaultwarden**, uma instância por prefeitura, versão fixada, atrás de TLS.
2. Os clientes são os oficiais, **só da build `oss-` (GPL)**: extensão do Chromium (ID `nngceckbapebfimnlniiiahkandclblb`) e app desktop em `.deb` reempacotado pela Beta.
3. A URL do servidor chega à extensão por managed storage (`3rdparty`, `environment.base`), gerada do repositório do tenant.
4. Flatpak, AppImage e snap ficam fora do app desktop.
5. Login por SSO OIDC no Keycloak. A senha mestra continua pessoal. Coleções por secretaria são administradas pelos administradores da organização.

## Status
Proposto. Depende de: prova de `bw share` e do SSO com Keycloak, instalação forçada no Chromium, medição de RAM do app na Lite em máquina real (todos com roteiro em `alicerce/senhas/lab/`, ainda não executados).

## Consequências
- Custo de licença zero. Custo de operar um serviço por prefeitura (backup, atualização, monitoramento).
- Suporte oficial da Bitwarden não cobre Vaultwarden. Projeto comunitário: a Beta fixa versão, acompanha o changelog e mantém um plano de saída (`bw export` e outro servidor compatível).
- Sem mapeamento de grupos `beta-*`/`sec-*` do Keycloak para coleções: exige sincronizador próprio ou gestão manual.
- Sem recursos Enterprise do SSO da Bitwarden (dispositivo confiável).
- O `.deb` oficial não tem assinatura verificável nem versão arm64. A Beta confere o sha512 do release e assina no seu repositório.
- O app desktop não se atualiza no Linux. A TI controla a versão pelo catálogo.
