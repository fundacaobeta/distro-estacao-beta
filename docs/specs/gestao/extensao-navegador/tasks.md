# Tarefas — gestao/extensao-navegador

## Fase 0: prova de conceito e medição

- [ ] T1 Conferir, na fonte primária, a licença da PSL e das ferramentas de empacotamento. Resultado: lista de licenças e texto da PSL em `alicerce/extensao-navegador/licencas/`.
- [ ] T2 Prova de conceito: extensão MV3 enviando `saas.uso` ao host falso em Chromium e Firefox ESR em contêiner. Resultado: CA1 com host falso.
- [ ] T3 Medir o custo da extensão no navegador (RAM do service worker e do content script) com 3 sites de governo abertos. Resultado: número publicado em `lab/resultados/`, comparado com os 665 MiB do Chromium da #60.
- [ ] T4 Decidir o escopo de coleta (#61 pergunta 1). Resultado: comentário "Decisão do dono" na #61 `[humano]`.

## Fase 1: coleta mínima e privacidade

- [ ] T5 Reduzir o host ao eTLD+1 com a PSL local e descartar a URL. Resultado: CA3 passa com as URLs hostis.
- [ ] T6 Implementar o teste de privacidade, validando o evento final contra o esquema do agente. Resultado: evento com campo proibido faz o teste falhar.
- [ ] T7 Detectar login por método (`senha`, `oauth`, `sso`, `desconhecido`) sem ler valores. Resultado: CA4 com páginas de teste.
- [ ] T8 Agregar por eTLD+1 e por janela de 15 minutos, com persistência da janela e limite de 256 eventos. Resultado: CA5.
- [ ] T9 Respeitar `ColetaSaas` e a janela privada. Resultado: CA8 e CA11.

## Fase 2: política, instalação e catálogo

- [ ] T10 Testar a instalação forçada em Chromium (Linux), Edge e Chrome (Windows) e Firefox ESR. Resultado: CA2, com a lacuna do Chrome fora da loja registrada `[humano]` (máquina Windows).
- [ ] T11 Gerar a política `ExtensionInstallForcelist` e `3rdparty` pelo gerador de `estacao/navegador-gerenciado`. Resultado: arquivo disjunto das demais políticas, sem política repetida.
- [ ] T12 Receber o catálogo do agente e da política, com precedência da política. Resultado: CA7.
- [ ] T13 Aviso opcional não bloqueante para serviço fora do catálogo. Resultado: CA7.
- [ ] T14 Gerar o par de chaves de assinatura da extensão e guardar a privada fora do repositório. Resultado: ID estável e pacote assinado `[humano]` (guarda da chave).
- [ ] T15 Assinar o XPI na Mozilla (canal não listado). Resultado: XPI instalável por política no Firefox ESR `[humano]` (conta Mozilla).

## Fase 3: transparência e LGPD

- [ ] T16 Popup com texto de transparência, estado e contato do encarregado, lidos da política do tenant. Resultado: CA9.
- [ ] T17 Redigir o RIPD da extensão: finalidade, base legal, riscos, medidas. Resultado: documento aprovado pelo encarregado e pelo jurídico `[humano]`.
- [ ] T18 Definir, por tenant, quem acessa os eventos `saas.*` e a retenção. Resultado: decisão registrada `[humano]` (controlador).
- [ ] T19 Comunicar os servidores e, se o controlador decidir, os representantes. Resultado: aviso entregue antes da primeira onda `[humano]`.
- [ ] T20 Travar `ColetaSaas` até o RIPD estar referenciado no repositório do tenant. Resultado: CA10.

## Fase 4: qualidade e entrega

- [ ] T21 CI que rejeita `eval`, `new Function`, `import()` remoto e permissão sem justificativa. Resultado: CA12 e CA13.
- [ ] T22 Teste de integração com o agente real (Chromium e Firefox em contêiner), em conjunto com `gestao/agente-beta`. Resultado: CA1 com agente real e CA6 (zero tráfego próprio).
- [ ] T23 Reduzir `host_permissions` e o escopo do content script ao mínimo viável, se a medição permitir. Resultado: relatório com a permissão removida ou a justificativa de mantê-la.
- [ ] T24 Revisão de segurança e de privacidade da extensão. Resultado: relatório sem achado crítico aberto `[humano]`.
- [ ] T25 Piloto com uma secretaria de Betim, em onda sorteada, com a coleta ligada só após T17 a T19. Resultado: relatório de serviços fora do catálogo, falsos positivos e queixas `[humano]`.
