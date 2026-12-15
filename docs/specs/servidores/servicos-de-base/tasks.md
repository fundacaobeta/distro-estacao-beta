# Tarefas — servidores/servicos-de-base

## Fase 0: prova de conceito e medição
- [ ] T1 Subir em VM, a partir de um `tenant.yaml` de laboratório, Samba, CUPS, Kea, Zot e restic. Resultado: os serviços respondem e há um registro do tempo total de subida.
- [ ] T2 Conferir na fonte primária as licenças de todos os componentes do plano. Resultado: tabela com licença e link, sem nenhum componente pago.
- [ ] T3 Medir RAM, CPU e disco de cada serviço ocioso e com 50 estações simuladas. Resultado: números por porte para o appliance da Beta.
- [ ] T4 `[humano]` Levantar no inventário de Betim os 3 modelos de impressora mais comuns e 1 modelo legado. Resultado: lista com modelo, protocolo e driver.

## Fase 1: serviços
- [ ] T5 Módulo de arquivos: pastas por grupo `sec-*`, cotas e snapshots expostos como versões anteriores. Resultado: CA1 aprovado.
- [ ] T6 Módulo de impressão: filas por setor no CUPS, com IPP Everywhere e driver legado no servidor. Resultado: CA2 aprovado com os modelos de T4.
- [ ] T7 Módulo de DHCP em modo proxy, com opções de boot, e checagem de outro DHCP ativo. Resultado: uma máquina de teste recebe as opções sem conflito.
- [ ] T8 Implantação: iPXE e HTTP boot servindo a imagem e o manifesto. Resultado: CA3 aprovado.
- [ ] T9 Espelho: Zot para imagens e espelho de pacotes da base escolhida, com sincronização noturna. Resultado: CA4 aprovado.

## Fase 2: backup e operação
- [ ] T10 Backup 3-2-1 com restic, pgBackRest e snapshots, com destino remoto cifrado e cópia imutável no porte M. Resultado: backups diários sem erro por 7 dias.
- [ ] T11 Teste de restauração em CI: destruir e recriar o tenant de laboratório. Resultado: CA5 aprovado e tempo de recuperação registrado.
- [ ] T12 Alertas mínimos por serviço na pilha de monitoramento. Resultado: CA6 aprovado.
- [ ] T13 Procedimento de atualização com snapshot e rollback. Resultado: CA8 aprovado.
- [ ] T14 Comando único que sobe todos os serviços a partir do `tenant.yaml`. Resultado: CA7 aprovado.

## Fase 3: decisões
- [ ] T15 `[humano]` Dono decide as metas de RPO e RTO por porte e quem paga o armazenamento remoto (pergunta 1).
- [ ] T16 `[humano]` Dono decide o modo de DHCP padrão (pergunta 2) e a ferramenta de implantação (pergunta 4).
- [ ] T17 Registrar as decisões como ADRs em `docs/adr/servidores/`.
