# Roteiro de teste com token real `[humano]`

Quem executa: uma pessoa de TI com um token A3 ou cartão ICP-Brasil **de teste ou desenvolvimento** (nunca o certificado de uma autoridade em uso). O PIN não vai para este arquivo, nem para log, nem para captura de tela.
Estação: imagem de teste da Beta (Debian 13 ou base finalista), usuário comum, Chromium da imagem, `pcscd` ativo, `fapolicyd` em modo ativo e `/home` em `noexec`.

Preencha uma linha por modelo na tabela da spec (`aplicativos/certificados-e-assinatura`, `tokens.yaml`): modelo, leitora, módulo, versão, data, quem testou.

## A. Leitura (T2, T3)
1. `lsusb` mostra o token. `pcsc_scan` (pacote `pcsc-tools`) mostra a leitora e o ATR. Anote o ATR.
2. `pkcs11-tool --module /usr/lib/<multiarch>/opensc-pkcs11.so -L` e depois `-O`. Anote se o OpenSC lista o certificado. Se não, instale o módulo do fabricante (guia da TI), declare em `/etc/pkcs11/modules/` e repita com `--module p11-kit-proxy.so`.
3. Com o módulo do fabricante em `/opt`, confira que o `fapolicyd` bloqueia antes e libera depois de `token/confiar-modulo.sh --arquivo <modulo>`. Procure `deny_audit` no journal.

## B. Assinatura no token (PIN digitado por pessoa)
4. `pkcs11-tool --module <modulo> --login --sign --mechanism SHA256-RSA-PKCS --id <id> -i dado.txt -o dado.sig` e `openssl dgst -sha256 -verify` com a chave pública do certificado. Anote o número de tentativas de PIN restantes antes e depois (não passe de 1 tentativa errada de propósito).
5. Bloqueio: não force. Registre o procedimento de desbloqueio do fabricante.

## C. Chromium e portais (CA2, T6)
6. `registrar-modulo.sh --proxy` no usuário. Abra `chrome://settings/certificates` (se liberada pelo perfil) ou o portal de teste. Anote se o diálogo pede o PIN e se o certificado aparece.
7. Gere a política com `chromium/gerar.py --urls <portal de teste>` e confira que o certificado é escolhido sem diálogo de seleção, mas com o diálogo de PIN.
8. Portais (credenciais do órgão: `[humano]`): anote o resultado em cada um.

## D. PDF (CA5, CA6, T4)
9. **Assinador Serpro 4.6.1 (x86_64):** instale pelo comando da página oficial (`https://www.serpro.gov.br/links-fixos-superiores/assinador-digital/assinador-serpro`) com a TI, em `/opt/serpro/tool`. Anote: abre com `fapolicyd`/`noexec` ativos? Pede Java? Reconhece o token? Assine um PDF e valide no Verificador do ITI (`https://validar.iti.gov.br`, endereço a confirmar).
10. **pyHanko (`pades_pkcs11.py`):** `BETA_PIN=... python3 assinatura/pades_pkcs11.py assinar --modulo <modulo> --token <rótulo> --cert-label <x> --chave-label <y> --entrada in.pdf --saida out.pdf`. Valide no Verificador do ITI. Anote o que o verificador diz da política de assinatura (o script não aplica a política AD-RB).
11. **PdfCraft:** só registrar que o item continua aberto em `storytold/pdfcraft#8192` (hoje sem PKCS#11). Teste só PKCS#12 se a spec pedir (T5).

## E. Saída
Uma linha por modelo em `tokens.yaml`, o resultado dos portais, e um comentário na issue #26 com o que falhou. Nada de capturas de tela com nome, CPF ou PIN.
