# Plano — aplicativos/certificados-e-assinatura

## 1. Arquitetura
- **Camada de cartão:** `pcscd` (serviço) fala com leitoras e tokens por CCID.
- **Camada PKCS#11:** OpenSC como módulo padrão. O módulo do fabricante entra quando o token exige.
- **Navegador:** o Chromium usa o banco NSS do usuário. O módulo PKCS#11 é registrado por política gerenciada ou por script do agente de gestão.
- **Assinatura de PDF:** primeiro caminho, Assinador Serpro (Linux). Segundo caminho, PdfCraft com PKCS#11, quando o upstream entregar.
- **Assinatura XML:** ferramenta a escolher na PoC, em lista curta (XAdES), preferindo um componente livre já mantido.
- **Imagem imutável:** se a base for imutável, `pcscd` e OpenSC entram na imagem, e o módulo do fabricante entra como extensão do sistema ou por instalação feita pela TI.

## 2. Componentes escolhidos e licenças
| Componente | Função | Licença | Observação |
|---|---|---|---|
| pcsc-lite (`pcscd`) | Serviço de cartão | BSD-3-Clause | Padrão |
| OpenSC | Módulo PKCS#11 livre | LGPL-2.1 | Cobre parte dos tokens |
| Módulos de fabricante (SafeNet SAC, SafeSign, Watchdata, Feitian) | PKCS#11 de token específico | Proprietária | Redistribuição a confirmar. Fora da imagem sem permissão |
| Chromium (NSS) | Portais e extensão | BSD-3-Clause | Navegador padrão |
| Assinador Serpro | Assinatura de PDF e documentos | A verificar | Há versão para Linux |
| PdfCraft | PAdES com PKCS#12 hoje | MIT ou Apache-2.0 | PKCS#11 depende do upstream |
| Verificador do ITI | Validação | Serviço do ITI | Usado como régua, sem instalar |
| Ferramenta XAdES | NF-e e e-Social | A escolher | Preferir OSI |

## 3. Contratos
- **Lista de tokens** (`tokens.yaml`): `modelo`, `fabricante`, `leitor`, `modulo_pkcs11`, `status`, `versao_testada`, `portais_testados`, `data`, `quem_testou`.
- **Matriz de assinatura:** cenário → ferramenta → política → validação (PAdES, XAdES, carimbo).
- **Integração com a matriz de compatibilidade:** os resultados de token em Wine seguem o registro da `compat-db`, que pertence a `aplicativos/compatibilidade-windows`.
- **Perfil:** o instalador escolhe o perfil por uso (administrativo, saúde, escola). A spec `estacao/instalador-e-provisionamento` é dona do contrato, e este plano só fornece o conjunto de pacotes de assinatura.

## 4. Decisões
- ADRs: `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/produto/politica-de-licencas-osi-fsf.md`, `docs/adr/produto/contribuicao-upstream-artcraft.md`, `docs/adr/produto/desenvolver-o-minimo.md`.
- **Escolhas locais:**
  1. Padrão de trabalho: `pcscd` + OpenSC, com módulo do fabricante por guia aprovado pela TI, conforme `aplicativos/confianca-icp-brasil-por-finalidade` (a Beta não redistribui driver proprietário).
  2. Não escrever assinador próprio. Usar o Assinador Serpro e pedir PKCS#11 ao PdfCraft (`desenvolver-o-minimo`).
  3. A contribuição de código ao PdfCraft começa por testes e especificação, seguindo a sala limpa, e só depois por PR.
  4. Documento oficial que exija assinatura antes do PdfCraft estar pronto é assinado no Assinador Serpro ou no gov.br.
  5. **Decidido (ADR `aplicativos/confianca-icp-brasil-por-finalidade`, 17/12/2026):** confiança na ICP-Brasil por finalidade, não global. Raízes de identidade entram no NSS do usuário com `T,,` (cliente), num CApath dedicado no Debian e como âncora de finalidade restrita no Fedora/Alma. A raiz SSL v10 só entra no Chromium por `CACertificatesWithConstraints`. O modo `sistema-global` fica como exceção. O protótipo está em `estacao/politicas/certificados/`.
  6. A cadeia é baixada do ITI e conferida contra sha256 das raízes fixadas no manifesto. O SHA-512 que o ITI publica no mesmo servidor, sem assinatura, só detecta corrupção.
  7. Enquanto o PdfCraft não tiver PKCS#11 (pdfcraft#8192), a ponte de PAdES por token é o pyHanko (MIT), em `estacao/politicas/certificados/assinatura/pades_pkcs11.py`. Ela ainda não aplica a política AD-RB nem o carimbo do tempo.

### Achados do protótipo (16/12, token virtual SoftHSM2)
- O NSS 3.110 recusa as raízes ICP-Brasil v4 e v13 (ECDSA de 512 bits), v6 (Ed448) e v7. Hoje só as raízes RSA v5 e v12 funcionam no Chromium. A v5 vence em 02/03/2029.
- O `openssl verify` não consulta CRL nem OCSP. A revogação das ACs continua sem tratamento.
- `CACertificatesWithConstraints` exige listar todos os SAN do servidor. Com um SAN fora da lista, o Chromium dá `ERR_CERT_INVALID`.
- As políticas `SecurityKey*` do Chromium são de FIDO/WebAuthn e não servem para token PKCS#11.
- O Chromium headless apresentou o certificado do token, mas não tem diálogo de PIN. A assinatura sob PIN foi provada com `pkcs11-tool` e OpenSSL. Token físico e diálogo de PIN ficam no roteiro `[humano]`.
- O Assinador Serpro 4.6.1 tem versão Linux só para x86_64. A licença não foi verificada.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Middleware proprietário quebra após atualização | Teste de regressão (CA3) e versões fixadas |
| Token não funciona em Linux | Status "não suportado" e orientação de troca ou de certificado em nuvem |
| Redistribuição proibida | Guia de download do fabricante, sem empacotar |
| PdfCraft sem PKCS#11 por muito tempo | Regra operacional e financiamento por marco |
| Token dentro do Wine falha | Preferir nativo, testar por modelo |
| Perda de token ou PIN em órgão sem TI | Procedimento de suporte e renovação |
| Poucas pessoas para testar hardware | O laboratório físico é tarefa humana, e a IA conduz o resto |

## 6. Estratégia de teste
- **Matriz de dispositivos:** cada modelo em Chromium com 5 portais, leitura de certificado, assinatura de teste.
- **Regressão:** atualizar `pcscd`, OpenSC e Chromium e repetir.
- **PDF:** assinatura PAdES com política ICP-Brasil e validação no Verificador do ITI.
- **XML:** assinatura XAdES de NF-e de teste e validação.
- **Segurança:** o PIN nunca é registrado em log, e a chave privada não sai do token.
