# BETA Agente próprio em Rust para Windows, Linux e macOS

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #54, #55, #9 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu que haverá um agente próprio de coleta, escrito em Rust, rodando em Windows, Linux e macOS, com telemetria de todo o parque e integrado a uma extensão de navegador. Antes, a proposta era usar só osquery e Wazuh, com no máximo 2 agentes residentes (#55). A medição de #60 deu 20 MB para o osquery e 26 MB para o Wazuh.

## Decisão
A Beta desenvolve o **BETA Agente** em Rust, com um único código-fonte e um único pacote por sistema (Windows, Linux e macOS), que entrega dois binários (`beta-agente` e `beta-agente-host`), e baixo consumo. Ele é o **agente principal** da estação: coleta inventário, estado de conformidade e telemetria; faz de host para mensagens nativas da extensão de navegador; guarda os eventos localmente quando está sem rede; e envia com autenticação mútua. Esta é uma exceção justificada a `produto/desenvolver-o-minimo`: nenhum projeto livre junta descoberta de SaaS pelo navegador e telemetria unificada nos três sistemas com o orçamento de memória de máquinas de 2 GB.

## Status
Aceito.

## Consequências
- **Proposto:** o BETA Agente substitui o osquery como agente residente, e o Wazuh vira o segundo agente (segurança e detecção) na Comum, o que mantém o limite de 2 agentes. Até a medição T3 o osquery continua, e a Comum tem o BETA Agente e o osquery (`gestao/limite-de-dois-agentes-residentes`). A medição define a meta de RAM.
- **Dois binários por sistema:** "um único binário" quer dizer um único código-fonte e um único pacote por sistema. Ele entrega `beta-agente` (daemon) e `beta-agente-host` (ponte de mensagens nativas da extensão), como descreve `alicerce/agente/README.md`. A decisão não muda.
- **Contrato:** o evento `beta.telemetria/v1` e o protocolo de mensagens nativas são definidos em `gestao/agente-beta`. A extensão e o backend só consomem.
- **Custo obrigatório aceito:** distribuir no macOS exige assinatura e notarização (Apple Developer Program, `produto/custo-zero-de-licenca`). No Windows, a assinatura de código pode ter custo, a confirmar.
- **Manutenção:** o agente passa a ser código da Beta, com atualização própria, CI multiplataforma e responsabilidade de segurança. Com a equipe mínima, o escopo precisa ficar pequeno.
