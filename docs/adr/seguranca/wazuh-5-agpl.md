# Aceitar o Wazuh 5.x com o motor em AGPL-3.0

- **Domínio:** seguranca
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issues #41, #48 e #81; `pesquisa/componentes/licencas.yaml`

## Contexto
O Wazuh v5.0.0, de 15/12/2026, passou o motor para AGPL-3.0, com bibliotecas em GPL-2.0 ou AGPL-3.0. Antes ele era GPL-2.0. A AGPL obriga a publicar o fonte de uma versão modificada oferecida por rede.

## Decisão
A Beta adota o **Wazuh 5.x**. Toda modificação própria é publicada como contribuição upstream ou num fork público.

## Status
Aceito (decisão do dono, 17/12/2026).

## Confirmação com as regressões medidas
Em 17/12/2026 o laboratório (`lab/deteccao`, Rodada 5) mostrou que, contra a 4.14, a 5.0:
- tem alerta em 23 a 73 s, contra 0,1 a 4,5 s;
- não tem a agregação por contagem das regras de força bruta (Sigma `count() by` com erro);
- precisa de 3,3 a 3,5 GiB por causa do indexador obrigatório.

O coordenador recomendou manter a 4.14 por ora. **O dono confirmou a 5.x mesmo assim** ("wazuh 5"). As regressões viram trabalho: portar a força bruta, reduzir a latência e garantir que a resposta ativa não bloqueie com uma única falha.

## Consequências
- A operação gerenciada pode oferecer o Wazuh por rede sem risco, desde que não haja patch fechado.
- O Wazuh entra na lista de componentes com mudança recente de licença, que o risco #48 acompanha.
- **Indexador obrigatório.** Na 5.x o manager envia os eventos direto ao Wazuh Indexer e a detecção roda nele (Security Analytics). O arranjo de manager sem indexador, que a 4.x permitia com cerca de 470 MiB, deixa de existir. Medido em laboratório (`lab/deteccao`, 5.0.0 arm64, 1 agente): 3,5 GiB no contêiner com indexador e manager, heap do indexador de 1,5 GiB (com 1 GiB, o indexador estourou a memória). Isso pesa no porte P, que deve usar o manager do consórcio.
- **Regras em YAML e Sigma.** A 5.x não carrega decoders e regras 4.x. Decoder passa a ser YAML do motor novo e regra passa a ser Sigma, publicados pela API do Content Manager em espaços (draft, test, custom). O conteúdo da Beta foi portado para `estacao/politicas/eventos/wazuh5/` e testado no `logtest` da 5.0; as versões 4.x ficam até a 5.x entrar em produção. A resposta ativa passa a ser configuração no indexador mais monitor sobre os achados; `firewall-drop` vira `block-ip`.
- **Telemetria e nuvem.** O Content Manager envia um ping diário à Wazuh CTI (UUID do cluster e versão) e busca conteúdo nela a cada 60 minutos. Os dois desligam no `opensearch.yml` (`plugins.content_manager.telemetry.enabled` e `catalog.update_on_*`), e o Wazuh 5.0 funcionou sem saída para a internet com isso desligado. O feed de vulnerabilidades também vem da CTI e ocupou 8,7 GB; sem espelho, fica desligado. O encarregado revisa o que sobra (`[humano]`).
