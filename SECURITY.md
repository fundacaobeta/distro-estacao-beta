# Política de segurança

## Como reportar uma vulnerabilidade
Não abra issue pública nem PR com detalhes de uma vulnerabilidade.

Use o canal privado do GitHub: aba **Security**, botão **Report a vulnerability**
(https://github.com/fundacaobeta/distro-estacao-beta/security/advisories/new).
O relato fica visível só para quem mantém o repositório.

Inclua o componente (por exemplo `alicerce/agente`, `estacao/imagens/debian`), a versão ou o commit,
os passos para reproduzir e o impacto que você enxerga. Não inclua credenciais reais nem dados pessoais.

## O que esperar
- Confirmação de recebimento em até 5 dias úteis.
- Primeira avaliação (aceito, em análise ou fora de escopo) em até 15 dias corridos.
- Correção ou mitigação publicada em até 90 dias, prazo contado do recebimento. Casos graves têm prioridade.
- A divulgação é combinada com quem reportou. Registramos o crédito, se a pessoa quiser.

## Versões suportadas
O projeto está em pré-1.0. A correção entra na branch `main` e na última tag assinada do núcleo.

## Escopo
Dentro do escopo: código, imagens, políticas e pacotes deste repositório.
Fora do escopo: vulnerabilidades em projetos de terceiros que usamos (reporte ao projeto de origem; avise-nos para atualizarmos) e o laboratório (`lab/`), que roda só em ambiente isolado.
