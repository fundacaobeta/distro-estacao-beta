# Tarefas — aplicativos/compatibilidade-windows

Legenda: `[humano]` exige pessoa (aprovação, campo, jurídico, compra, hardware físico).

## Fase 0: levantamento e prova de conceito
- [ ] T1 Levantar os sistemas dos fornecedores IPM, Betha, Fiorilli, Governa e Elotech: categoria (web puro, web com Java ou ActiveX, cliente Windows). Resultado: lista com pelo menos 10 sistemas e portais. Campo e entrevista com o órgão: [humano].
- [ ] T2 Montar 3 máquinas de teste (4 GB, 8 GB, nova). Resultado: laboratório pronto. [humano]
- [ ] T3 PoC do Wine 11 e do 12 (quando estável) com os 10 aplicativos, um prefixo por aplicativo. Resultado: tabela de resultado por aplicativo e máquina.
- [ ] T4 PoC do ReactOS (versão atual, alfa) em KVM de laboratório, sem rede, com os mesmos 10. Resultado: tabela, e issues reproduzíveis para o projeto ReactOS (publicação com aprovação do dono [humano]).
- [ ] T5 Levantar as máquinas Windows que não serão migradas no piloto (inventário e função) e confirmar que o BETA Control as gerencia. Resultado: lista de máquinas em convivência com dono e motivo. Campo: [humano].
- [ ] T6 Testar 3 modelos de token (nativo e Wine). Resultado: tabela entregue a `aplicativos/certificados-e-assinatura`. Tokens físicos: [humano].
- [ ] T7 Prototipar a política `WebAppInstallForceList` do Chromium com 3 web apps em Plasma e Xfce. Resultado: atalhos no menu e janela própria.
- [ ] T8 Verificar se o `.exe` de instalador do Office e os `.exe` do ArtCraft levam ao fluxo "app ArtCraft" no Exec Guard adaptado. Resultado: teste manual registrado.

## Fase 1: contratos e base
- [ ] T9 Escrever o esquema da `compat-db` e o validador. Resultado: esquema versionado e CI que valida os registros.
- [ ] T10 Escrever os critérios de entrada e saída de cada degrau e o ADR da escada em `docs/adr/aplicativos/compatibilidade-windows-wine.md` com o outro agente. Resultado: texto coerente com a ADR existente.
- [ ] T11 Aprovar a escada de cinco degraus, o papel do ReactOS (laboratório alfa) e a regra "sem Windows remoto nem VM". [humano]
- [ ] T12 Parecer jurídico sobre reuso do Exec Guard (GPL-3.0+) e sobre binários Microsoft redistribuíveis (fontes, runtimes no winetricks). [humano]
- [ ] T13 Definir com `gestao/beta-control-uem` o que a Beta promete sobre as máquinas Windows em convivência (inventário, política, atualização) e o prazo de saída. Resultado: texto aprovado. [humano]

## Fase 2: implementação mínima
- [ ] T14 Registrar os 10 aplicativos da Fase 0 na `compat-db` com evidência. Resultado: 10 registros válidos.
- [ ] T15 Pipeline de Wine próprio, com versão fixada e receita por aplicativo. Resultado: pacote ou camada assinada.
- [ ] T16 Adaptar o Exec Guard para consultar a `compat-db` e bloquear `.exe` sem registro. Resultado: bloqueio e pedido de homologação em teste.
- [ ] T17 Empacotar e assinar a `compat-db`, com espelho por órgão. Resultado: pacote verificado na estação.
- [ ] T18 Gerar a matriz pública a partir da `compat-db`. Resultado: página ou arquivo publicado com data e evidência.
- [ ] T19 Política do Chromium para M365 e Google por órgão, entregue pelo BETA Control. Resultado: opção ligada ou desligada por perfil. A decisão de padrão fica com o dono. [humano]

## Fase 3: portais, macros e acervo
- [ ] T20 Matriz de portais do piloto (SICONFI, SIAFIC, e-Social, Educacenso e o TCE do estado do piloto), por navegador, certificado e Java. Resultado: tabela com status. Teste com certificado real: [humano].
- [ ] T21 Escrever o roteiro de teste antes de cada prazo crítico. Resultado: checklist executado uma vez antes de um prazo real.
- [ ] T22 Inventariar macros VBA do piloto e decidir uma a uma (converter, manter na máquina Windows em convivência, descartar). Resultado: planilha de decisões. Validação com o órgão: [humano].
- [ ] T23 Validar os modelos oficiais do piloto nos apps ArtCraft e em Word e Excel. Resultado: lista de modelos aprovados e de falhas, com issue upstream quando houver.
- [ ] T24 Definir a rota de conversão do acervo .doc e .xls sem LibreOffice na distro (WordCraft e GridCraft leem DOC e XLS). Resultado: procedimento e limite de perda documentados.
- [ ] T25 Sistemas Java do piloto com OpenWebStart ou IcedTea-Web. Resultado: caminho por sistema.
- [ ] T26 Plano para sistemas que dependem do modo IE até 2029. Resultado: lista e prazo por sistema.

## Fase 4: operação
- [ ] T27 Pedir proposta à CodeWeavers sobre suporte para órgão público. [humano]
- [ ] T28 Acompanhar o roadmap e o rastreador do ReactOS a cada versão e registrar o que mudou para a matriz. Resultado: nota por versão. Contato e apoio financeiro ao projeto, se houver: [humano].
- [ ] T29 Aprovar a política de contribuição à matriz e o processo de assinatura pela Fundação. [humano]
- [ ] T30 Telemetria opt-in de compatibilidade, após a spec de LGPD. Resultado: falhas voltam à matriz sem dado pessoal.
- [ ] T31 Revalidação periódica: toda versão nova do Wine ou do aplicativo reabre o teste dos registros afetados. Resultado: CI que sinaliza validade vencida.
