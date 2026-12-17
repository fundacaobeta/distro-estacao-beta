# Plano — estacao/navegador-gerenciado

## 1. Arquitetura

```
repositório do tenant (gestao/configuracao-como-codigo): camadas núcleo -> esfera -> órgão -> secretaria -> máquina
   |
   v
gerador determinístico (um trecho "navegador" -> arquivos disjuntos)
   |
   v
/etc/chromium/policies/managed/*.json      (políticas, sem repetição entre arquivos)
/etc/chromium/ initial_preferences         (primeira execução; caminho a verificar no pacote)
extensão de tema (ExtensionInstallForcelist) + ManagedBookmarks + HomepageLocation
/etc/estacao-beta/navegador.origem.json    (camada de origem de cada chave)
   |
   v
Chromium upstream da base (sem patch, sem rebuild), atualizado pelo canal da Beta
```

Firefox ESR **não é usado** (decisão do dono, 16/12/2026). Não há `policies.json` nem exceção por perfil.

O gerador, o catálogo de extensões e o teste de comportamento são código novo mínimo. Tudo o mais é configuração sobre o pacote existente.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| Pacote Chromium da base | Navegador padrão | BSD-3 e licenças de terceiros do projeto | Sem patch nem rebuild. Origem do pacote: o repositório da base |
| Políticas gerenciadas do Chromium | Travas e personalização | n/a (formato do upstream) | Lista oficial em chromeenterprise.google/policies |
| `initial_preferences` | Preferências na primeira execução | n/a | Caminho e nome a verificar no pacote da base |
| Extensão de tema da Beta | Identidade visual | A definir pela Fundação, aberta | Instalada à força. Hospedagem a decidir |
| Firefox ESR | Não usado | — | Fora do escopo por decisão do dono |
| Conftest (regras Rego) | Teste estático de duplicidade | Apache-2.0 | Lê JSON |
| Selenium ou Playwright | Teste de `chrome://policy` e `about:policies` | Apache-2.0 | Automação |
| Gerador da Beta | Renderização | Aberta, definida pela Fundação | Código novo mínimo |

Fora: Chromium compilado pela Beta, Ungoogled-Chromium, Chrome com repositório do Google (licença do navegador e repositório de terceiro), qualquer navegador sem política por arquivo.

## 3. Contratos

- **Trecho do esquema da secretaria:** o contrato do esquema é de `gestao/configuracao-como-codigo`. Este plano define só os campos do trecho "navegador" que o gerador consome: `base`, `home`, `favoritos`, `extensoes.permitidas`, `extensoes.forcadas`, `certificados`, `proxy` (`pac` ou `nenhum`), `legado`. Exemplo:
```yaml
navegador:
  base: chromium
  telemetria: desligada      # trava do núcleo
  sincronizacao: desligada   # trava do núcleo
  doh: desligado             # trava do núcleo
  extensoes: { padrao: bloquear-tudo, forcadas: [beta-tema], permitidas: [] }
  home: "https://intranet.exemplo.gov.br"
  proxy: { modo: pac, url: "https://.../proxy.pac" }
  legado: { navegador: perfil-legado, sites: ["sistema.exemplo.gov.br"] }
```
- **Arquivos gerados:** `/etc/chromium/policies/managed/<conjunto>.json` (uma política só em um arquivo) e `/etc/estacao-beta/navegador.origem.json`.
- **Edição Escolar:** o gerador recebe `edicao: escolar` do manifesto (contrato de `estacao/instalador-e-provisionamento`) e aplica a camada mais restrita.
- **Relatório de conformidade:** estado de `chrome://policy` e `about:policies`, no formato de `gestao/inventario-auditoria-lgpd`.

## 4. Decisões

ADRs: `docs/adr/estacao/chromium-navegador-padrao.md` (Chromium padrão), `docs/adr/estacao/navegador-personalizado-sem-fork.md` (personalização sem fork e sem rebuild), `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`.

Escolhas locais:
1. **Gerador único.** O JSON não aceita comentários e o Chromium avisa que política repetida em dois arquivos tem prevalência indefinida. O gerador resolve os dois problemas e grava a origem em arquivo separado.
2. **Tema por extensão forçada e não por patch.** É o que o "sem fork e sem rebuild" permite. Limite: o Chromium upstream mantém seu nome e ícone na barra de tarefas. A personalização cobre tema, página inicial, favoritos e preferências iniciais.
3. **Pacote da base como única origem.** Se o repositório da base atrasar uma correção de segurança, o plano de contingência é decisão do dono (pergunta em aberto), e não um rebuild automático.
4. **Sistema legado.** Sem navegador alternativo. Java e web antigo seguem `aplicativos/compatibilidade-windows` (Wine ou convivência com máquina Windows). IE e ActiveX só em máquina Windows em convivência. Windows remoto e VM não são usados.
5. **Interseção em máquina compartilhada.** É segura por padrão e simples de explicar. A exceção com prazo cobre o usuário legítimo bloqueado.

### Achados do protótipo de certificados e Kerberos (16/12)
- O Chromium canonicaliza o nome do servidor (CNAME) antes de montar o SPN do Kerberos. Com `DisableAuthNegotiateCnameLookup=true`, um alias como `www` falha se `HTTP/www` não existir no KDC. Decisão do dono (17/12/2026): ligar a opção e cadastrar o SPN de cada alias (`estacao/kerberos-spn-sem-cname`). O renderizador do tenant gera a lista de SPN.
- No teste, a primeira requisição de um perfil novo saiu sem Negotiate. Falta confirmar em desktop real `[humano]`.
- O `render.py` parte listas por vírgula e não serve para `AutoSelectCertificateForUrls`, que leva objetos JSON. O protótipo usa `estacao/politicas/certificados/chromium/gerar.py`. Uma das duas ferramentas deve absorver a outra.

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| O pacote Chromium da base atrasa correção de segurança | Estações vulneráveis | Medir o atraso no laboratório. Decisão do dono sobre outra origem do pacote sem rebuild |
| Atualização do Chromium muda ou remove uma política | Política deixa de valer | Teste de `chrome://policy` na CI a cada versão do pacote, no canal de teste |
| Tema por extensão some se a hospedagem cair | Navegador sem identidade | Hospedagem em espelho do tenant, `update_url` redundante, sem impacto de segurança |
| Extensão forçada com `update_url` externa não é aceita no Linux | Tema não instala | Verificar no laboratório antes de fixar a hospedagem |
| Duas políticas duplicadas | Comportamento indefinido | Gerador e teste Conftest |
| Chromium em Snap ou Flatpak ignora `/etc/chromium/policies` | Política não vale | Só deb ou imagem do sistema |
| DoH ligado pelo usuário | Filtro de DNS contornado | `DnsOverHttpsMode` off e travado |
| Endereços do Microsoft 365 mudam | Web app quebra | Lista com dono e teste periódico |

## 6. Estratégia de teste

- **Estático:** JSON válido, UTF-8, sem chave duplicada, nomes de política conferidos contra a lista oficial, unicidade entre arquivos (regra Rego).
- **Aplicação:** VM com a imagem, abrir `chrome://policy` e `about:policies` por automação e comparar com o esperado. O teste falha se houver erro.
- **Comportamento:** cinco tentativas automáticas (página de configuração restrita, extensão fora da lista, mudar a página inicial, site fora do `URLAllowlist` do perfil legado, Kerberos).
- **Matriz de variantes:** núcleo puro, Saúde, Educação, perfil legado, máquina compartilhada, Escolar.
- **Atualização:** o pacote novo do Chromium percorre os canais piloto, teste e estável, com `chrome://policy` verificado em cada um.
- **Memória:** 3 sites de governo (gov.br, PNCP, site da Prefeitura de Betim) em máquina real de 2 GB.
- **Certificados:** VM com AC interna, AC ICP-Brasil e token de teste.
