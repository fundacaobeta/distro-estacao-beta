# Spec identidade/servidor-de-identidade — Servidor de identidade e contrato de identidade da Beta

## 1. Contexto

Cada órgão chega com uma identidade diferente: Active Directory (AD) Microsoft, OpenLDAP, Entra ID, Google Workspace, sistemas web com login próprio ou nada (#16, #15, #47). O dono decidiu que o AD é só uma das formas aceitas e que o Keycloak entra como corretor (broker) de identidade para todas elas (ADR `identidade/identidade-multiprovedor-keycloak`). O papel Identidade do servidor entrega diretório mais Keycloak já configurados (#15, #47). O dono delegou a escolha do servidor de domínio: a primeira opção é o **UCS** (Univention Corporate Server/Nubus, edição gratuita AGPL), a validar em uma prova de conceito de 2 semanas (ADR `identidade/servidor-de-dominio-ucs`). Se o UCS falhar nos critérios, a alternativa é Samba AD + Keycloak montados pela Beta por código. O dono também decidiu que o login da estação com Entra e Google é **suportado** (não experimental), passando pelo Keycloak, e que os módulos OpenTofu entram na versão 1.0 junto com a edição servidor. Esta spec é a **dona do contrato de identidade** (atributos, grupos, realms, protocolos) que a estação (`identidade/identidade-na-estacao`) e os aplicativos consomem.

## 2. Objetivo

Entregar um servidor de identidade reproduzível por tenant, com um contrato único e estável de identidade. A mesma pessoa deve entrar na estação (login da máquina) e nos aplicativos web (login de aplicação) com qualquer provedor de origem, sem que estação ou aplicativo conheçam o provedor.

## 3. Requisitos

- **R1.** Há dois logins separados. O **login da máquina** vem do servidor de domínio do tenant (UCS, Samba AD, AD Microsoft, FreeIPA, LDAP) e, para Entra e Google, passa pelo Keycloak (ver R14). O **login de aplicação** vem sempre do Keycloak. O Keycloak não substitui o diretório de domínio para o Kerberos e o SMB.
- **R2.** O servidor entrega, para o órgão sem legado, o **UCS** (padrão, sujeito ao resultado da PoC de 2 semanas) com Keycloak integrado. Se a PoC reprovar, o padrão passa a ser o **Samba AD DC** com DNS integrado mais o Keycloak montados pela Beta. O FreeIPA fica como opção "só Linux". O OpenLDAP só entra como legado a federar.
- **R3.** O Keycloak é instalado em todo tenant (mínimo, como corretor, se o órgão já usa Entra ou Google para tudo) e federa por LDAP/AD (com Kerberos/SPNEGO), Entra ID, Google, SAML e OIDC genéricos.
- **R4.** Há **um realm Keycloak por tenant**. Não se usa o realm `master` para usuários, e nenhum realm enxerga usuários de outro.
- **R5.** O contrato define os protocolos suportados: Kerberos 5, LDAP sobre TLS (LDAPS ou StartTLS) e DNS SRV para a máquina; OIDC (authorization code com PKCE S256) e SAML 2.0 para aplicativos.
- **R6.** O contrato define os **atributos** do usuário e os **claims** emitidos nos tokens, com minimização: CPF e dados sensíveis não entram por padrão.
- **R7.** O contrato define o **vocabulário único de grupos e papéis** (papéis padrão da Beta mais grupos de secretaria), com mapeamento configurável por provedor e por órgão.
  - O bloco `ldap` do contrato declara como o diretório publica a filiação: `grupo_classes` (ex.: `posixGroup`, `groupOfUniqueNames`, `group`), `grupo_membro_atributo` (`memberUid`, `uniqueMember`, `member`) e `grupo_membro_tipo` (`UID` ou `DN`). O padrão é `posixGroup`/`memberUid`/`UID`, e o AD usa `group`/`member`/`DN`. A falta desses campos deixava os usuários sem grupos no Keycloak (#65).
- **R8.** O gov.br entra como IdP OIDC externo no Keycloak **só para cidadão**. O servidor público não usa o gov.br como IdP primário.
- **R9.** O servidor de identidade é descrito por código (bloco `identidade` do `tenant.yaml`, OpenTofu e keycloak-config-cli). Nenhuma configuração depende de clique no console, e o realm exportado não contém segredo. O realm usa referências `$(env:...)` para os segredos, então o pipeline do tenant precisa rodar o keycloak-config-cli com `IMPORT_VARSUBSTITUTION_ENABLED=true`. Sem essa opção, o segredo do cliente vira o texto literal da referência. Com a opção ligada e uma variável ausente, a importação falha sem importar nada.
- **R10.** Cada provedor tem nível de suporte declarado (suportado, experimental ou fora de escopo) e uma lista de custos que o órgão assume.
- **R11.** A conta de ingresso no domínio e as contas de serviço (leitura LDAP do Keycloak) têm privilégio mínimo e custódia no cofre do tenant. A estação nunca recebe a senha de um administrador.
- **R12.** O servidor tem backup restaurável do diretório e do banco do Keycloak, e a restauração é testada.
- **R13.** Os eventos de login e de administração (diretório e Keycloak) são exportados para o log do tenant, segundo a política de `gestao/inventario-auditoria-lgpd`.
- **R14.** O login da estação com **Entra ID e Google Workspace é suportado** e passa pelo Keycloak (corretor). O mecanismo exato (ver plano, seção 3.9) é escolhido na PoC. Cada tenant com Entra ou Google tem login de máquina funcional, com perda de rede e revogação testadas.
- **R15.** Os módulos OpenTofu da edição servidor (identidade, rede/DNS, aplicação) fazem parte da versão 1.0 e criam o servidor de identidade a partir do `tenant.yaml`.
- **R16.** A PoC do UCS dura 2 semanas e decide com cinco critérios: custo zero confirmado, compatibilidade com AD, Keycloak integrado, uma instância por prefeitura, e atualização e backup.

## 4. Critérios de aceite

- **CA1 (R1, R2, R3).** Em laboratório, o servidor de domínio escolhido (UCS ou, se reprovado, Samba AD) e o Keycloak sobem a partir de um `tenant.yaml` de órgão "sem nada". Um usuário criado no domínio entra por SSSD em uma estação e por SSO (OIDC) em um aplicativo de teste do Dokploy.
- **CA2 (R3, R10).** A matriz "provedor × login de aplicação × login da máquina" está preenchida para AD Microsoft, Samba AD, FreeIPA, OpenLDAP, Entra e Google, com o resultado "funciona", "funciona com ressalva" ou "não funciona", e o nível de suporte de cada linha.
- **CA3 (R3).** O Keycloak federa Entra e Google como IdPs externos, e o SSO funciona em um aplicativo de teste com cada um.
- **CA4 (R4).** Dois realms de teste (dois tenants) coexistem. Um usuário do realm A não consegue autenticar nem listar dados no realm B (teste automatizado).
- **CA5 (R5, R6).** O token OIDC de teste contém exatamente os claims do contrato (`sub`, `preferred_username`, `email`, `name`, `beta_tenant`, `beta_secretaria`, `groups`) e nenhum CPF. Um teste automatizado compara o token com o esquema do contrato.
- **CA6 (R7).** Os papéis padrão e os grupos de secretaria chegam iguais ao token e ao `id`/SSSD da estação para um mesmo usuário, vindo de Samba AD, de OpenLDAP e de Entra (por mapeamento).
- **CA7 (R8).** Em ambiente de homologação do gov.br, o fluxo gov.br → Keycloak → aplicativo funciona para um usuário de teste, com um cliente por tenant (ou a decisão registrada sobre intermediário).
- **CA8 (R9).** Destruir e recriar o servidor de identidade a partir do código reproduz o realm e as configurações. Uma varredura de segredos (gitleaks ou equivalente) no realm exportado e no repositório não encontra nada.
- **CA9 (R11).** A conta de ingresso de teste só consegue ingressar máquinas (não lê senhas nem altera grupos), e a estação ingressa sem receber credencial de administrador (OTP no FreeIPA, conta delegada no Samba AD).
- **CA10 (R12).** Restaurar o backup em uma VM limpa devolve usuários, grupos e clientes OIDC, com o tempo medido e registrado.
- **CA11 (R13).** Um login falho e a criação de conta privilegiada geram evento visível no log do tenant em até 5 minutos (proposta, a validar no laboratório).
- **CA12 (R16).** O relatório da PoC do UCS (2 semanas) responde aos cinco critérios com evidência: (a) custo zero: termos e edição gratuita lidos, sem assinatura exigida para uso por prefeitura e para o consórcio operar vários tenants, confirmados por escrito; (b) compatibilidade com AD: ingresso de estação, GPO básica e ferramentas de AD funcionam; (c) Keycloak integrado ao diretório, com SSO em app de teste; (d) duas instâncias isoladas, uma por tenant; (e) atualização de versão e backup com restauração em VM limpa, com tempos medidos. Qualquer critério reprovado aciona a alternativa Samba AD + Keycloak e registra-se o motivo.
- **CA13 (R14).** Com Entra e depois com Google, um usuário de teste entra na estação por SSSD, com a rede cortada continua entrando pelo prazo do cache, e uma conta revogada deixa de entrar quando a estação alcança o servidor. Resultado "funciona" em cada provedor, ou o relato de ressalva vai ao dono.
- **CA14 (R15).** `tofu apply` com o `tenant.yaml` de teste cria o servidor de identidade, e `tofu destroy` o remove. O módulo está na tag 1.0.

## 5. Fora de escopo

- Cadastro e ciclo de vida de pessoas (RH, entrada e saída). O diretório do órgão continua sendo a fonte do cadastro, e o painel só lê grupos (#46, P3). Fica de fora também um produto completo de IGA (midPoint). A governança mínima, em que a folha de pagamento importada é comparada com o diretório e o sistema abre um PR no repositório do tenant que desativa contas de quem saiu e põe data de fim em terceiros, é decidida em [identidade/governanca-de-identidade-minima-com-rh](../../../adr/identidade/governanca-de-identidade-minima-com-rh.md) e entra em tarefa própria (T-RH abaixo), não nos requisitos desta spec.
- Migração de AD Microsoft para Samba AD (opcional e posterior; não é oferecida no 1.0).
- Login de estação por OIDC direto (experimental no upstream) e por certificado ICP-Brasil (`aplicativos/certificados-e-assinatura`).
- Zero Trust e proxy de acesso (`servidores/cloudflare-somente-workers-e-access`).
- Hard fork do UCS. Só entra como seguro de último caso, sob gatilho de `produto/desenvolver-o-minimo`.
- Cliente da estação (realmd, SSSD, cache offline): vive em `identidade/identidade-na-estacao`.
- Login de sistemas legados que não falam OIDC/SAML além do proxy de autenticação documentado.

## 6. Dependências

- Specs: `identidade/identidade-na-estacao` (consumidora), `gestao/configuracao-como-codigo` (dona do `tenant.yaml` e do pacote), `servidores/servidor-de-aplicacao`, `servidores/dns-e-filtragem` (DNS do diretório e SRV), `gestao/beta-control-uem` (leitura de grupos), `gestao/inventario-auditoria-lgpd`, `seguranca/deteccao-e-resposta`.
- ADRs: `identidade/servidor-de-dominio-ucs`, `identidade/identidade-multiprovedor-keycloak`, `servidores/edicoes-servidor-keycloak-dokploy`, `gestao/tudo-como-codigo`, `gestao/opentofu-em-vez-de-terraform`, `produto/custo-zero-de-licenca`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`.

## 7. Perguntas em aberto

Decididas pelo dono e fora desta lista: login de estação com Entra e Google suportado via Keycloak; servidor de domínio UCS primeiro, Samba AD + Keycloak como alternativa; módulos OpenTofu na 1.0.

1. **Termos do UCS para consórcio:** a Fundação ou o consórcio podem operar UCS para várias prefeituras sem assinatura por órgão? Depende de resposta escrita da Univention (#47). A PoC verifica.
2. **Diretório da Beta ao lado do provedor de nuvem** (#16, P2): sempre, só com aceite de custo, ou nunca. Proposta adotada: só se o órgão aceitar o custo e a operação extra.
3. **Realm por tenant ou "Organizations"** (#16, P3). Proposta adotada: realm por tenant. Reavaliar Organizations após teste.
4. **Vocabulário de grupos** (#16, P4). Proposta adotada: conjunto padrão da Beta com extensão por órgão.
5. **gov.br:** um cliente por prefeitura ou intermediário da Fundação (#16, pergunta 8), com impacto LGPD de cada um.
6. **Política de fonte da verdade** quando há dois provedores (AD e Entra) e quem manda na senha (#16, comentário, pergunta 1).
7. **Alta disponibilidade** do Keycloak e do diretório por porte (#16, perguntas 6 e 10).
8. **Custódia** das chaves do realm e dos segredos de cada federação (#16, pergunta 7; #45).
9. **Mecanismo do login da máquina com Entra e Google via Keycloak:** a escolha técnica sai da PoC (plano, seção 3.9). Se nenhum mecanismo cumprir CA13 sem custo, o dono decide entre aceitar a ressalva ou cobrir o custo do órgão.
