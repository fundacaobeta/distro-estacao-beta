# Tarefas — identidade/servidor-de-identidade

Marca `[humano]`: tarefa que um agente de IA não executa sozinho (aprovação, conta em serviço externo, compra, análise jurídica, acesso físico).

## Fase 0: prova de conceito e medição

- [ ] T1 PoC de 2 semanas do UCS (edição gratuita) com Keycloak integrado, uma instância por tenant. Resultado: relatório com os cinco critérios de R16 (custo zero, compatibilidade com AD, Keycloak integrado, uma instância por prefeitura, atualização e backup), RAM e disco para o porte P, e veredito "aprova" ou "reprova". Se reprovar, seguir com o Samba AD + Keycloak nas tarefas seguintes. [humano] pedir à Univention a resposta escrita sobre uso pela Fundação e pelo consórcio e aprovar o veredito.
- [ ] T1b Em paralelo, subir um Samba AD DC e um Keycloak (VM efêmera ou libvirt) como alternativa e como base de comparação. Resultado: `kinit` e login OIDC funcionam, com RAM e disco medidos.
- [ ] T2 Federar o servidor de domínio escolhido (UCS, ou Samba AD se reprovado) no Keycloak (LDAPS, conta de leitura) e entrar por SSO em um aplicativo de teste do Dokploy. Resultado: token com os claims de `beta.identidade/v1`.
- [ ] T3 Escolher o mecanismo do login de máquina com Entra e Google via Keycloak (plano, §3.9): testar o candidato 1 (conta no domínio provisionada pelo Keycloak), o FreeIPA com IdP externo e, como apoio, Himmelblau e Secure LDAP. Resultado: um mecanismo escolhido, que cumpre CA13. [humano] criar o tenant de teste do Entra e a conta de teste do Google.
- [ ] T3b Federar Entra e Google como IdPs externos no Keycloak e fazer SSO em um aplicativo. Resultado: matriz preenchida para a coluna "login de aplicação". [humano] criar o tenant de teste do Entra e a conta de teste do Google e dar o consentimento do administrador.
- [ ] T4 Comparar keycloak-config-cli e provider OpenTofu `keycloak/keycloak` para aplicar o realm (idempotência, segredos, versão atual do Keycloak). Resultado: um escolhido, registrado no plano.
- [ ] T5 PoC do gov.br em homologação: gov.br → Keycloak → aplicativo. Resultado: fluxo funcionando ou lista de bloqueios. [humano] cadastrar o serviço no ambiente de homologação do gov.br e obter o cliente.
- [ ] T6 Comparar UCS e Samba AD + Keycloak no mesmo hardware (migração de AD, GPO, SSO, backup, tempo de instalação para quem não tem TI). Resultado: tabela anexada ao relatório de T1.

## Fase 1: contrato

- [ ] T7 Escrever o esquema do bloco `identidade` do `tenant.yaml` (JSON Schema ou CUE, seguindo a escolha de `gestao/configuracao-como-codigo`) com 3 exemplos válidos e 5 inválidos. Resultado: validação passa e falha como esperado, com mensagem em português.
- [ ] T8 Escrever o contrato de claims e atributos (`beta.identidade/v1`) em arquivo legível por máquina e o teste de conformidade (CA5). Resultado: teste falha se aparecer CPF ou claim fora do contrato.
- [ ] T9 Definir o vocabulário de grupos e papéis em arquivo de dados, com o mapeamento por provedor. Resultado: o mesmo usuário recebe os mesmos grupos vindo de Samba AD, OpenLDAP e Entra (CA6). [humano] o dono aprova os papéis padrão e seus nomes.
- [ ] T10 Escrever a política de sessão e de MFA (TOTP e WebAuthn no Keycloak, obrigatório para `beta-ti`, `beta-admin-tenant`, `beta-suporte`). Resultado: realm de teste aplicando a política.

## Fase 2: servidor por código

- [ ] T11 Papel Ansible do servidor de domínio: UCS (instalação, DNS, SRV, OU de computadores, conta de ingresso delegada, Keycloak integrado) e, se a alternativa for acionada, Samba AD. Resultado: Molecule/Testinfra verdes.
- [ ] T12 Papel Ansible do FreeIPA como opção "só Linux" (servidor, OTP de ingresso). Resultado: Molecule verde. Opcional se a prioridade for outra.
- [ ] T13 Módulo OpenTofu da edição Identidade, incluído na versão 1.0 junto da edição servidor (VM, rede, DNS, volumes, variantes `ucs` e `samba-ad`) e papel Keycloak (instalação, banco, TLS, realm importado). Resultado: do `tenant.yaml` sai um servidor de identidade; `tofu destroy` limpa (CA14). O módulo é publicado com a tag 1.0.
- [ ] T14 Réplica de DC para porte M e G e teste de queda de um DC. Resultado: login continua com um DC fora.
- [ ] T15 Backup e restauração do diretório e do banco do Keycloak, com restauração em VM limpa. Resultado: tempo de restauração medido e registrado (CA10).
- [ ] T16 Exportar eventos de login e de administração para o log do tenant. Resultado: evento aparece em até 5 minutos (CA11).

## Fase 3: legado e provedores

- [ ] T17 Cenário "AD Microsoft existente": estação ingressa e Keycloak federa. Resultado: validado em AD de teste. [humano] fornecer acesso a um AD de teste ou a licença de avaliação gratuita.
- [ ] T18 Cenário "OpenLDAP legado" e "sistema web com login próprio atrás de oauth2-proxy". Resultado: matriz de legado validada.
- [ ] T19 Cenário "Entra e Google no login da máquina" com o mecanismo escolhido em T3, perda de rede e revogação de conta, em conjunto com `identidade/identidade-na-estacao`. Resultado: CA13 verde com cada provedor, ou relato de ressalva ao dono.
- [ ] T20 Teste de isolamento entre dois tenants (CA4). Resultado: teste automatizado verde.

## Fase 4: decisões e publicação

- [ ] T21 Lista de custos que o órgão assume por provedor (Entra Domain Services, edição do Google com Secure LDAP) e matriz final com nível de suporte. Resultado: documento em `docs/` do domínio. [humano] revisar os preços e termos dos fornecedores antes de publicar.
- [ ] T22 [humano] O dono decide: diretório da Beta ao lado da nuvem (P2), realm por tenant, vocabulário de grupos, gov.br por tenant ou intermediário, e o veredito do UCS. Resultado: decisões registradas na issue de origem e refletidas nas ADRs.
- [ ] T23 [humano] Análise jurídica do gov.br: termos de uso de dados e implicações LGPD de cliente por prefeitura contra intermediário. Resultado: parecer anexado.
- [ ] T24 Publicar os runbooks de operação (restaurar, trocar DC, rotacionar chave de realm, revogar conta) e o guia "órgão sem nada". Resultado: runbooks testados no laboratório.
