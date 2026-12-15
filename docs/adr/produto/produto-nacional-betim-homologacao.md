# Produto nacional com Betim como ambiente de homologação

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #1, #13, #36 (fundacaobeta/distro-estacao-beta)

## Contexto
A Fundação Beta quer oferecer o sistema operacional e o ecossistema a todo o setor público brasileiro: escolas, prefeituras, estados, órgãos federais e consórcios (#1, #13). A Prefeitura de Betim tem mais de 7 mil máquinas, com hardware muito variado, e é o primeiro parque disponível.

## Decisão
A Estação Beta nasce como **produto nacional da Fundação Beta**, e Betim é o **ambiente de homologação**. Nenhuma função essencial pode depender de um serviço exclusivo de Betim. A homologação segue em ondas: Alpha com 20 a 50 máquinas representativas, Beta com 200 a 500 em Betim, e versão 1.0 replicável com kit para um segundo município. **Amostragem da homologação (decisão do dono, pergunta 6b):** a fase Alpha cobre a prefeitura inteira, em ondas sorteadas e estratificadas por perfil de hardware (CPU, RAM, disco, GPU e periféricos), em vez de escolher secretarias.

## Status
Aceito.

## Consequências
- Toda configuração específica de Betim vive no repositório do tenant de Betim, e não no núcleo (`gestao/tudo-como-codigo`).
- Critérios de saída de cada onda precisam ser objetivos: compatibilidade, segurança, atualização recuperável e suporte.
- Um segundo município com identidade e infraestrutura diferentes é condição para a 1.0.
- O inventário de hardware de Betim é pré-requisito para sortear as ondas.
