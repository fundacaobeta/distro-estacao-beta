# Certificados, token PKCS#11, Kerberos e assinatura (estação)

Implementa o lado da estação de `aplicativos/certificados-e-assinatura`, `estacao/navegador-gerenciado` (R8, CA7) e, para Kerberos no navegador, `identidade/identidade-na-estacao`. O que foi pesquisado, medido e decidido está em [`ESTUDO.md`](ESTUDO.md). Nenhum certificado, chave ou módulo de fabricante é versionado.

## Estrutura
| Caminho | O que é |
|---|---|
| `icp-brasil/manifesto.json` | URLs oficiais do ITI e sha256 das raízes fixadas |
| `icp-brasil/baixar-cadeia.sh` | Baixa raízes e ZIP do ITI, confere hashes e só aceita AC que leva a uma raiz fixada |
| `icp-brasil/instalar-cadeia.sh` | Instala por finalidade: `nss-usuario`, `nss-sistema`, `sistema-escopo` (padrão do sistema), `sistema-global` (exceção) |
| `token/registrar-modulo.sh` | `modutil -add` no NSS do usuário ou do sistema, direto ou por `p11-kit-proxy` |
| `token/modulos.json`, `token/p11-kit/` | Módulos conhecidos (download exige pessoa) e modelo de `.module` |
| `token/confiar-modulo.sh` | Põe o módulo do fabricante no trust do `fapolicyd` |
| `token/usbguard/50-token.conf`, `token/udev/` | Regra USBGuard da classe 0x0b e regra udev opcional |
| `chromium/gerar.py` | Gera `AutoSelectCertificateForUrls` e `CACertificatesWithConstraints` |
| `kerberos/krb5.conf.exemplo` | Exemplo mínimo (o de produção vem do bloco `identidade`) |
| `assinatura/pades_pkcs11.py` | PAdES B-B com a chave no token (pyHanko) e validação |
| `assinatura/roteiro-token-real.md` | Roteiro `[humano]` para token e cartão físicos |
| `testes/` | PKI de teste, imagem Docker e os testes |

## Como instalar (a TI, no tenant)
```sh
sh icp-brasil/baixar-cadeia.sh -o /var/cache/beta/icp-brasil          # com rede
sh icp-brasil/instalar-cadeia.sh /var/cache/beta/icp-brasil --modo sistema-escopo   # root
sh icp-brasil/instalar-cadeia.sh /var/cache/beta/icp-brasil --modo nss-usuario      # no login do usuário
sh token/registrar-modulo.sh --proxy                                   # no login do usuário
# Módulo de fabricante: instalar em /opt, declarar em /etc/pkcs11/modules/<fab>.module,
# e, se houver fapolicyd fechando /opt: sh token/confiar-modulo.sh --arquivo /opt/.../libX.so
BETA_CERT_URLS=https://portal.exemplo.gov.br python3 chromium/gerar.py --saida /etc/chromium/policies/managed/61-beta-certificados.json
```

## Mapa: requisito, arquivo, teste
Legenda: **E** `testar.sh` padrão (sem Docker, sem rede). **O** `testes/test_icp_offline.sh` (PKI de teste, roda no E). **T** `test_token.sh` (Docker privilegiado). **K** `test_kerberos.sh` (Docker). **S** `test_icp_offline.sh` com `BETA_TESTE_SISTEMA=1` (Docker, Debian ou Fedora). **R** `test_icp_oficial.sh` (Docker e rede).

| Requisito | Arquivo | Teste |
|---|---|---|
| navegador R8: ACs ICP-Brasil confiáveis, CA7 | `icp-brasil/*`, `chromium/gerar.py` | E (manifesto), O (raiz adulterada, ZIP adulterado, AC intrusa, flags NSS `T,,`, idempotência), R (cadeia real: 8 raízes, 182 ACs verificadas, NSS), S (escopo não vira TLS; global vira) |
| navegador R8: módulo PKCS#11 no NSS, CA7 | `token/registrar-modulo.sh`, `token/p11-kit/` | T (registrar, idempotência, listar, remover, `p11-kit-proxy`, `certutil -L/-K -h`) |
| navegador R8: token reconhecido | `chromium/gerar.py` | T (Chromium 156 headless apresenta o certificado do token escolhido pela política). Assinatura sob PIN no Chromium: `[humano]` |
| navegador R8: Kerberos, CA7, CA12(e) | política da `camada-comum` (`render.py`), `kerberos/` | K (KDC MIT, Apache, `curl --negotiate`, SPN, Chromium com a política do `render.py`, alias/CNAME) |
| certificados R1: pilha `pcscd`+OpenSC+módulo | `token/*` | T (SoftHSM2 no lugar do token). `pcscd` e leitora real: `[humano]` |
| certificados R4: sem binário proprietário na imagem | `token/modulos.json` | E (nenhum `.so`, `.crt` ou `.key` versionado) |
| certificados R3/CA3: sobrevive a atualização | — | não coberto: exige token físico `[humano]` |
| certificados R5/R6/CA5/CA6: PAdES com PKCS#11 | `assinatura/pades_pkcs11.py` | T (assina, valida, recusa adulterado e AC fora). Verificador do ITI e política AD-RB: `[humano]` |
| travas: módulo carrega sob `noexec`/`fapolicyd` | `token/confiar-modulo.sh` | T (`noexec` nega, `/usr` carrega, arquivo de trust gerado). Daemon ativo: `[humano]` |
| travas: USB | `token/usbguard/50-token.conf`, `token/udev/` | T (`usbguard-rule-parser`, `udevadm verify`) |

## Testes
```sh
sh testar.sh                                       # estático e offline (cerca de 20 s)
BETA_COM_DOCKER=1 sh testar.sh                     # token, Chromium, PAdES, KDC, Debian
BETA_COM_DOCKER=1 BETA_COM_REDE=1 BETA_COM_FEDORA=1 sh testar.sh   # tudo
```
A imagem `beta-certificados-teste:debian13` (cerca de 1,8 GB) é construída na primeira vez. O download da cadeia oficial pode esperar o servidor do ITI (ver `ESTUDO.md` 1.1).

## Limites
Só testa com token virtual. Não cobre: leitora e token físicos, `pcscd` com USB, módulo de fabricante, diálogo de PIN do Chromium, portais reais, Verificador do ITI, Assinador Serpro, SSSD e AD/UCS, `fapolicyd` em modo ativo, AlmaLinux 10 (só Fedora 42). Os itens `[humano]` estão em `assinatura/roteiro-token-real.md` e em `ESTUDO.md`.
