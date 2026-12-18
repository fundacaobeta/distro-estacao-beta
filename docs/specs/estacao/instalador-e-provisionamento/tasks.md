# Tarefas — estacao/instalador-e-provisionamento

## Fase 0: prova de conceito

- [ ] T1 Escrever o `beta-probe` e testar em VMs com hardware simulado. Resultado: JSON de inventário correto em seis perfis de VM.
- [ ] T2 Especificar o manifesto (campos, assinatura, versionamento). Resultado: documento e JSON Schema no repositório.
- [ ] T3 Escrever o `beta-plan` com a regra de seleção de edição. Resultado: 2 GB e 3 GB dão Lite, 8 GB com aceleração dá Comum, sem GL por hardware dá Lite.
- [ ] T4 Protótipo de instalação sem interação com o instalador nativo da base candidata, lendo o manifesto. Resultado: VM instalada sem tocar no teclado. *Parcial (16/12):* bootc em arquivo de imagem dentro de contêiner e preseed gerado e conferido, sem boot real.
- [ ] T5 Protótipo do `beta-firstboot` com ingresso por credencial temporária fictícia. Resultado: VM entra e sai do ambiente de teste de identidade sem segredo na mídia. *Parcial (16/12):* o `beta-firstboot` valida o manifesto e aplica a política, mas ainda faltam a identidade e a credencial temporária.
- [ ] T6 [humano] Dono responde as perguntas do manifesto, do piloto e da forma de entrega da máquina vendida. Resultado: comentário "Decisão do dono" nas #10 e #22.

## Fase 1: instalador e perfis

- [ ] T7 Implementar a pergunta de uso e a gravação do perfil no inventário. Resultado: perfil gravado no inventário de teste.
- [ ] T8 Implementar o pré-cadastro (série para perfil) e o teste de equivalência de hash. Resultado: mesmo hash nas duas vias.
- [ ] T9 Implementar os seis perfis iniciais como configuração no repositório do tenant de teste, usando o contrato de `gestao/configuracao-como-codigo`. Resultado: seis pacotes de perfil versionados.
- [ ] T10 Implementar a troca de perfil via `gestao/beta-control-uem` com auditoria. Resultado: troca sem reinstalar e evento na auditoria.
- [ ] T11b Implementar a edição Escolar no `beta-plan` (uso escola ou laboratório gera `edicao: escolar`, com DNS restrito). Resultado: VM resolve DNS pelo filtro restrito.
- [x] T11c Escolher a Workstation no motor de decisão e repassar `--edicao workstation --perfil` no firstboot e no motor (R17, CA14). Fechar o furo de `--userns permitir` fora da Workstation de desenvolvimento (R18, CA15). Resultado: testes de `decisao`, `firstboot`, `motor` e `politicas` verdes; falta a prova em VM (`[humano]`).
- [ ] T11 Implementar o forçar edição com token técnico e justificativa. Resultado: registro do motivo na auditoria.

## Fase 2: segurança e rede

- [ ] T12 Escrever o modelo de ameaça do token e do DHCP falso. Resultado: documento com mitigações e testes.
- [ ] T13 Implementar emissão, uso único e revogação do token em conjunto com `identidade/servidor-de-identidade`. Resultado: token reutilizado é recusado em teste.
- [ ] T14 Implementar a verificação de assinatura do manifesto. Resultado: manifesto adulterado é recusado.
- [ ] T15 Montar o servidor de implantação local (PXE ou HTTP boot, espelho, cache) em VM. Resultado: instalação sem internet concluída.
- [ ] T16 Incluir o firmware de Wi-Fi na mídia. Resultado: instalação em VM sem Ethernet com adaptador passthrough, ou documentada como não testada.
- [ ] T17 Adicionar varredura de segredos na CI da ISO e do manifesto. Resultado: CI vermelha com um segredo plantado.

## Fase 3: OEM, acessibilidade e piloto

- [ ] T18 [humano] Preparar uma máquina física selada e executar o primeiro boot no órgão piloto. Resultado: máquina concluída com credencial temporária.
- [ ] T19 Implementar o reset para imagem padrão. Resultado: máquina volta ao estado do tenant sem senha de administrador na mídia.
- [ ] T20 Teste de acessibilidade do instalador com leitor de tela. Resultado: roteiro concluído sem ajuda visual.
- [ ] T21 [humano] Teste com usuário real de leitor de tela. Resultado: relatório.
- [ ] T22 [humano] Piloto técnico em um órgão, antes da primeira onda Alpha: pendrive e PXE, uma máquina OEM. Resultado: relatório de intervenções manuais e tempo por máquina.
- [ ] T23 Calibrar o limiar de "CPU muito antiga" com o inventário de `laboratorio/laboratorio-e-benchmarks`. Resultado: limiar registrado na regra de seleção.
