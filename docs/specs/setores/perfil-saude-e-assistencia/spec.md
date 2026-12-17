# Spec setores/perfil-saude-e-assistencia — Perfis de uso para UBS, UPA, CRAS e CREAS

## 1. Contexto
A issue #32 trata de saúde (UBS, UPA) e assistência social (CRAS, CREAS), onde a continuidade e os dados sensíveis (LGPD, Art. 11) pesam mais. O PEC do e-SUS APS é multiplataforma, tem instalação documentada em Linux e está em mais de 4 mil municípios. Profissionais assinam receitas e laudos com certificado A3. A issue #32 **não tem comentário "Decisão do dono"**. As sugestões dela ficam como premissas. Em #8, a proposta antiga dizia "ArtCraft: nenhum no perfil até haver homologação de assinatura e impressão". Isso foi superado pela decisão de escritório só ArtCraft (#58), e o risco passa a ser tratado por regra operacional.

## 2. Objetivo
Definir **dois perfis de uso**, saúde e assistência social, escolhidos no instalador, com apps, políticas de acesso e plano de continuidade. A entrada no piloto é só depois do piloto em escola, cultura ou administrativo (premissa).

## 3. Requisitos
- **R1.** Saúde e assistência social são **perfis separados** de uso. No catálogo de `config/nucleo/perfis.yaml` correspondem aos perfis `saude` (módulos `troca-rapida-usuario`, `impressora-etiqueta`, `leitor-codigo-barras`, `token-icp`, `dados-sensiveis`) e `assistencia-social`. Os **papéis** de estação (R2 e R3) são variações de configuração dentro de cada perfil, não perfis do catálogo. Os outros perfis da família saúde (`hospital-assistencial`, `hospital-imagem`, `laboratorio-clinico`, `farmacia-almoxarifado`, `regulacao-samu`) ficam fora desta spec. Ambos são configuração do instalador. O contrato do perfil pertence a `estacao/instalador-e-provisionamento`.
- **R2.** O perfil Saúde tem três papéis de estação: recepção (quiosque), consultório (prontuário e receita com A3) e sala de vacina.
- **R3.** O perfil Assistência tem o papel de atendimento no equipamento e o de campo (notebook ou tablet itinerante).
- **R4.** Os sistemas de saúde e assistência priorizados (e-SUS APS PEC, CDS, e-SUS Notifica, SISAB, CNES, regulação, SIA e SIH, farmácia, CadÚnico e SUAS) têm lista com requisito de navegador, Java e certificado, e com status de compatibilidade. Isso segue a matriz de `aplicativos/compatibilidade-windows`.
- **R5.** O acesso a sistemas é pelo Chromium gerenciado. Videochamada é por navegador (Jitsi Meet, homologado). Imagem médica DICOM usa Weasis, **a validar**.
- **R6.** A assinatura de receita, laudo e atestado usa a pilha de `aplicativos/certificados-e-assinatura`. Antes de o PdfCraft assinar com PKCS#11, vale a regra operacional (Assinador Serpro ou gov.br).
- **R7.** O escritório é ArtCraft, sem LibreOffice. Impressão de receita, etiqueta e cartão usa CUPS, com a lista de impressoras validada em lote antes do piloto.
- **R8.** LGPD: perfis de acesso por função, trilha de auditoria, bloqueio de mídia removível, sem dado local persistente na estação. A trilha segue `gestao/inventario-auditoria-lgpd`.
- **R9.** Continuidade: atualização com rollback automático, estação reserva e **procedimento de contingência em papel**. A atualização não ocorre durante o horário de atendimento.
- **R10.** Estações e servidores de saúde exigem nobreak. O requisito é de hardware homologado.
- **R11.** Cada unidade tem função offline definida para o prontuário local (e-SUS PEC no servidor da unidade), com fila de envio quando o link volta. O modelo de cache por unidade é o de `setores/perfil-escola` e é reaproveitado.
- **R12.** Nenhum app que envie dado a terceiros é instalado sem aprovação da TI do órgão.
- **R13.** O servidor do PEC do município não faz parte desta spec. O que se entrega é imagem e documentação, como proposta.

## 4. Critérios de aceite
- **CA1 (R1, R2, R3):** o instalador oferece os perfis Saúde (3 papéis) e Assistência (2 papéis), e cada instalação limpa entrega o conjunto esperado.
- **CA2 (R4):** a lista tem os sistemas priorizados do município-piloto, cada um com requisito e status (nativo, navegador, Java, Wine, convivência em máquina Windows, não suportado). Um sistema sem teste fica como "não suportado".
- **CA3 (R5):** o PEC abre no Chromium da estação de consultório e Jitsi Meet faz uma chamada de teste. Weasis tem resultado de PoC (abre um estudo DICOM de teste) ou é descartado.
- **CA4 (R6):** uma receita de teste é assinada com A3 pelo caminho operacional vigente e validada no Verificador do ITI.
- **CA5 (R7):** a impressão de receita e etiqueta funciona em pelo menos 90% das impressoras da lista de homologação do piloto.
- **CA6 (R8):** o log de auditoria registra o acesso por função, a mídia removível é bloqueada, e a estação não guarda dado de paciente após o logout (teste).
- **CA7 (R9):** o rollback restaura a estação em menos de 15 minutos num teste de falha, e a estação reserva assume em menos de 30 minutos (valores de partida, a confirmar na unidade piloto). O procedimento em papel está escrito e foi revisado por pessoa.
- **CA8 (R10):** a lista de hardware homologado do perfil exige nobreak.
- **CA9 (R11):** com o link cortado, o registro local continua e a fila de envio termina sem perda quando o link volta.
- **CA10 (R12):** a lista de apps do perfil não contém app com envio externo sem aprovação registrada.

## 5. Fora de escopo
- Operar o servidor do e-SUS PEC como serviço (`produto/operacao-gerenciada` pode tratar depois).
- Prontuário próprio ou sistema clínico novo.
- Certificar como dispositivo médico.
- Biometria e leitura de cartão SUS (a issue remete a outro item, a tratar em `hardware/hardware-e-obsolescencia`).
- Quem é parceiro institucional (COSEMS, CONASEMS, universidades). É decisão de pessoa.

## 6. Dependências
- ADRs: `docs/adr/estacao/instalador-pergunta-o-uso.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/imutavel-preferido.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/custo-zero-de-licenca.md`.
- Specs: `estacao/instalador-e-provisionamento` (dona do contrato de perfil), `estacao/politicas-da-estacao`, `estacao/travas-shadow-ti`, `aplicativos/certificados-e-assinatura`, `aplicativos/compatibilidade-windows`, `aplicativos/beta-apps-artcraft`, `gestao/inventario-auditoria-lgpd`, `gestao/beta-control-uem`, `setores/perfil-escola` (cache e operação offline), `hardware/hardware-e-obsolescencia`, `identidade/servidor-de-identidade`.

## 7. Perguntas em aberto
- **Entrar em saúde já no piloto** (#32, P1). Sugestão: só depois do piloto em escola, cultura ou administrativo. Sem decisão registrada.
- **Operar o servidor do e-SUS PEC** (#32, P2). Sugestão: primeiro só imagem e documentação.
- **Assistência separada de saúde** (#32, P3). Sugestão: perfis distintos, adotada aqui como premissa.
- **Requisitos reais dos sistemas SUAS e CadÚnico:** não pesquisados (#32).
- **Nobreak obrigatório** em estações de saúde (#30, P3). Sugestão: exigir para servidores e estações de saúde.
- **Weasis e Jitsi:** vêm da proposta de #8 e não foram testados.
- **Impressoras de receita e etiqueta, biometria:** dependem de levantamento de campo.
