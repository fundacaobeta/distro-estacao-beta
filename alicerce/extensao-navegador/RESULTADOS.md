# Resultados dos testes

Data: 2026-12-15. Máquina: macOS arm64 com Node 24.18; contêiner Debian 13 (arm64 nativo) com Chromium 156.0.8078.149.

## Rodado e aprovado

| Verificação | Comando | Resultado |
|---|---|---|
| Unitários (eTLD+1, agregação, OAuth/SAML, catálogo, config, fila, privacidade) | `sh testar.sh` | 26 testes, 26 aprovados |
| JSON do manifesto e do esquema da política | `sh testar.sh` | válidos |
| Integração: Chromium headless + extensão carregada com `--load-extension` + servidor HTTPS local + host nativo falso | `sh teste-integracao/rodar.sh` | 35 verificações, 0 falhas (última execução) |
| Arquivos de `politicas/` | `json.load` em cada um | JSON válido (não aplicados em um navegador) |

O que a integração cobre (cada item é uma verificação do script `teste-integracao/teste.py`):

- Fase A, sem host: os eventos ficam na fila local (6 eventos), o estado indica host ausente e nada chega ao host.
- Fase B, host instalado em `NativeMessagingHosts` do perfil: a extensão pede `op config`, reenvia a fila (limite de 256 por mensagem, `v=1`, chamada pela origem `chrome-extension://<id>`), e a fila esvazia depois da confirmação.
  - Uso contado por eTLD+1: `exemplo.test`, `prefeitura.gov.br` (regra `gov.br` da PSL), `google.com` (de `accounts.google.com`). O IP `127.0.0.1` é ignorado.
  - Login por senha (formulário com `input[type=password]` preenchido e enviado), OAuth (redirecionamento 302 até `accounts.google.com/o/oauth2/...`, atribuído ao serviço de origem pelo `redirect_uri`) e `sso` (302 até `/protocol/openid-connect/` do Keycloak, atribuído pela aba de origem).
  - Com o catálogo do agente, eventos novos saem com `aprovado` verdadeiro para `exemplo.test` e falso para `prefeitura.gov.br`.
- Fase C, política em `/etc/chromium/policies/managed` (chave `3rdparty`): `storage.managed` entrega os valores (o esquema foi aceito); o aviso aparece em domínio não aprovado e não aparece em domínio aprovado.
- Fase D: com `ColetaSaas=false` nada do domínio visitado é enviado.
- Privacidade: o log inteiro do host (todas as mensagens) não contém a senha digitada, o nome de usuário digitado, o `state` do OAuth, o título da página, caminhos (`/login`, `/entrar`, `/realms`, `/o/oauth2`), `client_id`, `https:`, `?` nem `#`. Todos os eventos só têm os campos do contrato (mais `aprovado`).

## Limites e o que não foi verificado

- **Firefox: nada foi executado.** O manifesto (`background.scripts`, `gecko.id`, `data_collection_permissions`) e `politicas/firefox-policies.json` seguem a documentação da Mozilla, mas não foram carregados no Firefox ESR `[humano]`.
- **Instalação forçada por política (CRX, `update_url`, `ExtensionSettings`) não foi testada.** O teste carregou a extensão por `--load-extension` e usou a política só para `3rdparty` (configuração). O CRX assinado e o servidor de atualização ainda não existem `[humano]`.
- A chave do `manifest.json` é de PoC e o par privado foi descartado; o ID `emejdjcechjpoifokdmdhklnlgcjpjjh` muda em produção.
- O host nativo é falso (Python). O **BETA Agente real** (Rust, `alicerce/agente/`) não foi usado; a compatibilidade com ele depende do contrato (ver ajustes no README).
- Detecção de login: não cobre SAML por POST com caminho incomum, login em SPA sem evento `submit`, nem gerenciadores de senha que enviam por `fetch`. Não há medição de acerto em sites reais; só as páginas simuladas.
- Edge, Chrome e Windows: não testados.
- Desempenho e consumo de memória não foram medidos. Armazenamento: fila limitada a 2000 eventos.
- Instabilidade encontrada e corrigida: em 1 de 4 execuções iniciais, uma contagem de `exemplo.test` veio menor (2 em vez de 3). A hipótese é que o teste navegava antes de o módulo do service worker terminar de carregar. O teste passou a esperar `__beta` existir, e depois disso 8 execuções seguidas passaram (6 no ciclo de correção, mais a final). A causa não foi provada; se a oscilação voltar, investigar perda de evento na partida a frio do service worker.
- Imagem Docker criada: `beta-ext-teste:1` (1,22 GB), dentro do orçamento. Contêineres usam `--rm` e nome `beta-ext-teste-<pid>`.
