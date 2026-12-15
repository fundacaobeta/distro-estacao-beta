# Plano — setores/perfil-saude-e-assistencia

## 1. Arquitetura
- **Dois perfis de uso**, configuração escolhida no instalador (`docs/adr/estacao/instalador-pergunta-o-uso.md`). O formato pertence a `estacao/instalador-e-provisionamento`. Este plano só dá o conteúdo e as políticas.
- **Estação de saúde:** navegador gerenciado (Chromium) como cliente de PEC e demais sistemas web, assinatura por `aplicativos/certificados-e-assinatura`, escritório ArtCraft, CUPS, e Jitsi Meet por navegador. DICOM por Weasis, se a PoC aprovar.
- **Estação de assistência:** o mesmo núcleo, com variante de campo (notebook ou tablet, offline e fila de envio).
- **Papéis:** recepção (quiosque, sem escritório), consultório e sala de vacina. Na assistência: atendimento e campo.
- **Dados:** sem dado local persistente. Mídia removível bloqueada. A auditoria segue `gestao/inventario-auditoria-lgpd`.
- **Continuidade:** imagem atômica com rollback, estação reserva pré-provisionada, janela de atualização fora do atendimento, procedimento de contingência em papel.
- **Offline:** o e-SUS PEC roda num servidor da unidade (imagem e documentação), e a estação usa o cache local da unidade de `setores/perfil-escola`.
- **Sistemas sem caminho nativo:** degraus de `aplicativos/compatibilidade-windows` (nativo, web, Wine). O que não roda fica na máquina Windows em convivência, gerenciada pelo BETA Control. A Beta não usa Windows remoto nem VM.

## 2. Componentes escolhidos e licenças
| Componente | Função | Licença | Observação |
|---|---|---|---|
| Chromium | Acesso ao PEC e sistemas web | BSD-3-Clause | Padrão |
| e-SUS APS PEC | Prontuário (servidor da unidade) | Software do Ministério da Saúde (licença a conferir) | Roda em Linux |
| WordCraft, GridCraft, DeckCraft, PdfCraft | Escritório | MIT ou Apache-2.0 | Alfa. Regras de `aplicativos/beta-apps-artcraft` |
| pcscd, OpenSC, Assinador Serpro | Assinatura A3 | BSD, LGPL-2.1, licença a verificar | De `aplicativos/certificados-e-assinatura` |
| CUPS | Impressão | Apache-2.0 com exceção | Lista de impressoras de receita e etiqueta |
| Weasis | DICOM | EPL-2.0 ou Apache-2.0 (a conferir) | A validar na PoC. Só Java no cliente, se necessário |
| Jitsi Meet (pelo navegador) | Teleatendimento | Apache-2.0 | Sem instalação local |
| Mecanismo de cache da unidade | Operação offline | A escolher (ver `setores/perfil-escola`) | Reaproveitado |
| Nobreak | Energia | Hardware | Requisito do hardware homologado |

## 3. Contratos
- **Perfis Saúde e Assistência:** lista de `id` do catálogo, políticas por papel e requisitos de hardware. O formato é de `estacao/instalador-e-provisionamento`.
- **Matriz de sistemas de saúde e assistência:** formato da `compat-db` e da matriz de portais, de `aplicativos/compatibilidade-windows`.
- **Auditoria:** eventos de acesso por função, no contrato de `gestao/inventario-auditoria-lgpd`.
- **Regra operacional de assinatura:** a de `aplicativos/certificados-e-assinatura`.
- **Procedimento de contingência:** documento por unidade, em papel e digital, versionado.

## 4. Decisões
- ADRs: `docs/adr/estacao/instalador-pergunta-o-uso.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/imutavel-preferido.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`.
- **Escolhas locais (premissas até o dono decidir):**
  1. Saúde entra depois do primeiro piloto em escola, cultura ou administrativo (sugestão de #32).
  2. Assistência é perfil distinto (sugestão de #32).
  3. A Beta entrega só imagem e documentação do servidor do PEC (sugestão de #32).
  4. Nobreak obrigatório para servidores e estações de saúde (sugestão de #30).
  5. O perfil não leva app novo sem necessidade comprovada na unidade. A equipe mínima não suporta um catálogo clínico grande.
  6. Em vez de excluir o escritório do perfil por falta de assinatura (proposta antiga de #8), o escritório fica e a assinatura segue a regra operacional.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Parada de UBS ou UPA em atualização | Janela fora do atendimento, rollback, estação reserva, papel como contingência |
| Dado sensível em estação | Sem dado local, mídia bloqueada, auditoria por função |
| Assinatura A3 depende de upstream (PdfCraft) | Assinador Serpro e gov.br como regra operacional |
| Apps ArtCraft em alfa para laudos e receitas | Receita e laudo vêm do sistema clínico (PEC) e não do editor, e documento crítico segue a regra operacional |
| Impressoras de receita e etiqueta sem driver | Lista de homologação e teste em lote |
| Sistemas de terceiros só em Windows | Degraus de `aplicativos/compatibilidade-windows` |
| Link ruim em UBS rural | Cache local e fila de envio |
| Falta de requisitos de SUAS e CadÚnico | Levantamento de campo [humano] antes de prometer |
| Piloto de saúde antes de o processo estar maduro | Só depois do piloto inicial |

## 6. Estratégia de teste
- **Instalação limpa:** conjunto de pacotes por papel, ausência de LibreOffice.
- **Sistemas:** PEC e sistemas do município-piloto em Chromium, com A3, e status na matriz.
- **Assinatura:** receita de teste pela regra operacional e validação no ITI.
- **Impressão:** lote de impressoras de receita e etiqueta.
- **Continuidade:** simulação de falha com rollback e troca por estação reserva, com tempos medidos, e exercício de contingência em papel [humano].
- **Offline:** corte de link com fila de envio e verificação de que não há perda nem duplicidade.
- **LGPD:** teste de bloqueio de mídia, ausência de dado local após logout e leitura da trilha de auditoria.
- **Piloto:** uma unidade, depois do piloto inicial [humano].
