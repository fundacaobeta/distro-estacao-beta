# Extensão de navegador: descoberta de serviços web (PoC)

Extensão Manifest V3 do BETA Alicerce que informa à TI **quais serviços web são usados** e **quando houve login**, sem ver o que a pessoa faz neles. Decisão: [gestao/extensao-navegador-descoberta-saas](../../docs/adr/gestao/extensao-navegador-descoberta-saas.md). Contrato dos eventos: `beta.telemetria/v1`, dono `gestao/agente-beta` (esta extensão só consome).

Estado: **prova de conceito**. Roda no Chromium (testado) e foi escrita para o Firefox ESR (não testada, ver [RESULTADOS.md](RESULTADOS.md)).

## O que faz

| Função | Como |
|---|---|
| Uso (`saas.uso`) | Em cada navegação de topo guarda só o **eTLD+1** (Public Suffix List embutida) e soma por janela de 15 min. |
| Login por senha (`saas.login`, `metodo: senha`) | O content script percebe o envio de um formulário que contém `input[type=password]` e avisa o service worker. **Não lê valores**, URL, título nem conteúdo. |
| Login OAuth/OIDC/SAML (`oauth` ou `sso`) | Reconhece pelo host e caminho (`accounts.google.com/o/oauth2`, `login.microsoftonline.com`, `/protocol/openid-connect/` do Keycloak, `SAMLRequest`, pedidos `response_type`+`client_id`). Atribui o login ao serviço de origem (eTLD+1 do `redirect_uri` ou da página anterior da aba). Sem usuário. |
| Catálogo | Marca `aprovado` em cada evento quando há catálogo: vindo da política (`storage.managed`) ou do agente (`op: config`). A política prevalece. |
| Aviso | Opcional, **desligado por padrão**. Com `AvisoNaoAprovado=true`, mostra uma faixa não bloqueante (botão "Entendi") uma vez por domínio e sessão. |
| Envio | `runtime.sendNativeMessage` ao host `br.beta.agente`, lotes de até 256 eventos. Sem host, guarda em `storage.local` (até 2000 eventos, descarta os mais antigos) e reenvia a cada minuto. |
| Transparência | O popup da extensão explica em pt-BR o que é e o que não é coletado, e lista o que está guardado e ainda não foi enviado. |

Permissões: `storage`, `alarms`, `webNavigation`, `webRequest` (só observação, nunca bloqueia), `nativeMessaging` e acesso a `http(s)`. **Não usa** `cookies`, `identity`, `history`, `tabs`, `scripting` nem `declarativeNetRequest` (um teste confere isto).

## Formato dos eventos

Mensagem nativa (extensão para agente), como no contrato:

```json
{"v":1,"op":"eventos","eventos":[
 {"tipo":"saas.uso","dados":{"dominio":"exemplo.com.br","contagem":7,"janela_inicio":"2026-01-05T10:00:00.000Z","janela_fim":"2026-01-05T10:15:00.000Z","aprovado":true}},
 {"tipo":"saas.login","dados":{"dominio":"exemplo.com.br","metodo":"oauth","contagem":1,"janela_inicio":"2026-01-05T10:00:00.000Z","janela_fim":"2026-01-05T10:15:00.000Z","aprovado":true}}]}
```

Dois pontos que **dependem do dono do contrato** (ver "Ajustes sugeridos ao contrato"): o campo `aprovado` e a confirmação `{"v":1,"ok":true}` do agente em resposta a `eventos`. Sem confirmação, a extensão considera o envio falho e mantém o evento na fila.

## Política gerenciada (`storage.managed`)

Esquema em [politica.schema.json](politica.schema.json):

| Chave | Tipo | Padrão | Efeito |
|---|---|---|---|
| `CatalogoAprovado` | lista de domínios (eTLD+1) | vazio | Serviços aprovados. Subdomínios valem. Prevalece sobre o catálogo do agente. |
| `ColetaSaas` | booleano | `true` | `false` desliga registro e envio. O agente também pode desligar com `coleta.saas=false`; basta um dos dois. |
| `AvisoNaoAprovado` | booleano | `false` | Mostra o aviso não bloqueante. |
| `ContatoEncarregado` | objeto com `Email`, `Telefone` e `Endereco` (texto, até 200 caracteres cada) | ausente | Contato do encarregado (DPO) mostrado no popup. Só exibição: não é coletado nem enviado. Sem ele, o popup diz "contato não configurado pela TI". |

## Instalação forçada por política

Os exemplos usam o ID **`emejdjcechjpoifokdmdhklnlgcjpjjh`**, que vem da chave pública do campo `key` do [manifest.json](manifest.json). Essa chave é **só da PoC** e o par privado não foi guardado. Para produção, gere um par de chaves próprio, empacote o CRX com ele, troque o `key` e atualize o ID nos arquivos de [politicas/](politicas/) `[humano]`.

### Chromium (Linux)

1. Hospede o CRX assinado e o [politicas/atualizacoes.xml](politicas/atualizacoes.xml) em HTTPS (por exemplo, no repositório de pacotes da prefeitura).
2. Grave [politicas/chromium-managed.json](politicas/chromium-managed.json) em `/etc/chromium/policies/managed/beta-saas.json`. Ele instala de forma forçada (`ExtensionSettings`, que o usuário não consegue remover) e já entrega a configuração (`3rdparty`):

```json
{
  "ExtensionSettings": {
    "emejdjcechjpoifokdmdhklnlgcjpjjh": {
      "installation_mode": "force_installed",
      "update_url": "https://extensoes.exemplo.gov.br/beta-saas/atualizacoes.xml",
      "toolbar_pin": "force_pinned"
    }
  },
  "3rdparty": {
    "extensions": {
      "emejdjcechjpoifokdmdhklnlgcjpjjh": {
        "CatalogoAprovado": ["gov.br", "google.com", "microsoft.com"],
        "ColetaSaas": true,
        "AvisoNaoAprovado": false,
        "ContatoEncarregado": { "Email": "dpo@prefeitura.exemplo.gov.br", "Telefone": "+55 31 0000-0000" }
      }
    }
  }
}
```

   A política mais antiga `ExtensionInstallForcelist` (`"id;update_url"`) faz o mesmo sem as opções: [politicas/chromium-forcelist.json](politicas/chromium-forcelist.json). Não use as duas para a mesma extensão.
3. Instale o manifesto do host nativo [politicas/br.beta.agente.chromium.json](politicas/br.beta.agente.chromium.json) em `/etc/chromium/native-messaging-hosts/br.beta.agente.json`. O `allowed_origins` deve conter o ID da extensão (sem curinga). O caminho `path` é do binário de ponte do BETA Agente, a definir pelo agente.
4. Confira em `chrome://policy` e `chrome://extensions`. Chrome e Edge no Windows usam a mesma política por GPO/Intune, e o manifesto do host entra por chave de registro (`HKLM\SOFTWARE\Google\Chrome\NativeMessagingHosts\br.beta.agente`). Pelo que a documentação do Chrome indica (não verificado aqui), nesses navegadores a instalação forçada fora da loja só vale em máquinas gerenciadas; a alternativa é publicar na Chrome Web Store como não listada.

### Firefox ESR

1. O Firefox exige extensão **assinada**. Envie o pacote à AMO como "não listada" (o ID `saas@beta.alicerce` está em `browser_specific_settings.gecko.id`) e hospede o `.xpi` assinado.
2. Grave [politicas/firefox-policies.json](politicas/firefox-policies.json) em `/etc/firefox/policies/policies.json` (ou em `distribution/policies.json` da instalação). `force_installed` impede a remoção; `3rdparty.Extensions` alimenta o `storage.managed`:

```json
{
  "policies": {
    "ExtensionSettings": {
      "saas@beta.alicerce": {
        "installation_mode": "force_installed",
        "install_url": "https://extensoes.exemplo.gov.br/beta-saas/beta-saas-0.1.0.xpi",
        "private_browsing": true
      }
    },
    "3rdparty": {
      "Extensions": {
        "saas@beta.alicerce": {
          "CatalogoAprovado": ["gov.br", "google.com", "microsoft.com"],
          "ColetaSaas": true,
          "AvisoNaoAprovado": false,
          "ContatoEncarregado": { "Email": "dpo@prefeitura.exemplo.gov.br", "Telefone": "+55 31 0000-0000" }
        }
      }
    }
  }
}
```

3. Host nativo: [politicas/br.beta.agente.firefox.json](politicas/br.beta.agente.firefox.json) em `/usr/lib/mozilla/native-messaging-hosts/br.beta.agente.json`. No Firefox o campo é `allowed_extensions` (ID), não `allowed_origins`.
4. `data_collection_permissions` do manifesto declara `websiteActivity` como dado obrigatório, como o Firefox pede a extensões novas.
5. O Firefox não aceita `background.service_worker`; o manifesto traz também `background.scripts` (página de eventos). O Chromium usa o service worker e ignora `scripts`.

## Limites do Manifest V3 que moldaram o desenho

- O service worker é encerrado após cerca de 30 s ocioso. Por isso nada fica em variável: contadores, fila e estado ficam em `storage.local`/`storage.session`, e as escritas são serializadas. O ciclo (fechar janelas, reenviar) roda por `chrome.alarms` a cada minuto.
- `webNavigation` só informa o destino final de redirecionamentos do servidor. Para ver o salto até o provedor de login, a extensão observa `webRequest.onBeforeRequest` (somente leitura, permitido no MV3) em quadros de topo.
- Redirecionamentos SAML por POST não mostram `SAMLRequest` na URL. Eles só são reconhecidos quando o caminho é típico (`/saml`, `/adfs/ls`, `/protocol/saml`); outros caem em "não detectado".
- Login sem envio de formulário (SPA que usa `fetch` com Enter) não dispara o evento `submit`; não é detectado. Aceitamos esse limite para não observar teclas.
- `nativeMessaging` só funciona no service worker e em páginas da extensão, não em content scripts. O content script manda o fato ao worker, que valida `sender.id`, aba e forma da mensagem antes de usar. O `sendNativeMessage` abre um processo do host por mensagem; para volume alto o agente pode oferecer `connectNative`.
- `storage.managed` exige esquema JSON válido (sem `additionalProperties` no topo) e o Chromium só publica valores que o respeitam.
- `cookies` e `identity` não são necessários e ficam fora de propósito: fora do escopo de minimização.

## Pesquisa: como a Torii e similares descobrem SaaS

A Torii descreve que a extensão analisa localmente e registra, ao detectar um SaaS, apenas o identificador do usuário Torii e o tempo/visita no app, sem cookies nem credenciais ([Torii: extensão](https://www.toriihq.com/extension), [introdução](https://support.toriihq.com/hc/en-us/articles/5145912885403-Introduction-to-Torii-Browser-Extension)). Ela atua como uma das fontes de descoberta, ao lado de integrações de API, SSO e financeiro ([Discover Your SaaS Stack](https://support.toriihq.com/hc/en-us/articles/4551058926491-Discover-Your-SaaS-Stack)). A principal diferença desta PoC: a Torii associa o evento a um usuário; aqui **nunca** há usuário, e a agregação é por janela. A página de documentação do desenvolvedor da Torii e o artigo de suporte "Browser Extension Communication" não puderam ser lidos por completo (404 e 403), então o detalhe de campos enviados vem só das páginas acima.

Fontes primárias dos limites técnicos: [Native messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging), [Manifest storage / managed_schema](https://developer.chrome.com/docs/extensions/reference/manifest/storage), [MDN browser_specific_settings](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/manifest.json/browser_specific_settings), [Firefox policy templates](https://mozilla.github.io/policy-templates/).

## Public Suffix List

[`src/psl-data.js`](src/psl-data.js) é gerado de <https://publicsuffix.org/list/public_suffix_list.dat> pelo script [ferramentas/gerar-psl.mjs](ferramentas/gerar-psl.mjs), que registra versão, commit e sha256 no cabeçalho. Licença **MPL-2.0** (conferida no [LICENSE do repositório publicsuffix/list](https://github.com/publicsuffix/list/blob/master/LICENSE) e no cabeçalho do próprio arquivo); cópia em [licencas/PSL-MPL-2.0.txt](licencas/PSL-MPL-2.0.txt). Os dados são redistribuídos sem alteração de conteúdo (só convertidos a JS e a punycode). Inclui a seção privada, então `usuario.github.io` conta como domínio próprio. Para atualizar: `node ferramentas/gerar-psl.mjs` e rodar os testes.

## Testes

- Unitários, sem rede, para o `make test`: `sh testar.sh` (Node 20 ou mais novo; sem dependências).
- Integração com Chromium headless em contêiner Debian 13 (Docker): `sh teste-integracao/rodar.sh`. Variáveis: `BETA_EXT_IMAGEM`, `BETA_EXT_PLATAFORMA` (por exemplo `linux/amd64`). Usa só `python3-websocket` (LGPL) para falar CDP, um servidor HTTPS local e um host nativo falso ([teste-integracao/host_falso.py](teste-integracao/host_falso.py)).

Resultados em [RESULTADOS.md](RESULTADOS.md).

## Ajustes sugeridos ao contrato `beta.telemetria/v1` (para o dono, `gestao/agente-beta`)

1. Responder `{"v":1,"ok":true}` à op `eventos`. Sem isso a extensão não sabe se pode apagar da fila.
2. Aceitar `aprovado` (booleano) em `dados` de `saas.*`, ou dizer que o backend calcula e a extensão deve omitir.
3. Definir a deduplicação: se o envio chegar ao agente mas a resposta se perder, a extensão reenvia e o evento duplica. Um campo `seq` ou o par (`dominio`, `janela_inicio`, `metodo`) como chave natural resolve.
