# Tarefas — aplicativos/certificados-e-assinatura

Legenda: `[humano]` exige pessoa (hardware físico, jurídico, aprovação, contato com fabricante).

## Fase 0: medição e prova de conceito
- [ ] T1 Comprar ou obter 3 modelos de token e 1 leitora de cartão, e um certificado de teste A3. Resultado: hardware em laboratório. [humano]
- [ ] T2 PoC nativa: `pcscd` + OpenSC com cada token em Chromium. Resultado: tabela de status por modelo.
- [ ] T3 Testar o módulo PKCS#11 do fabricante para os modelos que o OpenSC não cobre. Resultado: status e versão.
- [ ] T4 Instalar o Assinador Serpro em Linux e assinar um PDF com A1 e A3. Resultado: PDF validado no Verificador do ITI. Verificar a licença do Assinador.
- [ ] T5 Testar o PdfCraft: PAdES B-B com PKCS#12 hoje. Resultado: arquivo validado e lacunas anotadas.
- [ ] T6 Testar 5 portais e 2 sistemas de gestão no Chromium com A3. Resultado: tabela com status. Credenciais do órgão: [humano].

## Fase 1: padrão e decisões
- [ ] T7 Registrar a pilha padrão e o procedimento de instalação. Resultado: documento versionado.
- [ ] T8 Levantar a licença de redistribuição de cada middleware (consulta aos fabricantes). [humano]
- [ ] T9 Decidir a política de driver proprietário. [humano]
- [ ] T10 Decidir se certificado em nuvem e gov.br são recomendados por padrão ou como alternativa. [humano]
- [ ] T11 Escrever o documento de escolha entre A3, nuvem e gov.br por cenário. Resultado: tabela de cenários.

## Fase 2: automação
- [ ] T12 Pacote `beta-assinatura` com `pcscd` e OpenSC, e registro do módulo PKCS#11 no NSS por política. Resultado: imagem de teste com token funcionando sem ação do usuário.
- [ ] T13 Regressão automatizada de atualização (OpenSC, pcscd, Chromium). Resultado: CI que falha quando o token deixa de funcionar. O token físico fica conectado a um host de teste [humano].
- [ ] T14 Arquivo `tokens.yaml` com validação de esquema. Resultado: lista publicada.
- [ ] T15 Assinatura XAdES e carimbo do tempo: escolher ferramenta e validar com NF-e de teste. Resultado: relatório.

## Fase 3: contribuição ao upstream
- [ ] T17 Acompanhar pdfcraft#8192 e documentar o roteiro de teste de PKCS#11 com token A3 como oferta de teste. Publicar só com aprovação do dono. [humano]
- [ ] T18 Preparar um conjunto de testes de assinatura (sem material do LibreOffice) para o PdfCraft. Resultado: arquivos de teste e passos de reprodução por URL e sha256.
- [ ] T19 Contribuição de código para PKCS#11 no PdfCraft, se o upstream aceitar e na sala limpa. Pessoa aprova o PR. [humano]

## Fase 4: operação
- [ ] T20 Procedimento de suporte de token (instalação, PIN, bloqueio, perda, renovação). Resultado: guia de uma página.
- [ ] T21 Teste do procedimento com um usuário real num órgão. [humano]
- [ ] T22 Regra operacional de assinatura enquanto o PdfCraft não tiver PKCS#11. Resultado: texto aprovado, ligado a `aplicativos/beta-apps-artcraft`. [humano]
