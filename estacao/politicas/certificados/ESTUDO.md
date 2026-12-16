# Estudo: cadeia ICP-Brasil, token PKCS#11, Kerberos e assinatura de PDF

Data da pesquisa: 16/12/2026. Escopo: `estacao/politicas/certificados/`. Specs lidas: `aplicativos/certificados-e-assinatura`, `estacao/navegador-gerenciado` (R8, CA7), `identidade/identidade-na-estacao`. Marca "(não verificado)" o que não foi confirmado em fonte primária ou por execução.

## 1. Cadeia ICP-Brasil e ACs do governo

### 1.1 Fontes oficiais
| Item | URL | O que é |
|---|---|---|
| Repositório do ITI | https://www.gov.br/iti/pt-br/assuntos/repositorio | Índice: artefatos de assinatura, cadeias, repositório da AC Raiz |
| Raízes (AC Raiz v1 a v13) | https://www.gov.br/iti/pt-br/assuntos/repositorio/repositorio-ac-raiz | Links `https://acraiz.icpbrasil.gov.br/credenciadas/RAIZ/ICP-Brasil[vN].crt`, CRLs, DPC |
| ZIP único de ACs | https://www.gov.br/iti/pt-br/assuntos/repositorio/certificados-das-acs-da-icp-brasil-arquivo-unico-compactado | `https://acraiz.icpbrasil.gov.br/credenciadas/CertificadosAC-ICP-Brasil/ACcompactado.zip` e `hashsha512.txt` |
| Cadeias por AC | https://www.gov.br/iti/pt-br/assuntos/repositorio/cadeias-da-icp-brasil | Lista de ACs de 1º nível (Serpro, Soluti, Valid, Certisign, Serasa, Receita, Defesa, Casa da Moeda e outras) |

Medido em 16/12/2026:
- **Formato.** Os 188 arquivos do `ACcompactado.zip` (368 282 bytes) são PEM com extensão `.crt`. Não encontrei `.p7b` nas páginas do ITI (não verificado se existe em outra página).
- **Conteúdo do ZIP.** 6 raízes (v5, v6, v7, v10, v11, v12) e 182 ACs. Não tem v4 nem v13. Estas só estão no repositório da AC Raiz.
- **Raízes.** v5 (RSA 4096, vale até 02/03/2029), v12 (RSA 4096, até 22/10/2037) e v10 (RSA 4096, a raiz de **SSL**, até 01/07/2032) são RSA. v11 é a raiz de assinatura de código. v4 e v13 são ECDSA (campo de 512 bits). v6 é Ed448. v7 usa o OID 1.3.6.1.4.1.44588.2.1, que o OpenSSL 3.5 não nomeia (provável algoritmo novo, não confirmado). As páginas do ITI listam v1 e v2 como expiradas, v3, v8 e v9 como revogadas.
- **Hash.** O ITI publica o SHA-512 do ZIP em `hashsha512.txt`, no mesmo servidor do ZIP. `hashsha512x.txt` responde 404, e o `ACcompactadox.zip` (348 arquivos, provavelmente histórico) não tem hash publicado. A Beta não usa o `x`.
- **Instabilidade.** O servidor `acraiz.icpbrasil.gov.br` passa a responder `302` (HTML) para `hashsha512.txt` depois de poucas requisições seguidas, por minutos. Medi 2 respostas 200 e depois só 302 durante 50 s de insistência. As raízes e o ZIP respondem sempre.

### 1.2 Integridade: o que a Beta fixa
O SHA-512 do ITI vem do mesmo servidor que o ZIP e, portanto, só prova que o arquivo não corrompeu. Não prova autoria. O ITI também não publica assinatura (OpenPGP ou CMS) do ZIP (não verificado). Desenho adotado:
1. **Raízes fixadas no manifesto** (`icp-brasil/manifesto.json`: URL, sha256 do arquivo e do DER). Raiz diferente do fixado é erro e nada se instala. Raízes mudam raramente e cada mudança vira PR revisado por pessoa `[humano]`.
2. **Cada AC do ZIP só é aceita se `openssl verify` a ligar a uma raiz fixada.** O ZIP muda a cada AC nova do ITI, e o manifesto não precisa mudar junto. Um ZIP adulterado não injeta AC estranha. Testado com uma AC "intrusa" (de outra PKI) dentro do ZIP.
3. **SHA-512 do ITI conferido quando o servidor entrega** (`BETA_ICP_HASH_OBRIGATORIO=1` torna obrigatório).
4. O sha256 do ZIP no manifesto é só informativo (data da conferência).
Limite: `openssl verify` aqui não consulta CRL nem OCSP. A revogação de uma AC precisa de uma rotina própria (as CRLs das raízes estão na página do ITI) e fica como lacuna.

### 1.3 Instalação
- **NSS do usuário (`~/.pki/nssdb`)**: `certutil -A -d sql:... -n NOME -t FLAGS -i arq`. É o banco que o Chromium lê em Linux. O pacote do tenant ou o agente roda `instalar-cadeia.sh --modo nss-usuario` no login (idempotente). Para novos homes, `/etc/skel/.pki/nssdb` pré-populado também serve (não testado).
- **NSS do sistema (`/etc/pki/nssdb`)**: o script aceita (`--modo nss-sistema`), mas **não verifiquei** que o Chromium da Debian ou da Fedora leia esse banco. Por isso a recomendação é por usuário.
- **Armazém do sistema**: Debian `/usr/local/share/ca-certificates/*.crt` + `update-ca-certificates`; Fedora/Alma `/etc/pki/ca-trust/source/anchors/` + `update-ca-trust`. Implementado em `--modo sistema-global`, não recomendado (1.4).
- **Limite do NSS (testado, NSS 3.110 da Debian 13):** o `certutil` recusa as raízes v4, v6, v7 e v13 (`SEC_ERROR_ADDING_CERT`). As ECDSA e a de algoritmo novo não entram. Quem tiver certificado de uma AC sob essas raízes não será reconhecido pelo Chromium. Hoje as ACs principais estão sob v5 e v12 (RSA). A Beta precisa acompanhar o suporte do NSS a essas curvas.
- Em execução real (`test_icp_oficial.sh`): 188 entradas (6 raízes de identidade e 182 ACs), 181 importadas (2 raízes e 179 ACs) e 7 ignoradas (as 4 raízes acima e 3 ACs). A causa das 3 ACs não foi investigada.

### 1.4 Decisão: confiança global versus por finalidade
O que o Chromium precisa:
- **Certificado de cliente (token A3, e-CPF, e-CNPJ):** o servidor valida o certificado. O Chromium só precisa **enxergar** o certificado (NSS + PKCS#11) e, se quiser, ter as ACs intermediárias para montar a cadeia que apresenta. **Não precisa de raiz ICP-Brasil confiável para TLS.** Testado: o Chromium pediu, escolheu e apresentou o certificado do token sem a raiz de teste estar confiável para cliente.
- **Site com certificado de servidor ICP-Brasil** (cadeia sob a raiz v10): aí sim precisa confiar. As políticas `CACertificates` e `CACertificatesWithConstraints` do Chromium (versão 132 em diante) valem **só para servidor TLS** (fonte: definições de política no repositório `chromium/chromium`).
- **Assinatura de PDF, SSSD com cartão:** quem valida usa um pacote PEM próprio (`/usr/share/beta/icp-brasil/cadeia-icp-brasil.pem`), não o armazém TLS.

Opções:
| Opção | Efeito | Risco |
|---|---|---|
| A. Global (`update-ca-certificates`) | Toda ferramenta TLS do sistema (curl, apt, Python) passa a aceitar servidor com certificado dessas ACs. Medido em contêiner: sem instalar, `curl` recusa o servidor de teste; com `--modo sistema-global`, aceita | Cerca de 180 ACs privadas (de dezenas de empresas) viram âncora de TLS para qualquer domínio. Sem restrição de nome (as ACs do ITI não trazem Name Constraints; não verifiquei uma a uma) |
| B. Por finalidade no sistema | Fedora/Alma: âncora `TRUSTED CERTIFICATE` com `clientAuth` e `emailProtection`. Medido: `p11-kit` confia para `client-auth` e **não** para `server-auth`; `curl` continua recusando servidor. Debian: sem equivalente no `update-ca-certificates`, então CApath dedicado em `/etc/ssl/beta-icp-brasil` + pacote PEM | Nenhum no TLS comum. Ferramentas precisam apontar para o CApath (`-CApath`, `SSL_CERT_DIR`) |
| C. NSS por usuário com flags de finalidade | Raiz com `T,,` (confiável para emitir certificado de **cliente**), intermediárias com `,,`. Nenhuma raiz com `C`. Medido em NSS real | Só o Chromium (e quem lê o NSS do usuário) |
| D. Política do Chromium com restrição de nome | Raiz SSL (v10) em `CACertificatesWithConstraints` com `permitted_dns_names` do tenant | Precisa listar todos os SAN dos sites, ver 1.5 |

**Recomendação:** C + B + D. Nada em `update-ca-certificates` por padrão. A raiz v10 (SSL) só entra por D, com a lista de domínios do tenant, quando um sistema do órgão exigir. `sistema-global` fica como exceção do tenant, com responsável e prazo (mesmo modelo das exceções de USB). A raiz v11 (assinatura de código) não se instala. Esta decisão é **proposta**: o dono do produto decide, e ela deve virar ADR (`estacao/confianca-icp-brasil-por-finalidade`).

### 1.5 `CACertificatesWithConstraints`: a restrição precisa cobrir todos os SAN (testado)
Servidor de teste com SAN `localhost` e `web.beta.teste`. Com `permitted_dns_names: ["localhost"]` o Chromium 156 deu `ERR_CERT_INVALID`. Com `["localhost","web.beta.teste"]` abriu a página. A restrição é de nome (Name Constraints): um SAN fora da lista invalida o certificado inteiro. O tenant precisa listar todos os nomes que o servidor declara.

### 1.6 Pontos abertos
- Revogação: sem CRL/OCSP no script (1.2).
- ACs de Estado fora da ICP-Brasil (por exemplo ACs internas de órgãos): são o "AC interna" de R8 e entram por `CACertificates` do tenant, não por este manifesto.
- Raiz v5 vence em 02/03/2029: a lista de raízes precisa ser revista antes.

## 2. Token e smartcard (PKCS#11)

### 2.1 Pilha
`pcscd` (pcsc-lite) + OpenSC como módulo livre. Módulo de fabricante quando o OpenSC não cobre. **Registro único no NSS: `p11-kit-proxy.so`**. A TI declara cada módulo em `/etc/pkcs11/modules/<fabricante>.module` (`module: /caminho.so`, modelo em `token/p11-kit/`). O proxy expõe os tokens ao Chromium, ao `pkcs11-tool --module p11-kit-proxy.so`, ao provider `pkcs11` do OpenSSL e ao pyHanko. Testado com SoftHSM2 declarado em `/usr/share/p11-kit/modules/softhsm2.module`: `certutil -L -h all` no banco do usuário lista o certificado do token. Também funciona registrar um módulo direto (`modutil -add`), que é o que `registrar-modulo.sh --modulo` faz.

`registrar-modulo.sh` é idempotente (testado: registrar, registrar de novo, listar, remover). O formato de `modutil -list` é `N. NOME` com `library name:` duas linhas abaixo. Meu primeiro padrão (aspas) estava errado e o teste pegou.

### 2.2 Módulos de fabricante
O download dos módulos de SafeNet/Thales, G+D, Watchdata e Certisign exige conta em portal ou termo de uso. Não baixei nenhum e não inventei URL. `token/modulos.json` registra fabricante, nome provável da biblioteca, licença e `acao_humana`. Tudo o que não confirmei está marcado "nao verificado". O OpenSC é LGPL-2.1 (cabeçalho do COPYING). A política de redistribuição é decisão do dono (spec R4, T9).

### 2.3 Políticas do Chromium
- **`SecurityKey*` não tem relação com token PKCS#11.** `SecurityKeyPermitAttestation` trata de chaves FIDO/WebAuthn. Não serve para A3. O brief citava essa política, e o desenho a descarta.
- **`AutoSelectCertificateForUrls`**: lista de JSON em texto `{"pattern":"https://...","filter":{"ISSUER":{"CN":"..."}}}`. `chromium/gerar.py` gera o arquivo `61-beta-certificados.json` por padrão de URL do tenant, recusa `*` e `http`, e é determinístico. Não repete nenhuma política de `chromium/camada-comum` (o `render.py` aborta por política repetida; `testar.sh` confere).
- **Por que `gerar.py` e não o `render.py`:** o `render.py` quebra listas por vírgula, e o valor de `AutoSelectCertificateForUrls` é um JSON com vírgulas. Sugestão: o dono de `estacao/navegador-gerenciado` pode absorver `gerar.py` ou estender o `render.py` com uma marca para itens de lista que não se dividem.
- **Teste real no Chromium 156 (Debian 13, headless, SoftHSM2 com chave sem PIN só para este teste):** o Chromium listou o certificado do token via NSS (`p11-kit-proxy`), a política o escolheu e ele o apresentou ao servidor mTLS (eventos `SSL_CLIENT_CERT_REQUESTED` e `SSL_CLIENT_CERT_PROVIDED` no net-log). **A assinatura do handshake não fechou**: o NSS exige o login do token (PIN), que em headless não tem diálogo. Com chave que exige PIN o Chromium nem a usa. A assinatura sob PIN ficou provada por `pkcs11-tool --sign` e pelo `openssl` com o provider `pkcs11` (inclusive um handshake mTLS completo). A parte "Chromium + diálogo de PIN" é `[humano]`.

### 2.4 Quirk do provider pkcs11 com SoftHSM2
`openssl req/cms -key "pkcs11:..."` com o provider `pkcs11` e o SoftHSM2 às vezes termina com SIGSEGV depois de gravar o resultado (descarga do módulo, não confirmado onde). O teste valida o artefato (assinatura do CSR), não o código de saída. Não testei com módulo de fabricante, então não sei se ocorre fora do SoftHSM2.

### 2.5 `fapolicyd` e `noexec`
- A regra `41-shared-obj` só deixa abrir biblioteca com `trust=1`, mas `20-beta-sistema` (que vem antes) já libera qualquer coisa em `/usr/` e `/opt/`. **Módulo do fabricante instalado pela TI em `/usr` ou `/opt` carrega sem mais nada** (confirmado só lendo as regras; o teste do repositório só prova que elas compilam).
- Módulo em `/home`, `/tmp`, `/var/tmp` é negado por `05-beta-areas-gravaveis` e por `noexec`. Testado: um `libsofthsm2.so` copiado para um tmpfs `noexec` **não carrega** (`pkcs11-tool --module` falha); o mesmo arquivo em `/usr` carrega. É por isso que o guia manda instalar em `/opt`.
- Para o caso de a Beta passar a fechar também `/opt`, `token/confiar-modulo.sh` usa `fapolicyd-cli --file add|update --trust-file beta-token`, que grava `caminho tamanho sha256` em `/etc/fapolicyd/trust.d/beta-token` e roda `--update`. Testado até a gravação do arquivo; **não testei** o daemon ativo carregando esse arquivo. O Debian usa `trust = debdb`, e a leitura de `trust.d` precisa do backend `file` (`trust = debdb,file`): ajuste sugerido às travas, não verificado.
- A cada atualização do middleware o hash muda e `confiar-modulo.sh` precisa rodar de novo. O guia de suporte deve dizer isso.

### 2.6 udev e USBGuard
Tokens CCID (SafeNet eToken 5110, IDPrime, a maioria) passam pelo `pcscd`, que roda como serviço. Não precisam de regra udev. `token/udev/70-beta-token-uaccess.rules` é **opcional** e só para módulo que abre o USB direto (aprovado por `udevadm verify`). `token/usbguard/50-token.conf` aceita a classe USB 0x0b (cartão inteligente) e foi aprovada pelo `usbguard-rule-parser`. Precisa entrar depois dos `reject` do núcleo (`desktop/usbguard`) e antes do bloqueio final. VID:PID de modelos específicos: não levantados (não verificado).

### 2.7 O que só funciona com token físico
Leitora e `pcscd` com USB real (o Docker Desktop no Mac não repassa USB), ATR e reconhecimento pelo OpenSC por modelo, módulo de fabricante, diálogo de PIN do Chromium, contador de tentativas e bloqueio, comportamento depois de atualizar `pcscd`/OpenSC/Chromium (R3, CA3), e os portais. O roteiro está em `assinatura/roteiro-token-real.md`.

## 3. Kerberos no Chromium

### 3.1 Políticas por tenant
`AuthServerAllowlist` e `AuthNegotiateDelegateAllowlist` já existem em `chromium/camada-comum/20-rede-e-privacidade.json`, ligadas a `BETA_KERBEROS_AUTH_SERVERS` e `BETA_KERBEROS_DELEGACAO` (opcionais; a chave some se vazia). Não dupliquei. O teste usa o `render.py` real. Sem a política, o Chromium não envia `Negotiate` para um nome com ponto (ele só detecta intranet para nomes sem ponto). Testado.

### 3.2 Canonicalização do nome (achado)
Segundo a definição das políticas, o Chromium em Linux pode trocar o nome do servidor pelo nome canônico (CNAME) antes de montar o SPN. Testado com um alias: `www.beta.teste` → `web.beta.teste`.
- Padrão: o Chromium autenticou em `www` usando `HTTP/web.beta.teste`.
- Com `DisableAuthNegotiateCnameLookup: true`: SPN `HTTP/www.beta.teste`, que não existe, e a autenticação falhou.
- Com o `curl --negotiate` o SPN é o nome digitado (`HTTP/www…` falhou com 401).
Consequência: o SPN no diretório (`HTTP/<nome canônico>`) deve ser o nome A do servidor, e a política `AuthServerAllowlist` deve cobrir o nome canônico e o alias. A política `DisableAuthNegotiateCnameLookup` não está na camada comum. Fica a decisão do dono se a Beta a define. `krb5.conf.exemplo` fixa `dns_canonicalize_hostname = false` e `rdns = false` (a canonicalização feita pela biblioteca, que é outra da do Chromium).

### 3.3 Prova (contêiner, MIT krb5 e Apache `mod_auth_gssapi`)
KDC `BETA.TESTE`, principal `usuario`, serviço `HTTP/web.beta.teste`:
- sem ticket: 401 com `WWW-Authenticate: Negotiate`;
- com ticket: 200, `klist` mostra o ticket de serviço para `HTTP/web.beta.teste@BETA.TESTE`, e o log do Apache registra `usuario@BETA.TESTE`;
- o Chromium headless abre a página com a política gerada pelo `render.py`.

### 3.4 Quirk de primeira execução
Com perfil novo, a primeira requisição do Chromium saiu **sem** `Negotiate` (net-log: `ERR_UNSUPPORTED_AUTH_SCHEME`, depois o `favicon.ico` autenticou). As execuções seguintes com o mesmo perfil funcionaram. O teste faz uma requisição de aquecimento. Não confirmei se ocorre em desktop real nem a causa. `[humano]` confirmar em desktop, porque no primeiro login de um usuário novo isso pode virar chamado.

### 3.5 O que fica com `identidade`
`sssd.conf` e `krb5.conf` de produção são renderizados do bloco `identidade` (contrato de `identidade/servidor-de-identidade`, renderizador de `identidade/identidade-na-estacao`). `krb5.conf.exemplo` aqui é só para o teste e para explicar as duas opções que importam ao navegador. Não redefine o contrato. Não testei SSSD, AD, UCS nem Samba (o plano da spec de identidade cobre). Delegação de credenciais (`AuthNegotiateDelegateAllowlist`) foi só gerada e conferida no JSON, não exercitada.

## 4. Assinatura de documentos

### 4.1 Assinador Serpro
Página oficial: https://www.serpro.gov.br/links-fixos-superiores/assinador-digital/assinador-serpro (versão 4.6.1 em 26/11/2026).
- **Linux:** há versão, **só x86_64** (`Assinador-Serpro-4.6.1-Linux-x86_64.bin`, 101 548 194 bytes, sha256 `f19379d5fabde8a9e14f0ee62c6dec1203e1e85c99195667ffea1ffbf2b2fd9e` no download de 16/12/2026), em `https://artefatos-assinador.serpro.gov.br/downloads/4.6.1/`. Não há arm64 na página.
- **Instalação:** o comando da página baixa o `.bin`, remove `/opt/serpro/tool` e executa o instalador (sem `sudo` se houver sessão gráfica, com `sudo` se não houver). Exige permissão de administração e acesso à internet para validar certificados.
- **Java:** a página não menciona. O binário (executável Go estático) contém a cadeia `jre_amd64.AppImage`, o que sugere JRE embutido num AppImage. Não executei (x86_64 e AppImage com FUSE). Hipótese, não confirmada. Se for AppImage, extrair em `/tmp` ou `/home` esbarra no `noexec` e no `fapolicyd`: o roteiro `[humano]` testa.
- **Licença:** a página diz "ferramenta gratuita". A licença de uso/redistribuição não foi verificada. Por isso a Beta não redistribui e a TI instala pelo comando oficial.
- Reconhecer o token A3 pelo PKCS#11 e validar o PDF no ITI: `[humano]`.

### 4.2 gov.br
Assinatura eletrônica no gov.br: https://www.gov.br/pt-br/servicos/assinatura-eletronica leva ao Assinador do ITI (`https://assinador.iti.br`), que exige login gov.br. Se há assinatura com certificado local nele, não verifiquei.

### 4.3 PdfCraft (storytold/pdfcraft#8192)
Aberta em 16/12/2026, rótulos `missing feature` e `needs decision`, título "Digital signing: support hardware tokens through a PKCS#11 module (USB token not listed)". Pede escolher um módulo `.so` e pedir o PIN. Um comentário diz "Duplicate of #238". A Beta (conta `matbrgz`) comentou em 15/12 com o caso ICP-Brasil, PAdES e A3. Sem PKCS#11 no PdfCraft, vale a regra R6 da spec. Licença do repositório: Apache-2.0 (API do GitHub).

### 4.4 Caminho técnico testado: pyHanko (MIT)
`assinatura/pades_pkcs11.py` assina PDF em PAdES B-B com a chave dentro do token (pyHanko, licença MIT não conferida em fonte primária, + python-pkcs11) e valida contra uma AC. Testado em contêiner com SoftHSM2: PDF assinado, validado como íntegro e confiável na AC de teste, **PDF adulterado e AC fora da confiança são recusados**. Também testado `openssl cms -sign` com o provider `pkcs11` (CMS destacado verificado). Não faz: política de assinatura ICP-Brasil (AD-RB), carimbo do tempo, LTV. O Verificador do ITI pode exigir isso e não foi consultado (sem rede de teste para ele, e o PDF é de teste). A versão do pyHanko usada foi a 0.38.2, instalada por `pip` (a imagem da distro não a traz hoje).
Por isso o caminho é: Assinador Serpro como padrão operacional (R6), pyHanko como candidato a contribuir nos testes do PdfCraft (T18, sala limpa: os arquivos de teste de assinatura vêm da PKI de teste deste diretório, sem material de outras suítes).

## 5. O que mudou no desenho
1. Confiança por finalidade, não global, e raízes fixadas em vez de hash do ZIP (1.2 e 1.4).
2. `p11-kit-proxy` como registro único no NSS (2.1).
3. `SecurityKey*` descartada (2.3).
4. `gerar.py` próprio para `AutoSelectCertificateForUrls` e para a CA de TLS com restrição (2.3).
5. Kerberos: sem política nova, mas com `DisableAuthNegotiateCnameLookup` e SPN canônico como decisão pendente (3.2).
6. PAdES por PKCS#11 via pyHanko como ponte (4.4).
