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
Aceito (decisão do dono, 17/12/2026). As decisões T34, T36 e T37 desta ADR são Aceito (delegado) em 17/12/2026, e o dono pode revê-las a qualquer momento.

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
- **Força bruta por agregação (rodada 6).** A regra Sigma com `count() by` continua falhando na 5.0. A agregação passa para um monitor de agregação do Alerting do indexador, que conta os achados por IP de origem e chama a resposta ativa. No laboratório, 1 e 2 falhas não bloquearam e 8 bloquearam, no SSH e no Keycloak. O custo é um monitor por gatilho, fora do conteúdo Sigma, mantido por `lab/deteccao/wazuh5/resposta5.py`.
- **Latência.** Detector e monitor aceitam intervalo em segundos. Com 10 s e o polling de resposta ativa do manager em 5 s, o bloqueio saiu 39 a 65 s depois da primeira falha, contra 57 a 81 s com 20 s e o polling padrão de 30 s. O polling só muda num arquivo do pacote. A CPU média do servidor ficou entre 2 % e 6 % de 10 núcleos nas três configurações, e a RAM não mudou.
- **Memória na prática.** Com outras frentes na mesma VM de 7,7 GiB, o indexador foi morto 7 vezes em cerca de 40 min pelo OOM da VM. Ele ficou estável com heap de 768 MiB, os detectores pré-empacotados desligados e a API do manager parada: 2,1 GiB no contêiner. O porte P continua dependendo do manager do consórcio.
- **Conteúdo sem rede.** O conteúdo padrão vem empacotado no indexador e carrega sem rede (`update?offline=true`), desde que `update_on_demand` fique ligado. Com ele desligado, um indexador novo não tem regras.
- **Feed de CVE.** O feed vem do próprio indexador. O pacote traz um snapshot de 165 MB que vira 4,3 GB, e a 5.0 não tem opção de feed reduzido nem de espelho. O detector de vulnerabilidades fica desligado.
- **Decisões delegadas de 17/12/2026 (T34, T36, T37):**
  - **T34:** a lista fechada troca o `block-ip` pelo `beta-nft-drop`. É um conjunto nftables com prazo no kernel, que sobrevive ao reinício do agente.
  - **T36:** detector e monitor rodam a cada 20 s, com o polling padrão do manager. O bloqueio sai 57 a 81 s depois da última falha. O `cluster.json` do pacote não é remendado: o remendo daria 39 a 46 s, mas teria de ser refeito a cada atualização.
  - **T37:** o detector de vulnerabilidades do Wazuh fica desligado. A 5.0 não aceita espelho nem feed reduzido, e o feed passa de 4 GB. As vulnerabilidades das imagens e dos pacotes da Beta vêm do Grype na cadeia (`ci/cadeia`). As do parque vêm do inventário do BETA Control.

