# Plano — aplicativos/beta-apps-artcraft

## 1. Arquitetura
- **Fonte dos apps:** releases oficiais do ArtCraft (`storytold/*`). A Beta não faz fork. O pipeline de `seguranca/cadeia-de-software-segura` verifica, empacota e assina o release (`.deb` e imagem OCI para a base imutável) com versão fixada.
- **Distribuição:** repositório próprio da Beta. O BETA Control (`gestao/beta-control-uem`) instala e fixa versões. Nada se atualiza sozinho (`docs/adr/estacao/nenhuma-instalacao-sem-ti.md`).
- **Perfil e catálogo:** o catálogo é um arquivo versionado (função, app, nível por perfil). O perfil por uso é **configuração escolhida no instalador**. O contrato do perfil é de `estacao/instalador-e-provisionamento`, e este plano só fornece o conteúdo (lista de pacotes por perfil).
- **Fontes:** pacote `beta-fontes-metricas` (meta-pacote) com Carlito, Caladea, Liberation 2.x e Croscore. O WordCraft usa as fontes do sistema (medido em #60), e a instalação delas na imagem é obrigatória.
- **Associações de arquivo:** `mimeapps.list` de sistema, mais `.desktop` próprio se o `.deb` do ArtCraft não declarar o tipo.
- **Laboratório:** mede os critérios A a M, usando o LibreOffice **só como régua** em contêiner do laboratório. O resultado entra como relatório, e o gabarito vira issue upstream sem números nem capturas dele (sala limpa).
- **Laço com o upstream:** medição, issue reproduzível, PR ou comentário no upstream, acompanhamento. Os critérios abertos ordenam a fila.

## 2. Componentes escolhidos e licenças
| Componente | Função | Licença | Observação |
|---|---|---|---|
| WordCraft, GridCraft, DeckCraft, PdfCraft | Texto, planilha, apresentação, PDF | MIT ou Apache-2.0 (permissiva, conforme #52) | Alfa. A marca do ArtCraft é restrita (critério K) |
| Demais apps Crafting Apps (PhotoCraft, VectorCraft etc.) | Arte e craft, nível Experimental | MIT ou Apache-2.0 | Só nos perfis Arte e Craft |
| Carlito, Caladea, Liberation 2.x, Croscore | Fontes métricas (Calibri, Cambria, Arial, Times, Courier) | OFL-1.1 (Caladea também Apache-2.0 no Debian) | Redistribuição com aviso e licença |
| Taquoma, Springald (do Zorin) | Substitutas de Tahoma e Trebuchet | OFL-1.1 (declarada, conferir) | Alternativa ao Tahoma do Wine |
| Krita, GIMP, Inkscape, Kdenlive, Blender, Audacity, Scribus, darktable e outros | Perfis Arte e Craft (padrão ou homologado) | GPL ou equivalentes livres | Conferir cada licença na entrada do catálogo, critério 1 de #8 |
| LibreOffice | Régua de laboratório | MPL-2.0 | Só no laboratório, fora de qualquer imagem |

Nota: as tabelas de #8 que citavam LibreOffice e Okular como padrão (Escola, Saúde, Administrativo) estão revogadas. Nesses perfis, texto, planilha, apresentação e PDF vêm do ArtCraft. O navegador gerenciado também abre PDF. A edição Escolar (decisão nova do dono) e o filtro de DNS dela são de `setores/perfil-escola`.

## 3. Contratos
- **Catálogo:** `catalogo/apps.yaml` com campos `id`, `funcao`, `pacote`, `versao_fixada`, `licenca`, `niveis` (mapa perfil → E, H ou P), `criterios` (mapa A–M → medida e data) e `upstream` (URL das issues). O repositório dono é o desta distro, em local a definir na spec `estacao/base-e-build`.
- **Perfil:** a spec `estacao/instalador-e-provisionamento` é dona do formato. Este plano só referencia: cada perfil de uso lista os `id` do catálogo.
- **Relatório de critério:** um arquivo por rodada de teste, com método, corpus (URL e sha256), versão do app, resultado e limites. O corpus do PNCP é referenciado por URL e sha256, sem copiar arquivo.
- **Regra operacional de documento oficial:** `docs/operacao/documento-oficial.md` (a criar nesta spec). Lista caso, alternativa autorizada e registro de exceção.

## 4. Decisões
- ADRs: `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/produto/contribuicao-upstream-artcraft.md`, `docs/adr/estacao/fontes-metricas-livres.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`.
- **Escolhas locais:**
  1. Os níveis E, H e P ficam, mas passam a medir **prontidão** do app. Os quatro apps de escritório vão na imagem desde o piloto, pois não há outra suíte. O que a prontidão controla é a regra operacional: documento oficial crítico só sai quando os critérios correspondentes estão atendidos ou há exceção registrada.
  2. Os critérios de promoção viram fila de contribuição. A ordem é: (1) fidelidade de layout (B, M), (2) assinatura PKCS#11 (D, em `aplicativos/certificados-e-assinatura`), (3) pt-BR do GridCraft (~43%) e DeckCraft (0%) (I), (4) Orca (F), (5) PDF/A (C), (6) impressão (E). Itens de maior bloqueio para documento oficial vêm primeiro.
  3. Código novo só onde o upstream não resolver (`produto/desenvolver-o-minimo`). A prioridade é issue reproduzível e teste. Código no upstream só com revisão de pessoa e sala limpa.
  4. Financiamento por marco entregue e contato institucional dependem de pessoa [humano].
  5. A medição de RAM de 215 a 391 MB por app serve de baseline do critério G. O valor X do critério G passa a ser definido com esses números e com a medição na Lite.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Upstream em alfa, com 50% a 60% de prontidão autodeclarada e fila de PR muito maior que a capacidade de revisão | Issues pequenas e reproduzíveis, corpus por URL e sha256, financiamento por marco |
| Servidor sem editor para documento oficial crítico (assinatura A3, PDF/A, DOCX com senha) | Regra operacional (assinador gov.br, exceção registrada), piloto sem esses documentos |
| Sem plano B por decisão do dono | Aceito pelo dono. Se o corte não for atingido, segue o trabalho com o upstream, e a data de corte é revista pelo dono |
| Paginação diferente da do Word em documentos longos | Fontes métricas (já medido: 52% <!-- evidencia: lab/resultados/rodada-1/layout_A.jsonl 100*n([ext=docx,paginas_lo=@paginas_wc])/n([ext=docx])=52 --> → 67% <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl 100*n([ext=docx,paginas_lo=@paginas_wc])/n([ext=docx])=67 -->), issues com URL e sha256 |
| Marca restrita do ArtCraft | Binário oficial sem alteração, ou renomear pacote com patch, ou licença escrita (critério K) |
| Medida feita em arm64 e nightly | Repetir em x86_64 e na versão estável antes de promover |
| Divergência com a política OSI/FSF (ADR proposto) | Licença dos apps é permissiva. Confirmar a licença de cada dependência do pacote |
| Equipe mínima | Execução de testes e issues por IA. Decisões, contato institucional e aceite pelas pessoas |

## 6. Estratégia de teste
- **Fidelidade de formato (B, C):** corpus de 152 documentos do PNCP, ampliando até 200 por tipo com amostra anonimizada de Betim [humano para a anonimização e a autorização]. Medidas: abertura, perda de texto, ida e volta, PDF gerado.
- **Layout (M):** as condições A (fontes da imagem) e B (fontes métricas) da rodada 1b, mais a rodada 2 contra o Word usando documentos publicados em DOCX e em PDF. A régua é o LibreOffice, só no laboratório.
- **Fórmulas:** comparar o recálculo do GridCraft com o valor guardado no XLSX.
- **Segurança (H):** captura de tráfego com o app aberto e inativo, para provar ausência de telemetria. Verificar MCP desligado.
- **Acessibilidade (F):** teste com Orca real e usuário [humano].
- **Desempenho (G):** RAM e tempo de abertura em máquinas de 4 GB e de 2 GB (Lite), com GPU antiga.
- **Impressão (E):** CUPS com a lista de impressoras da Compat.
- **pt-BR (I):** revisão de falante nativo [humano].
- **Piloto (L):** 20 usuários por 30 dias [humano].
- **CI:** verificação de ausência de LibreOffice na imagem, validação de `.desktop` e de `mimeapps.list`.
