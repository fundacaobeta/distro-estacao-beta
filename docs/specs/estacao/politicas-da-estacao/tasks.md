# Tarefas — estacao/politicas-da-estacao

## Fase 0: prova de conceito

- [ ] T1 Escrever a primeira versão do guia "do GPO ao Linux" a partir da tabela de equivalência da #5. Resultado: tabela com categoria, mecanismo, arquivo, como travar e como auditar.
- [ ] T2 Validar a sintaxe de bloqueio no Plasma (kconfig `[$i]` e Kiosk) e no Xfce na versão da imagem de teste. Resultado: cada linha da tabela marcada como "confere" ou "não confere".
- [ ] T3 PoC das cinco políticas (papel de parede travado, bloqueio de tela, USB de armazenamento só leitura e exceção por grupo, elevação polkit de rede, AC interna) em VM. Resultado: testes verdes e usuário comum sem conseguir desfazer.
- [ ] T4 PoC do perfil por grupo no login (dconf ou equivalente). Resultado: dois usuários de grupos diferentes com perfis diferentes.
- [ ] T5 PoC com `samba-gpupdate` em AD de teste (`--rsop`, `--unapply`, `--force`). Resultado: tabela de categorias confirmadas ou não, incluindo navegador, firewall e impressora.
- [ ] T6 [humano] Montar o AD de teste e fornecer acesso. Resultado: domínio de teste acessível pelo agente.

## Fase 1: renderizadores e reação

- [ ] T7 Implementar o renderizador de dconf/kconfig/xfconf (um desktop primeiro). Resultado: arquivos gerados a partir de um pacote de teste.
- [ ] T8 Implementar os renderizadores de polkit, sudoers, USBGuard, nftables e CUPS. Resultado: arquivos gerados e validados por ferramenta (`visudo -c`, `nft -c`, `usbguard`).
- [ ] T9 Implementar os renderizadores de certificados e de pastas de rede. Resultado: AC interna instalada e pasta de rede montada em VM.
- [ ] T10 Implementar as três classes de reação. Resultado: três itens por classe testados com resultado esperado.
- [ ] T11 Implementar o teste de unicidade e de conflito entre fontes (Git e GPO). Resultado: GPO afrouxando USB não muda o resultado.

## Fase 2: auditoria e reversão

- [ ] T12 Implementar o relatório da estação com hash do pacote e itens alterados. Resultado: alteração manual aparece no relatório.
- [ ] T13 Implementar a reversão de pacote. Resultado: estado anterior restaurado nas cinco políticas.
- [ ] T14 Definir o limite do `reverter` por perfil e testar o caso de saúde. Resultado: sessão com documento aberto não é fechada.
- [ ] T15 [humano] Revisão do guia por administrador vindo de AD. Resultado: ajustes registrados.
- [ ] T16 [humano] Dono responde as perguntas de fonte única, reação padrão e abstração de desktop. Resultado: comentário "Decisão do dono" na #5.

## Fase 3: segundo desktop e piloto

- [ ] T17 Estender os renderizadores ao segundo desktop depois da decisão de `estacao/edicoes-e-ambiente-grafico`. Resultado: mesmas cinco políticas nas duas sessões.
- [ ] T18 Rodar as políticas na primeira onda da homologação Alpha. Resultado: relatório de conformidade da onda.
