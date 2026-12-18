# O limite de 2 agentes residentes continua: BETA Agente e osquery, sem Wazuh na Comum até a T3

- **Domínio:** gestao
- **Data:** 2026-12-18
- **Status:** Aceito (delegado)
- **Fontes:** achado N01 de `lab/resultados/avaliacoes/2026-12-18-consistencia.md`; ADRs `gestao/agente-beta-em-rust`, `gestao/osquery-ate-a-medicao-t3`, `gestao/fleet-free-compilado-pela-beta`; decisão D37 delegada

## Contexto
O limite de no máximo 2 agentes residentes por estação Linux (#55) foi escrito para osquery e Wazuh. Depois entraram o BETA Agente, que é o agente principal da estação (`gestao/agente-beta-em-rust`, Aceito), e o painel Fleet Free, cujo agente é o fleetd/orbit. Como o osquery continua até a medição T3 (`gestao/osquery-ate-a-medicao-t3`), a Comum teria osquery, Wazuh e BETA Agente, três residentes.

## Decisão
1. **O limite de 2 agentes residentes continua** em toda estação Linux.
2. **Lite e Comum rodam BETA Agente e osquery**, até a medição T3. O agente do Wazuh **só entra na Comum se a T3 retirar o osquery** (o BETA Agente passa a ser a fonte de inventário). Na Lite o Wazuh segue não instalado.
3. **O fleetd/orbit conta como parte do osquery, não como residente extra.** É o pacote do painel Fleet Free que supervisiona o `osqueryd` e o atualiza, e faz o papel do "agente de observação". Os processos dele entram na soma de RAM (orbit mais `osqueryd`), mas não somam um terceiro agente à contagem. Se o painel for o OpenUEM, o agente do OpenUEM ocupa o lugar do osquery e a mesma conta vale.
4. **Terceiro agente** só por ADR com medição, como já dizia o plano de `gestao/beta-control-uem`.

## Status
Aceito (delegado). Decisão tomada em 18/12/2026 pelo coordenador, por delegação do dono. O dono pode revê-la a qualquer momento.

## Consequências
- A soma de referência da Comum deixa de ser osquery 20 MB mais Wazuh 26 MB (46 MB, #60). Passa a ser osquery 20 MB mais BETA Agente (meta de 15 MB em `gestao/agente-beta`, ainda não medida), cerca de 35 MB. Com o agente do Fleet (orbit mais `osqueryd`), a PoC mediu 37 a 63 MB nas leituras seguintes e 99 MB na primeira (`alicerce/control/poc/ESTUDO.md`), o que dá 52 a 78 MB com o BETA Agente e estoura 100 MB só no pico da primeira leitura. A T3 decide.
- Os eventos das travas (`estacao/travas-shadow-ti` R12 e CA8) citam o agente Wazuh. Até a T3, o canal da Comum é o BETA Agente (leitura do journal e do `audit.log`), a confirmar na T3. O Wazuh segue como manager no servidor e como agente onde o perfil de risco o pedir, sem passar de 2 residentes.
- Se a T3 aprovar o BETA Agente no lugar do osquery, esta ADR é substituída por outra que devolve o Wazuh à Comum.
