# Tarefas — gestao/configuracao-como-codigo

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 0: prova de conceito e medição

- [ ] T1 PoC do esquema: modelar `beta.tenant/v1` em CUE e, em paralelo, em JSON Schema mais Conftest, com o teste "camada inferior afrouxa uma trava". Resultado: tabela comparando mensagens de erro, tempo de validação e facilidade de ler; escolha registrada (CA2). [humano] o dono confirma a escolha.
- [ ] T2 PoC do agente de pull em uma VM: baixar pacote assinado de um espelho HTTP, verificar, simular, aplicar um papel de exemplo (dconf + regras de dispositivo), relatar. Resultado: CA6 verde.
- [ ] T3 Medir o pico de RAM e o tempo do agente de pull em máquina real de 2 GB com `ansible-core` em modo local. Resultado: valor registrado (CA17). Se for alto, avaliar motor menor. [humano] fornecer a máquina de 2 GB.
- [ ] T4 PoC de assinatura: cadeia chave da Fundação → chave do tenant → pacote, com recusa de pacote de outro tenant, adulterado e expirado. Resultado: CA5 verde.
- [ ] T5 PoC da pipeline portável: os mesmos scripts rodando no GitHub Actions e num Forgejo local, com o pacote idêntico e o teste de migração por `--mirror`. Resultado: CA11 verde.
- [ ] T6 PoC mínima dos módulos OpenTofu: do `tenant.yaml` de teste saem uma VM libvirt, uma zona DNS e um realm Keycloak, e `destroy` limpa. Resultado: CA12 (parte inicial) verde.

## Fase 1: esquema e repositório-modelo

- [ ] T7 Publicar o esquema `beta.tenant/v1` com 3 tenants válidos (P, M, G) e 5 inválidos, com mensagens em português e campos `descricao`, `impacto` e `risco`. Resultado: CA1 verde.
- [ ] T8 Repositório-modelo do tenant com a árvore do plano, `CODEOWNERS`, scripts e workflows. Resultado: `validar.sh` e `renderizar.sh` rodam sobre os exemplos.
- [ ] T9 Renderizadores: política gerenciada do Chromium, travas do dconf, regras de dispositivos, JSON do realm e `tfvars`. Resultado: CA4 verde (mesma entrada, mesmos bytes).
- [ ] T10 Camadas, padrões e travas, mais o validador de exceções com vencimento. Resultado: CA2 e CA3 verdes.
- [ ] T11 `nucleo.lock` e bot que abre PR de atualização do núcleo por canal. Resultado: PR de teste aberto e aprovado.
- [ ] T12 [humano] Aprovar a lista do que fica na imagem e do que fica no pacote, e a lista de campos livres e campos travados. Resultado: lista aprovada registrada na issue #43.

## Fase 2: entrega, canais e rollback

- [ ] T13 Empacotar e assinar (`empacotar.sh`, `assinar.sh`, `publicar.sh`), com manifesto e SBOM. Resultado: pacote publicado num espelho HTTP de teste.
- [ ] T14 Agente de pull completo: ciclo de 7 passos, classes `impedir`, `reverter` e `alertar`, volta automática e guarda dos últimos N pacotes. Resultado: CA6 e CA7 verdes.
- [ ] T15 Canais `dev`, `piloto` e `estavel`, ondas e pausa automática, e promoção por ponteiro. Resultado: CA8 verde (hash igual, rollback medido).
- [ ] T16 Relato de deriva (agente e osquery) e `tofu plan` agendado, chegando ao painel UEM ou a uma issue. Resultado: deriva detectada em teste. Integra com `gestao/beta-control-uem`.
- [ ] T17 Procedimento de revogação testado com máquina offline e lista de versões proibidas. Resultado: roteiro e tempo medidos.
- [ ] T18 Documentar o que o rollback não desfaz (dados, diretório, infraestrutura). Resultado: documento revisado.

## Fase 3: segredos, revisão e auditoria

- [ ] T19 Segredos com SOPS e age no repositório de teste, decifrados só no runner, e varredura de segredo no pacote. Resultado: CA9 verde.
- [ ] T20 [humano] Cerimônia de geração das chaves da Fundação e do primeiro tenant, com guarda dupla e plano de rotação. Resultado: chaves geradas, cópias guardadas, ata registrada. Compra opcional de token de hardware barato, se o dono aprovar.
- [ ] T21 [humano] Configurar proteção de branch (commit assinado, checks, dois aprovadores em trava) no repositório de teste e no primeiro tenant. Resultado: CA10 verde.
- [ ] T22 Log imutável fora do Git para os eventos relevantes e a consulta "dado o hash, listar PR, revisores, promoção e máquinas". Resultado: CA13 verde. Formato e retenção alinhados com `gestao/inventario-auditoria-lgpd`.

## Fase 4: módulos OpenTofu da 1.0

- [ ] T23 Módulos `identidade` (variantes `ucs` e `samba-ad`, conforme a PoC de `identidade/servidor-de-identidade`) e `rede-dns`. Resultado: `apply` e `destroy` limpos em libvirt.
- [ ] T24 Módulos `aplicacao` (Dokploy, API por HTTP se faltar provider), `backup`, `uem` e `cloudflare` (somente Workers e Access). Resultado: `apply` e `destroy` limpos em libvirt, e módulo `cloudflare` recusa recurso fora de Workers e Access.
- [ ] T25 Módulos `legado-ad`, `legado-ldap` e `legado-web` para adotar o que o órgão já tem (import). Resultado: um legado simulado adotado sem recriar recursos.
- [ ] T26 Pipeline: `plan` no PR, `apply` aprovado, state remoto cifrado por tenant, `plan` agendado. Resultado: CA12 verde. [humano] decidir quem tem direito de `apply` por tenant e onde roda o runner.
- [ ] T27 Descomissionar tenant com segurança (destroy, retenção de dados). Resultado: roteiro testado, alinhado com a retenção de `gestao/inventario-auditoria-lgpd`.
- [ ] T28 Marcar a tag 1.0 dos módulos junto da edição servidor. Resultado: módulos versionados e fixados nos 3 tenants de exemplo.

## Fase 5: painel

- [ ] T29 Formulário de issue gerado do esquema e bot que abre o PR com commit assinado e `Requested-By`. Resultado: CA14 verde. [humano] o dono confirma a regra de autoria do commit do bot.
- [ ] T30 Tradução do plano e do diff para português, e teste com duas pessoas não técnicas. Resultado: CA15 verde. [humano] reunir as duas pessoas.
- [ ] T31 Teste de segurança do bot e do painel: usuário de uma secretaria, campo travado, merge pelo bot. Resultado: todos falham como esperado (CA14).
- [ ] T32 Teste do modo degradado: painel fora do ar e Git fora do ar. Resultado: CA16 verde.
- [ ] T33 Piloto com 1 a 3 órgãos. Resultado: lista dos cartões que importam e decisão sobre construir um painel próprio. [humano] escolher os órgãos e acompanhar.
- [ ] T34 [humano] O dono decide: linguagem do esquema, forma do pacote, política de custódia e quem aprova o quê. Resultado: decisões como comentário "Decisão do dono" em #43 a #46 e ADRs correspondentes.
