# Spec gestao/configuracao-como-codigo — Configuração como código e repositório do tenant

## 1. Contexto

O dono pediu que toda a configuração de cada órgão (prefeitura, consórcio, estado) venha como código (#43, ADR `gestao/tudo-como-codigo`). Isso exige: um repositório por tenant com camadas de herança e esquema validado (#43), entrega por pacote assinado com reconciliação e canais (#44), segredos, assinatura e auditoria (#45), um painel para órgão sem TI que abre pull request (#46) e a infraestrutura por módulos OpenTofu (#18, ADR `gestao/opentofu-em-vez-de-terraform`). O dono decidiu: o Git padrão é o GitHub da Fundação, e a prefeitura pode ter o próprio Git (Forgejo, GitLab ou Gitea), então nada pode depender de recurso exclusivo do GitHub (ADR `gestao/git-github-ou-git-da-prefeitura`). Decidiu também que os módulos OpenTofu entram na versão 1.0, junto com a edição servidor. Esta spec é a **dona do contrato do repositório do tenant** (`tenant.yaml`, camadas, pacote assinado). A equipe é uma IA, uma ou duas pessoas e a comunidade (ADR `produto/equipe-ia-e-comunidade`).

## 2. Objetivo

Descrever cada órgão em um repositório de arquivos revisados, validados e assinados, de modo que as estações e os servidores se mantenham iguais ao Git, com rollback, canais de promoção e trilha de auditoria, sem que uma prefeitura sem TI precise editar YAML nem operar terminal.

## 3. Requisitos

- **R1.** Cada tenant tem **um repositório** criado de um modelo, com a estrutura do plano (seção 3.1). O núcleo Beta entra como dependência fixada por versão e hash (`nucleo.lock`), por tag assinada, e não por espelho vivo.
- **R2.** O `tenant.yaml` segue o esquema versionado `beta.tenant/v1`. Configuração inválida é rejeitada antes de chegar a qualquer máquina, com mensagem em português.
- **R3.** As camadas são núcleo → esfera/estado → consórcio (opcional) → órgão → secretaria → máquina. Cada valor é **padrão** (pode ser substituído por camada inferior) ou **trava** (só pode ser reforçada). Uma camada inferior que afrouxa uma trava falha na validação.
- **R4.** Exceção é dado: arquivo com justificativa, responsável e vencimento. Exceção vencida falha na validação, com lembrete 15 dias antes.
- **R5.** A fonte da verdade da máquina é um **pacote de configuração assinado**, gerado do Git, versionado por hash. A estação não clona o Git.
- **R6.** A assinatura segue uma cadeia: chave da Fundação autoriza a chave do tenant, que assina o pacote. A estação aceita só pacote assinado por chave autorizada para o seu órgão, e recusa pacote de outro órgão, pacote adulterado e assinatura expirada.
- **R7.** A estação aplica o pacote por um **agente de pull** (unidade systemd com temporizador, 0 MB em repouso): busca no canal, verifica a assinatura, simula, aplica em ordem fixa, verifica a saúde, volta ao pacote anterior se falhar, e relata o hash aplicado.
- **R8.** Cada item declara sua classe de reação a alteração local: `impedir`, `reverter` ou `alertar`. As travas do núcleo usam `impedir` por padrão.
- **R9.** O pacote é construído uma vez e **promovido entre canais** (`dev`, `piloto`, `estavel`) movendo o ponteiro para o mesmo hash. O canal `estavel` entra em ondas, com pausa automática acima de um limite de falha.
- **R10.** Há **rollback** de configuração por volta do ponteiro do canal, com os últimos N pacotes guardados e uma lista de versões proibidas para rollback de segurança.
- **R11.** Há quatro classes de segredo (A: configuração do órgão; B: máquina; C: infraestrutura; D: cadeia de entrega). O pacote e a imagem **não contêm segredo**, e o renderizador falha se achar padrão de segredo. Os segredos do tenant ficam cifrados no repositório (SOPS e age), e a chave fica sob guarda dupla ou no cofre do consórcio.
- **R12.** Toda mudança passa por pull request com branch protegida, commit assinado, verificações verdes e dois olhos quando toca trava, identidade, rede ou segredo. Quem aprova não é quem propõe.
- **R13.** A pipeline do tenant é feita de **scripts portáveis** chamados pelo GitHub Actions ou pelo CI do Git da prefeitura. O pacote é publicável a partir de qualquer forja, e a verificação na estação é igual nos dois casos.
- **R14.** Migrar entre GitHub e Git da prefeitura é simples (`git push --mirror` mais reconfiguração do CI) e tem teste.
- **R15.** Os **módulos OpenTofu** da edição servidor (identidade, rede e DNS, aplicação, backup, Cloudflare só Workers e Access, UEM) leem o `tenant.yaml` e fazem parte da versão 1.0. Há `plan` automático no pull request, `apply` com aprovação humana, state remoto cifrado e separado por tenant, e `plan` agendado para detectar deriva.
- **R16.** O repositório registra a cadeia de evidência: pedido, pull request, commit assinado, pacote, promoção, relato da máquina. Eventos relevantes (promoção, alteração de trava, exceção, rotação de chave, acesso ao cofre) têm cópia em log imutável fora do Git.
- **R17.** Um **painel** para órgão sem TI gera o pull request a partir de formulários gerados do esquema, com cartões de ação, simulação do efeito em português e bot limitado a abrir pull request. O bot assina o commit com chave própria de bot e põe o nome de quem pediu no trailer `Solicitado-por:`; o PR é revisado por pessoa do órgão ou da Beta (`gestao/commits-do-painel-assinados-por-bot`). No piloto, o painel é um formulário de issue convertido em pull request por um bot.
- **R18.** O modo degradado funciona: se o painel cair, a edição direta no Git continua. Se o Git cair, as estações seguem com o último pacote bom.

## 4. Critérios de aceite

- **CA1 (R1, R2).** O esquema `beta.tenant/v1` está publicado com 3 tenants de exemplo válidos (porte P, M e G) e 5 inválidos que falham com mensagem em português.
- **CA2 (R3).** Um teste mostra uma camada inferior tentando afrouxar uma trava do núcleo e sendo barrada. Outro mostra uma camada inferior substituindo um padrão com sucesso.
- **CA3 (R4).** Uma exceção com vencimento no passado falha na validação, e uma a 15 dias do vencimento gera aviso.
- **CA4 (R2, R5).** A mesma entrada gera os mesmos bytes (reprodutível) para: política gerenciada do Chromium, arquivo de travas do dconf, regras de bloqueio de dispositivos, JSON de realm para o keycloak-config-cli e `tfvars` do OpenTofu.
- **CA5 (R6).** O agente de teste aceita o pacote do próprio tenant e recusa o pacote de outro tenant, o pacote adulterado e o pacote com assinatura expirada.
- **CA6 (R7).** Em uma VM, publicar um pacote no canal `dev` faz a VM aplicar e relatar o hash. Publicar um pacote com falha de saúde faz a volta automática ao pacote anterior.
- **CA7 (R8).** Alterar à mão uma chave de cada classe produz o efeito declarado: `impedir` não deixa alterar, `reverter` desfaz no próximo ciclo e `alertar` gera evento.
- **CA8 (R9, R10).** Promover um pacote entre canais não reconstrói o pacote (o hash é o mesmo). Voltar o canal ao hash anterior faz a máquina voltar, com o tempo medido.
- **CA9 (R11).** O repositório de teste tem `segredos/x.sops.yaml` cifrado. O CI decifra só no runner. O teste falha se o pacote contiver um segredo plantado.
- **CA10 (R12).** Um repositório de teste só aceita merge de commit assinado com checks verdes. Mudança em trava exige duas aprovações. [humano] a proteção de branch é aplicada pelo dono.
- **CA11 (R13, R14).** O mesmo repositório de teste roda a pipeline no GitHub Actions e em um Forgejo local. O pacote gerado nos dois é idêntico em conteúdo e verificado pela mesma estação. O teste de migração (`git push --mirror` e reconfiguração do CI) passa.
- **CA12 (R15).** Do `tenant.yaml` de teste, `tofu plan` e `tofu apply` criam a VM de identidade, a zona DNS e o realm do Keycloak. `tofu destroy` limpa. O `plan` agendado detecta uma alteração manual feita no teste. Os módulos estão marcados na tag 1.0.
- **CA13 (R16).** Dado o hash de um pacote, uma consulta lista o pull request, os revisores, a promoção e as máquinas que o aplicaram.
- **CA14 (R17).** Um formulário gerado do esquema abre um pull request real em repositório de teste, com commit assinado, trailer `Solicitado-por:` e checks verdes. Um usuário de uma secretaria não consegue pedir mudança em outra secretaria nem em campo travado. O bot não consegue fazer merge.
- **CA15 (R17).** Duas pessoas não técnicas decidem aprovar ou rejeitar um pedido de teste apenas pela explicação em português, sem ler YAML.
- **CA16 (R18).** Com o painel fora do ar, uma edição direta no Git chega às máquinas. Com o Git fora do ar, as máquinas continuam com o último pacote bom.
- **CA17 (R7).** O pico de RAM do agente de pull durante a execução em máquina de 2 GB está medido. Se passar do aceitável, o plano troca o motor por binário menor.

## 5. Fora de escopo

- O conteúdo do bloco `identidade` do `tenant.yaml` e o vocabulário de grupos (`identidade/servidor-de-identidade`). Aqui só se reserva a chave e se valida a referência.
- Os modelos de política de cada área: navegador (`estacao/navegador-gerenciado`), políticas (`estacao/politicas-da-estacao`), travas (`estacao/travas-shadow-ti`). Esta spec entrega o mecanismo de camadas e de entrega.
- A construção, a assinatura e a distribuição da imagem do SO (`estacao/base-e-build`, `seguranca/cadeia-de-software-segura`).
- O contrato de perfil de uso (`estacao/instalador-e-provisionamento`).
- O painel completo e próprio com banco de dados. Ele só é construído se o piloto indicar (mais de uns 20 órgãos).
- Cadastro de pessoas e grupos (fica no diretório do órgão, #46 P3).
- Cloudflare além de Workers e Access (ADR `servidores/cloudflare-somente-workers-e-access`).
- Kubernetes, Flux e Argo CD.

## 6. Dependências

- Specs: `identidade/servidor-de-identidade` (bloco `identidade`, papéis), `identidade/identidade-na-estacao`, `gestao/beta-control-uem` (painel UEM, instância por tenant), `gestao/inventario-auditoria-lgpd` (eventos e retenção), `estacao/instalador-e-provisionamento` (primeiro boot, perfil de uso), `estacao/base-e-build` (imagem, chave pública embutida), `estacao/politicas-da-estacao`, `estacao/travas-shadow-ti`, `estacao/navegador-gerenciado`, `seguranca/cadeia-de-software-segura` (assinatura e SBOM), `servidores/servidor-de-aplicacao`, `servidores/dns-e-filtragem`, `laboratorio/laboratorio-e-benchmarks`.
- ADRs: `gestao/tudo-como-codigo`, `gestao/git-github-ou-git-da-prefeitura`, `gestao/opentofu-em-vez-de-terraform`, `gestao/beta-control-uem-multiplataforma`, `estacao/chromium-navegador-padrao`, `estacao/imutavel-preferido`, `estacao/nenhuma-instalacao-sem-ti`, `servidores/cloudflare-somente-workers-e-access`, `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`, `produto/equipe-ia-e-comunidade`.

## 7. Perguntas em aberto

Sem decisão do dono registrada. O plano adota as sugestões das issues de forma provisória.

1. **Linguagem de combinação das camadas** (#43, P1): CUE (unificação) ou YAML com sobreposição mais Conftest. Adotado: CUE, a confirmar na PoC pela qualidade das mensagens de erro.
2. **Um repositório por tenant ou monorepo** (#43, P2). Adotado: um por tenant.
3. **Forma do pacote** (#43, pergunta 10): arquivo OCI no registro ou tarball em espelho HTTP. Adotado: tarball em espelho HTTP, OCI como evolução.
4. **Assinatura e custódia** (#45, P1 e P2): chaves próprias fora de KMS pago e SOPS com age no repositório, com chave no cofre do consórcio. Quem guarda a chave raiz, quantas pessoas e como é a cerimônia. Custo zero exclui HSM pago.
5. **Quem aprova o quê** (#45, P3): dois aprovadores para trava, identidade, rede e segredo, e um para baixo risco.
6. **Quem assina o commit do painel** (#46, P2): decidido em 17/12/2026 (D27, delegada): o bot assina com chave própria e o trailer `Solicitado-por:` leva o nome de quem pediu (`gestao/commits-do-painel-assinados-por-bot`).
7. **Agente de pull próprio ou `ansible-pull` embrulhado** (#44, P1 e pergunta 1). Adotado: agente pequeno que baixa o pacote assinado e roda Ansible local, medido na PoC.
8. **Reação padrão à alteração local** (#44, P2), **periodicidade e atraso** (pergunta 2) e **máquina que fica semanas desligada** (pergunta 3).
9. **Quem pode pausar ou reverter uma onda do canal `estavel`** (#44, pergunta 7).
10. **Painel: construir ou adaptar** (#46, P1). Adotado: formulário de issue no piloto, painel próprio só depois de uns 20 órgãos.
11. **Repositório de tenants público ou privado** (#18, pergunta 2) e **quem tem direito de `apply`** por tenant (#18, pergunta 3).
12. **Revogação rápida em máquina offline** (#45, pergunta 10).
