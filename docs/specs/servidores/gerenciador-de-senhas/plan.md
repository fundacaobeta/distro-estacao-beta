# Plano — servidores/gerenciador-de-senhas

## 1. Arquitetura
- Uma instância Vaultwarden por tenant, atrás de TLS, com banco SQLite e backup cifrado. Ela é provisionada pelo módulo do tenant (`gestao/configuracao-como-codigo`).
- Login por SSO OIDC no Keycloak do tenant (`identidade/servidor-de-identidade`). A senha mestra fica com o usuário.
- No Chromium, `politica/gerar.py` (em `alicerce/senhas/politica/`) renderiza `ExtensionInstallForcelist` e o managed storage com a URL do servidor. O trecho entra no gerador de `estacao/navegador-gerenciado`, junto com `PasswordManagerEnabled=false`.
- O app desktop é a build `oss-` em `.deb`, reempacotada no repositório apt assinado da Beta e instalada só na Comum.
- No Windows e no macOS, GPO e perfil de configuração levam a extensão, e o app vem pelo kit Windows e pelo BETA Control.

## 2. Componentes e licenças
| Peça | Licença | Observação |
|---|---|---|
| Vaultwarden | AGPL-3.0 | Não é afiliado à Bitwarden. Versão fixada |
| Extensão e app Bitwarden, builds `oss-` | GPL-3.0 | Nunca a build `bit-` |
| Keycloak | Apache-2.0 | Já está no núcleo do servidor |

## 3. Contratos
Nenhum contrato novo entre módulos. A spec consome o repositório do tenant (`gestao/configuracao-como-codigo`) e o login do Keycloak (`identidade/servidor-de-identidade`).

## 4. Decisões
- ADR [servidores/gerenciador-de-senhas-vaultwarden](../../../adr/servidores/gerenciador-de-senhas-vaultwarden.md).
- Escolha local: o bootstrap da organização é por API, porque o `bw` não cria organização.
- Estudo e provas de laboratório em `alicerce/senhas/` (`ESTUDO.md`, `lab/`).

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Uma mudança de protocolo dos clientes quebra a combinação com o Vaultwarden | Versões fixadas e teste de compatibilidade a cada atualização (R11) |
| Dois cofres de senha (Chromium e Bitwarden) | `PasswordManagerEnabled=false` na camada comum |
| Perda da senha mestra | Sem recuperação, dois administradores e coleções para itens do órgão (R7) |
| Órgão sem saída para a loja de extensões | Espelho do CRX no catálogo da TI |

## 6. Estratégia de teste
- **Servidor:** `alicerce/senhas/lab/provar-servidor.sh` e `provar-sso.sh` em contêiner.
- **Chromium:** teste de política em `alicerce/senhas/lab/chromium/`.
- **Máquina real:** `fapolicyd`, RAM do app e GPO em Windows e Mac são `[humano]`.
