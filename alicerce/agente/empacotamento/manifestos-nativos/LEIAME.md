# Manifestos do host de mensagens nativas `br.beta.agente`

O host e o binario `beta-agente-host`. Troque `SUBSTITUIR_ID_DA_EXTENSAO` pelo id real da extensao.
Chromium e Chrome nao aceitam argumentos no `path`: por isso a config vem do caminho padrao do sistema
(ou da variavel `BETA_AGENTE_CONFIG`).

| Sistema | Binario (`path`) | Chromium | Chrome | Firefox |
|---|---|---|---|---|
| Linux | `/usr/libexec/beta-agente/beta-agente-host` | `/etc/chromium/native-messaging-hosts/br.beta.agente.json` | `/etc/opt/chrome/native-messaging-hosts/br.beta.agente.json` | `/usr/lib/mozilla/native-messaging-hosts/br.beta.agente.json` |
| Windows | `C:\Program Files\BetaAgente\beta-agente-host.exe` | chave `HKLM\SOFTWARE\Chromium\NativeMessagingHosts\br.beta.agente`, valor padrao = caminho do JSON | `HKLM\SOFTWARE\Google\Chrome\NativeMessagingHosts\br.beta.agente` | `HKLM\SOFTWARE\Mozilla\NativeMessagingHosts\br.beta.agente` |
| macOS | `/Library/Application Support/BetaAgente/bin/beta-agente-host` | `/Library/Application Support/Chromium/NativeMessagingHosts/br.beta.agente.json` | `/Library/Google/Chrome/NativeMessagingHosts/br.beta.agente.json` | `/Library/Application Support/Mozilla/NativeMessagingHosts/br.beta.agente.json` |

Arquivos: `chromium-<so>.json` (usa `allowed_origins`) e `firefox-<so>.json` (usa `allowed_extensions`).
Os locais acima seguem a documentacao do Chrome e do Firefox sobre mensagens nativas; nao foram
testados com navegadores reais neste PoC.
