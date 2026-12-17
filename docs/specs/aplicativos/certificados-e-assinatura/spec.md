# Spec aplicativos/certificados-e-assinatura — Certificado ICP-Brasil, token A3 e assinatura digital

## 1. Contexto
Prefeito, contador, tesoureiro, médico e ordenador de despesa assinam com certificado ICP-Brasil (A1 em arquivo, A3 em token ou cartão). Portais da Receita, tribunais de contas, bancos e sistemas de gestão pedem certificado, muitas vezes por extensão, Java ou componente nativo (#26). No Linux, o A3 se acessa por PKCS#11. O dono decidiu que o escritório é só ArtCraft (#58), e o PdfCraft hoje assina PAdES B-B só com PKCS#12, **sem PKCS#11 em Linux**. A issue #26 não tem comentário "Decisão do dono". Os pedidos ao upstream já publicados constam em `aplicativos/beta-apps-artcraft`.

## 2. Objetivo
Ter uma pilha de assinatura padrão, testada e documentada, para A1 e A3, sem LibreOffice, e uma lista de tokens e leitores com status por modelo. A assinatura de PDF no PdfCraft é prioridade de contribuição ao upstream. Enquanto o PdfCraft não cumprir, vale a regra operacional (assinador gov.br ou Assinador Serpro).

## 3. Requisitos
- **R1.** A pilha padrão é `pcscd` + OpenSC + módulo PKCS#11 do fabricante quando necessário, integrada ao Chromium (NSS), ao Assinador Serpro e ao PdfCraft quando houver suporte.
- **R2.** Existe lista de tokens e leitores (por exemplo SafeNet eToken 5100/5110, GD/Starsign/Burti, Watchdata, Feitian, cartões com leitora) com status por modelo: funciona nativo, funciona com middleware do fabricante, não funciona.
- **R3.** A pilha sobrevive a atualização: um teste de regressão confirma que token e portal continuam funcionando depois de atualizar Chromium, OpenSC e pcscd.
- **R4.** Cada pacote proprietário (middleware SAC, SafeSign etc.) tem decisão de redistribuição por fabricante. Sem permissão escrita, a Beta não redistribui o driver: publica um guia de download do fabricante, e a TI do órgão instala e registra o módulo (`aplicativos/confianca-icp-brasil-por-finalidade`). Assim, nada proprietário entra na imagem.
- **R4a. Confiança por finalidade.** As raízes ICP-Brasil entram só para autenticação de cliente e assinatura (NSS do usuário com `T,,`, CApath dedicado no Debian, âncora restrita no Fedora e no Alma). A raiz SSL entra só no Chromium, por `CACertificatesWithConstraints`, com a lista de domínios do tenant. O modo `sistema-global` é exceção por tenant, com justificativa. A cadeia é baixada do ITI e conferida contra o sha256 fixado no manifesto (`aplicativos/confianca-icp-brasil-por-finalidade`).
- **R5.** O PdfCraft assina PDF com A3 via PKCS#11 (PAdES) com política ICP-Brasil, validada no Verificador do ITI. A Beta acompanha o pedido em pdfcraft#8192 e contribui com testes e, se aceito, código.
- **R6.** Enquanto o R5 não estiver cumprido, a assinatura ICP-Brasil de PDF usa o **Assinador Serpro para Linux** ou o assinador gov.br. Isso é regra operacional, sem outra suíte de escritório.
- **R7.** Assinatura XAdES para NF-e e e-Social, PAdES em PDF, carimbo do tempo e política de assinatura têm ferramenta e validação definidas.
- **R8.** Certificado em nuvem e gov.br são alternativas documentadas ao A3, com critério de quando recomendar. O A3 continua suportado.
- **R9.** O suporte a token tem procedimento: instalação, PIN, bloqueio, perda e renovação, para órgão sem TI.
- **R10.** A Beta homologa hardware de token no piloto e publica os resultados.

## 4. Critérios de aceite
- **CA1 (R2, R10):** a lista tem ao menos 3 modelos de token ou leitor testados, cada um com status e data.
- **CA2 (R1, R3):** a pilha padrão está documentada e testada em **ao menos 5 portais e 2 sistemas de gestão**, em Chromium, com A1 e A3.
- **CA3 (R3):** após atualização de OpenSC, pcscd e Chromium numa imagem de teste, os testes de CA2 continuam passando.
- **CA4 (R4):** cada middleware proprietário tem registro de licença e decisão (redistribuir, baixar do fabricante ou não suportar).
- **CA5 (R5):** um PDF assinado com A3 via PKCS#11 no PdfCraft é aceito pelo Verificador do ITI com a política ICP-Brasil. Enquanto isso não ocorrer, o critério fica "aberto", com a issue upstream ligada.
- **CA6 (R6):** o procedimento operacional assina um PDF pelo Assinador Serpro em Linux, e o ITI valida.
- **CA7 (R7):** um XML de NF-e de teste é assinado com XAdES e validado. O carimbo do tempo está testado.
- **CA8 (R8):** um documento decide entre A3, nuvem e gov.br por cenário.
- **CA9 (R9):** o procedimento de suporte de token existe e um agente de IA o executou com um usuário simulado, mais uma pessoa que acompanhou [humano].

## 5. Fora de escopo
- Qualquer suíte de escritório além do ArtCraft.
- Emitir certificado ou ser autoridade certificadora.
- A matriz de portais de prestação de contas (`aplicativos/compatibilidade-windows`).
- O desenvolvimento próprio de assinador, se o Assinador Serpro ou o upstream atenderem.

## 6. Dependências
- ADRs: `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/aplicativos/confianca-icp-brasil-por-finalidade.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/produto/politica-de-licencas-osi-fsf.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/contribuicao-upstream-artcraft.md`.
- Specs: `aplicativos/beta-apps-artcraft`, `aplicativos/compatibilidade-windows`, `estacao/navegador-gerenciado`, `estacao/base-e-build`, `laboratorio/laboratorio-e-benchmarks`, `setores/perfil-saude-e-assistencia`.

## 7. Perguntas em aberto
- **Recomendar certificado em nuvem ou gov.br como padrão** (#26, P2).
- **Quem certifica hardware de token** (#26, P3). Premissa de trabalho: a Fundação, no piloto.
- **Licença do Assinador Serpro:** não foi verificada nas fontes lidas. Se não for livre, ele depende da política de licenças.
- **Quais tokens o parque de Betim usa:** exige levantamento de campo.
