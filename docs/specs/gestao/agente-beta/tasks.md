# Tarefas — gestao/agente-beta

## Fase 0: prova de conceito e medição

- [ ] T1 Conferir, na fonte primária, a licença de cada dependência e configurar `cargo deny`. Resultado: lista de licenças no repositório e CI falhando em licença fora da lista.
- [ ] T2 Medir PSS e CPU do agente em Linux (contêiner e VM de 2 GB): 30 minutos em repouso e um ciclo de inventário. Resultado: números em `lab/resultados/` e comparação com osquery (20 MB) e Wazuh (26 MB) da #55.
- [ ] T3 Decidir, com a medição de T2, se o agente substitui o osquery (#61 pergunta 3). Resultado: comentário "Decisão do dono" na #61 `[humano]`.
- [ ] T4 Medir o agente em VM Windows 10/11 e em macOS. Resultado: PSS e CPU nos dois sistemas `[humano]` (acesso a máquina Windows e Mac).
- [ ] T5 Confirmar o custo e o fornecedor da assinatura de código do Windows. Resultado: valor e decisão registrados na #61 `[humano]`.

## Fase 1: contrato e núcleo

- [ ] T6 Publicar o esquema `beta.telemetria/v1` e exemplos válidos e inválidos. Resultado: CA1 passa no CI.
- [ ] T7 Implementar o teste de privacidade com a lista de campos proibidos. Resultado: evento com `url`, `titulo`, `email`, `usuario`, hostname ou serial é rejeitado.
- [ ] T8 Implementar o host `br.beta.agente` (4 bytes + JSON) com as operações `eventos` e `config` e os limites de 256 eventos e 1 MiB. Resultado: CA3 com host falso.
- [ ] T9 Implementar a fila durável com limite e ordem de descarte. Resultado: CA5 (10.000 eventos, `kill -9`, sem duplicata).
- [ ] T10 Implementar o envio com mTLS, gzip e backoff. Resultado: CA4 contra o receptor de teste.
- [ ] T11 Implementar os coletores de hardware, software, saúde e conformidade em Linux. Resultado: CA2 em Linux.

## Fase 2: três sistemas

- [ ] T12 Coletores e serviço para Windows 10/11 (serviço do Windows, registro, WMI mínimo). Resultado: CA2 e CA7 no Windows.
- [ ] T13 Coletores e serviço para macOS (launchd). Resultado: CA2 e CA7 no macOS.
- [ ] T14 CI com matriz Linux, Windows e macOS. Resultado: unidade e `inventario.hardware` válido nos três.
- [ ] T15 Teste com Chromium real (contêiner) trocando `config` e `eventos`, em conjunto com `gestao/extensao-navegador`. Resultado: CA3 com navegador real.
- [ ] T16 Registrar o manifesto de mensagens nativas por sistema e por navegador (Chromium, Chrome, Edge). Resultado: extensão encontra o host em cada combinação, ou a lacuna fica documentada.

## Fase 3: atualização, segurança e empacotamento

- [ ] T17 Implementar o manifesto de atualização assinado, os canais, o rollback e o anti-rebaixamento. Resultado: CA8.
- [ ] T18 Implementar a lista fechada de comandos assinados. Resultado: CA10 nos testes automáticos.
- [ ] T19 Fuzz do parser de mensagens nativas e do de comandos. Resultado: 1 hora de fuzz sem falha.
- [ ] T20 Revisão de segurança independente do agente. Resultado: relatório sem achado crítico aberto `[humano]`.
- [ ] T21 Gerar deb e rpm assinados e conferir `dpkg`/`rpm -K`. Resultado: CA9 em Linux.
- [ ] T22 Gerar MSI e assinar com certificado. Resultado: `signtool verify` passa `[humano]` (certificado).
- [ ] T23 Gerar pkg, assinar com Developer ID e notarizar. Resultado: `spctl` e `stapler validate` passam `[humano]` (conta Apple Developer).
- [ ] T24 Gerar SBOM por release. Resultado: SBOM publicado junto do artefato.

## Fase 4: integração e piloto

- [ ] T25 Aplicar `MemoryMax` e `CPUQuota` e rodar com o Wazuh em estação de 2 GB. Resultado: CA11 (soma abaixo de 100 MB).
- [ ] T26 Ler catálogo, canal e limites do repositório do tenant e publicar a lista de campos coletados. Resultado: CA12.
- [ ] T27 Integrar com o BETA Control (ingestão de `/v1/eventos`, autoridade certificadora do tenant). Resultado: evento do agente aparece no painel do tenant de exemplo.
- [ ] T28 Redigir, com o encarregado, o texto de transparência e a base legal da telemetria (R15). Resultado: documento aprovado `[humano]` (jurídico e encarregado).
- [ ] T29 Piloto em uma secretaria de Betim, com onda sorteada por perfil de hardware. Resultado: relatório de RAM, CPU, falhas de envio e rollbacks `[humano]` (acesso físico e aprovação).
- [x] T30 Acrescentar o tipo `evento_trava` ao `beta.telemetria/v1` (esquema, tipos Rust e testes), sem quebrar os tipos existentes. Resultado: `make test-alicerce` e `make test-config` verdes.
- [ ] T31 Implementar o coletor que lê o journal e o `audit.log` e emite `evento_trava`, junto da medição T3 de `estacao/travas-shadow-ti`. Resultado: CA8 de `estacao/travas-shadow-ti` com evento no coletor de teste.
