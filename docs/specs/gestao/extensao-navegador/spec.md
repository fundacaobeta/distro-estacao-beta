# Spec gestao/extensao-navegador — Extensão de navegador para descoberta de SaaS e shadow TI

## Contexto

O dono quer uma extensão no estilo da Torii que descubra os serviços web usados na prefeitura e combata a shadow TI (#61, #7, ADR `gestao/extensao-navegador-descoberta-saas`, escopo de coleta em `gestao/extensao-navegador-escopo-de-coleta`). Monitorar a navegação de servidores públicos é tratamento de dados pessoais sujeito à LGPD (#9). A existência da extensão é decisão aceita, e o escopo mínimo de coleta (eTLD+1, logins por método e contadores) é proposta. A extensão só consome o contrato `beta.telemetria/v1` e o protocolo `br.beta.agente`, definidos em `gestao/agente-beta`. Ela não tem rede própria: tudo sai pelo BETA Agente.

## Objetivo

Mostrar à TI de cada prefeitura quais serviços web estão em uso e quais estão fora do catálogo aprovado, coletando só o domínio registrável, o método de login e contadores, de forma visível ao servidor público e sem virar vigilância de navegação.

## Requisitos

- **R1. Manifest V3.** A extensão é MV3, com service worker, sem código remoto e sem `eval`. Funciona em Chromium, Chrome e Edge (Chromium 116 ou mais). O Firefox não é alvo, porque a Estação não o usa.
- **R2. Instalação forçada por política.** A extensão é instalada por `ExtensionInstallForcelist` no Chromium, Chrome e Edge. O usuário não consegue desativá-la nem removê-la. A política vem do repositório do tenant (`gestao/configuracao-como-codigo`).
- **R3. Coleta mínima.** A extensão registra apenas: `dominio` (eTLD+1, minúsculas), `contagem`, `janela_inicio`, `janela_fim` e, em login, `metodo` (`senha`, `oauth`, `sso`, `desconhecido`). Não coleta nem guarda URL completa, caminho, parâmetros, título, conteúdo, texto digitado, valor de formulário, senha, cookie, usuário ou e-mail.
- **R4. eTLD+1 local.** O domínio registrável é calculado na própria extensão com a Public Suffix List embarcada e versionada. A URL original nunca sai do contexto da aba e não é persistida.
- **R5. Detecção de login por método.** A extensão infere `metodo` por sinais estruturais, sem ler o valor de campo algum e sem registrar quem entrou. Só há `saas.login` quando existe sinal de autenticação:
  - envio de formulário com campo de senha: `senha`;
  - redirecionamento para endpoint OAuth/OIDC ou SAML conhecido: `oauth` ou `sso`;
  - `desconhecido`: há sinal de autenticação e o método não é classificável. Casos: envio de formulário sem campo de senha, mas com `autocomplete` `username`, `current-password` ou `one-time-code`; redirecionamento para endpoint de autorização não reconhecido como OAuth, OIDC ou SAML conhecido (caminho `/authorize` ou parâmetro `response_type`).
  Página sem nenhum sinal de autenticação gera só `saas.uso`, nunca `saas.login`. Chamadas de WebAuthn ou passkey (`navigator.credentials.get`) não são observadas hoje, porque exigiriam injetar código no contexto da página, e ficam fora do R5 até decisão nova. Decisão: **Status: Aceito (delegado), 17/12/2026**, por delegação do dono, revisável por ele. O agregador não suprime nenhum método: cada `saas.login` emitido já tem sinal de autenticação.
- **R6. Agregação.** A extensão agrega por eTLD+1 e por janela de 15 minutos e envia no máximo 256 eventos por mensagem. Dados em memória persistente local são apagados após o envio confirmado.
- **R7. Só pelo agente.** A extensão fala só com o host `br.beta.agente` (mensagens nativas). Não faz requisição de rede própria para envio de dados, e o manifesto não pede permissão de rede além da necessária para observar a navegação.
- **R8. Catálogo aprovado.** A TI mantém, por tenant, a lista de domínios aprovados. A extensão a recebe do agente (`op: config`) ou da política gerenciada (`CatalogoAprovado`, que prevalece). Subdomínios valem. O uso é classificado como `aprovado` ou `fora do catálogo` e o backend compara com o uso real.
- **R9. Aviso opcional.** Quando a política `AvisoNaoAprovado` está ligada, a extensão mostra um aviso não bloqueante ao abrir serviço fora do catálogo. Padrão: desligado. A extensão nunca bloqueia a navegação.
- **R10. Interruptor do tenant.** Com `ColetaSaas` falso na política ou `coleta.saas` falso na configuração do agente, a extensão não registra nem envia nada.
- **R11. Transparência ao usuário.** O ícone e o popup da extensão são visíveis e mostram, em português claro: o que é coletado, o que não é, quem vê (TI da prefeitura), o estado (coletando ou desligado), a base legal e o contato do encarregado. O contato vem do campo `ContatoEncarregado` da política gerenciada (objeto com `Email`, `Telefone` e `Endereco`, texto de até 200 caracteres cada, só para exibição, nunca coletado nem enviado). Sem o campo, o popup diz "contato não configurado pela TI". O aviso de transparência é o documento da política de `gestao/inventario-auditoria-lgpd` (R3).
- **R12. LGPD.** Antes de ligar a coleta em um órgão existem: RIPD, base legal, aviso aos servidores e definição de quem acessa o dado por tenant. Sem esses itens, o tenant sobe com `ColetaSaas` falso.
- **R13. Navegação privada.** Em janela anônima ou privada a extensão não coleta (comportamento padrão: ela não é habilitada nesses modos).
- **R14. Privacidade testada.** Testes automáticos provam que nenhum evento contém campo proibido, mesmo com entradas hostis (URL com credenciais, `@`, porta, IP, domínio interno sem sufixo público, IDN).
- **R15. Permissões mínimas.** O manifesto pede só as permissões necessárias e cada uma tem justificativa escrita. A revisão rejeita permissão nova sem justificativa.
- **R16. Assinatura e distribuição.** O pacote é assinado. O Chromium e o Edge recebem por URL de atualização própria da prefeitura ou da Beta (sem loja), e o Chrome pela forma que a política permitir em cada plataforma.

## Critérios de aceite

- **CA1 (R1, R16).** O mesmo pacote carrega em Chromium (via política, em contêiner) e troca mensagens com o host falso e com o agente real.
- **CA2 (R2).** Com a política aplicada, a extensão aparece instalada e sem botão de remover nos navegadores. Em Windows com Edge e Chrome, a instalação é verificada em máquina real `[humano]`.
- **CA3 (R3, R4, R14).** O teste de privacidade alimenta URLs como `https://user:senha@intranet.exemplo.gov.br:8443/a/b?token=x#f` e `http://10.0.0.5/login` e confirma que os eventos têm só `dominio` válido. Domínio sem eTLD+1 válido (IP, `localhost`, nome interno) é descartado ou marcado conforme o contrato, e nunca vai com caminho.
- **CA4 (R5).** Páginas de teste com formulário de senha, OAuth e SSO produzem `senha`, `oauth` e `sso`. Página sem sinal de autenticação produz só `saas.uso` e **nenhum** `saas.login`. Formulário sem campo de senha com `autocomplete=username` ou `one-time-code`, e redirecionamento para endpoint de autorização não reconhecido, produzem `desconhecido`. O valor digitado não aparece em nenhum evento nem em armazenamento.
- **CA5 (R6).** 1.000 acessos ao mesmo domínio em 15 minutos geram um evento com `contagem` 1000, e nenhuma mensagem passa de 256 eventos.
- **CA6 (R7).** A análise do tráfego da extensão em teste mostra zero requisição de rede para fora do navegador feita por ela, e o manifesto não tem `host_permissions` usadas para envio. (Observação: `host_permissions` amplas podem ser necessárias para observar; a justificativa é registrada em R15.)
- **CA7 (R8, R9).** Com `CatalogoAprovado` definido, o catálogo da política prevalece sobre o do agente. Domínio fora do catálogo mostra aviso só se `AvisoNaoAprovado` for verdadeiro, e a navegação nunca é interrompida.
- **CA8 (R10).** Com `ColetaSaas` falso, zero mensagens `eventos` chegam ao agente em um teste de 1.000 acessos.
- **CA9 (R11).** O popup mostra o texto de transparência, o estado e o contato do encarregado, lido de `ContatoEncarregado` na política gerenciada, e o teste de interface confirma que o estado muda com a política.
- **CA10 (R12).** O repositório do tenant só ativa `ColetaSaas` se o campo `ripd_aprovado` estiver preenchido (referência ao documento), e um teste de configuração falha caso contrário. A aprovação do RIPD em si é `[humano]`.
- **CA11 (R13).** Em janela anônima do Chromium, zero eventos.
- **CA12 (R15).** Cada permissão do manifesto tem uma linha de justificativa no `plan.md`, e o CI falha se uma permissão nova aparecer sem ela.
- **CA13 (R1).** O CI procura `eval`, `new Function` e `import()` remoto e falha se encontrar.

## Fora de escopo

- Leitura de conteúdo de página, captura de tela, teclas, formulários, histórico completo e tempo de uso por página.
- Bloqueio de sites e filtragem de conteúdo (função de `servidores/dns-e-filtragem`).
- Gerenciador de senhas e SSO.
- Inventário de extensões de outros fornecedores (estudo futuro).
- Safari e navegadores móveis.
- Painel e relatórios (`gestao/beta-control-uem`).
- Definição do contrato e do agente (`gestao/agente-beta`).

## Dependências

- `gestao/agente-beta`: contrato `beta.telemetria/v1` e host `br.beta.agente`.
- `estacao/navegador-gerenciado`: políticas e lista de extensões.
- `gestao/inventario-auditoria-lgpd`: política de dados, retenção e aviso de transparência.
- `gestao/configuracao-como-codigo`: onde a política e o catálogo do tenant vivem.
- `gestao/beta-control-uem`: recebe e exibe os eventos.
- `estacao/kit-windows`: Edge e Chrome em máquinas Windows.
- ADRs `gestao/extensao-navegador-descoberta-saas` e `gestao/extensao-navegador-escopo-de-coleta`.

## Perguntas em aberto

- **#61 pergunta 1:** a coleta mínima atende, ou o dono quer URL completa e tempo de uso por serviço? Decidido em 17/12/2026 (D26, delegada): a coleta mínima (eTLD+1, logins e contadores) está aprovada como está (R3). Mudar isso exige novo contrato (`v2`), novo RIPD e revisão do aviso.
- **#61 pergunta 2:** onde os dados ficam? Decidido: BETA Control da prefeitura, com a Fundação vendo só contagens agregadas por tenant (D34).
- **#61 pergunta 3:** substituição do osquery pelo agente. Não afeta a extensão, que só depende do host `br.beta.agente`.
- **#62 pergunta 3:** qual navegador nas máquinas Windows 10 e 11 (Chromium com as mesmas políticas, ou Edge gerenciado)? Define em quais navegadores o CA2 é testado.
- **#9:** retenção e quem acessa os eventos `saas.*` por tenant. A proposta de 90 dias pesquisável e 12 meses em arquivo cifrado vale até decisão do encarregado e do jurídico.
- Base legal do tratamento (execução de política pública, segurança, outra) e a necessidade de consulta aos sindicatos ou representantes dos servidores: decisão do controlador `[humano]`.
