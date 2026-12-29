# Licença MIT para o código e CC BY 4.0 para o conteúdo

- **Domínio:** produto
- **Data:** 2026-12-28
- **Status:** Aceito
- **Fontes:** issue #13 (fundacaobeta/distro-estacao-beta), decisão do dono em 28/12/2026

## Contexto
A licença do código era a pendência T9 da release 0.1.0, e o OpenSSF Scorecard marcava License = 0 por falta de arquivo de licença. Havia a recomendação de AGPL para os servidores. Os projetos próprios estavam `UNLICENSED` nos manifestos.

## Decisão
- O código próprio do repositório (código, scripts, configuração) usa **MIT**, a mesma licença do projeto Orca (`gh api repos/stablyai/orca --jq .license.spdx_id` = MIT). Texto em `LICENSE`.
- As imagens geradas, as ilustrações e os textos dos sites e da documentação usam **CC BY 4.0**. Texto em `LICENSE-CONTEUDO`.
- Um único regime para o código próprio. Isso substitui a recomendação de AGPL nos servidores.
- Componentes de terceiros mantêm a própria licença; o repositório só os integra. Escopo detalhado em [LICENCAS](../../LICENCAS.md).
- Contribuições entram sob essas mesmas licenças.

## Status
Aceito. Decisão do dono. O parecer jurídico segue na issue #94 e não faz parte desta decisão.

## Consequências
- Sem copyleft nos servidores. O dono aceita o risco de reuso proprietário do código.
- Quando um componente de terceiros é AGPL (por exemplo o Wazuh, `seguranca/wazuh-5-agpl`), vale a licença dele e as obrigações dela.
- Compatível com o custo zero (`produto/custo-zero-de-licenca`): MIT e CC BY 4.0 não geram custo.
- O Scorecard passa a achar o arquivo de licença; a nota nova só se mede no GitHub.
