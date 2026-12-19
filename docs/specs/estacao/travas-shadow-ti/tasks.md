# Tarefas — estacao/travas-shadow-ti

## Fase 0: medição e prova de conceito

- [x] T1 Escrever o threat model resumido com as três ameaças e a detecção de cada uma. Resultado: [modelo-de-ameacas.md](modelo-de-ameacas.md) (atores, ameaças com regra de detecção, vetores com controle e evidência, lacunas); estrutura conferida por `estacao/politicas/testes/test_modelo_ameacas.py`. A revisão do dono continua aberta.
- [ ] T2 Escrever a bateria de contornos automatizada (Flatpak de usuário, AppImage, binário em `/home` e `/tmp`, script, `pip`, `npm`, troca de resolvedor, boot por pendrive, USB, `sudo`). Resultado: script que imprime "bloqueou" e "gerou evento" por contorno.
- [ ] T3 Rodar a bateria no Debian 13 com `noexec` e `fapolicyd`. Resultado: tabela por contorno.
- [ ] T4 Validar o backend dpkg do `fapolicyd` no Debian 13. Resultado: binário instalado por `dpkg` roda e binário solto é negado, ou alternativa registrada.
- [ ] T5 Medir o efeito do `noexec` em Wine (prefixo em `/home`), ambiente Python e Electron. Resultado: lista de quebras e soluções.
- [ ] T6 [humano] Executar a bateria nas máquinas físicas do laboratório de cada finalista e testar o boot por pendrive. Resultado: tabela preenchida por base.
- [ ] T7 Rodar a bateria nas bases imutáveis finalistas (SELinux e `fapolicyd` nativos). Resultado: tabela comparativa dos três finalistas, entregue a `estacao/base-e-build`.

## Fase 1: travas e eventos

- [ ] T8 Implementar `noexec` em `/home`, `/tmp` e `/var/tmp` na imagem. Resultado: AppImage de teste não executa.
- [ ] T9 Implementar a allowlist de execução com a ferramenta escolhida. Resultado: binário fora da lista é negado e gera evento.
- [ ] T10 Implementar as regras de polkit contra Flatpak de sistema e o remote fixo. Resultado: usuário comum não instala Flatpak de sistema.
- [ ] T11 Remover `sudo` do usuário comum e implementar elevação por ação (polkit) com registro. Resultado: elevação de teste aparece no evento.
- [ ] T12 Implementar o USBGuard com bloqueio por padrão e exceção por classe e grupo, com `ate`. Resultado: USB não aprovado bloqueado (o armazenamento entra só leitura, T26) e mesa digitalizadora liberada por exceção com prazo.
- [ ] T13 Implementar o firewall nftables com saída 53/853 só dos resolvedores e DoH conhecido bloqueado. Resultado: troca de resolvedor falha e gera evento.
- [ ] T14 Enviar os eventos das travas ao coletor neutro (BETA Agente na Comum, lendo journal e `audit.log`; Wazuh no servidor e onde o perfil de risco pedir). Resultado: evento de cada trava no coletor de teste.
- [ ] T15 Definir a fonte única de inventário de software aprovado com `gestao/beta-control-uem`. Resultado: decisão registrada.

## Fase 2: exceções, edições e privacidade

- [ ] T16 Implementar o fluxo de exceção por pull request com `ate` obrigatório, em conjunto com `gestao/configuracao-como-codigo`. Resultado: CI reprova exceção sem validade.
- [ ] T17 Implementar a camada da edição Escolar (filtro mais restrito, perfil de laboratório). Resultado: CA12 passa em VM.
- [ ] T18 Revisar o que é coletado com `gestao/inventario-auditoria-lgpd`. Resultado: lista de campos coletados sem URL, conteúdo ou tela.
- [x] T19 Preencher a lista priorizada de travas com custo de usabilidade. Resultado: tabela da seção 3 de [modelo-de-ameacas.md](modelo-de-ameacas.md), com custo, quem é afetado e edição para as 16 travas de `config/nucleo/travas.yaml` e os controles de `estacao/politicas/`. Os custos são estimados; a validação com a TI é a T20.
- [ ] T20 [humano] Validar o custo de usabilidade com a TI da prefeitura na primeira onda da homologação Alpha. Resultado: ajustes na lista.
- [ ] T21 [humano] Dono responde as perguntas sobre camadas de execução, IA generativa e categorias de shadow TI. Resultado: comentário "Decisão do dono" na #7.

## Fase 3: boot e integridade

- [ ] T22 Implementar LUKS e senha de firmware para máquina sem Secure Boot. Resultado: pendrive não inicia ou gera evento.
- [ ] T23 [humano] Configurar senha de firmware e Secure Boot nas máquinas físicas. Resultado: planilha de máquinas configuradas.
- [ ] T24 Implementar a verificação "o sistema bate com o digest da imagem assinada" quando a base for imutável. Resultado: alteração em `/usr` é detectada em teste.
- [ ] T25 Implementar `unshare` bloqueado com exceção do sandbox do Chromium, `noexec` em `/run/user` e o timer da lista de DoH, medindo o efeito em sessão gráfica, Flatpak de sistema e Wine. Resultado: CA14.
- [ ] T26 Implementar USB de armazenamento só leitura com exceção da TI por prazo e registro, mantendo HID e token. Resultado: CA6.
- [x] T27 Liberar o armazenamento só leitura na Escolar (`estacao/politicas/desktop/usbguard/edicoes/escolar/50-perfil.conf` agora permite a classe 08 pura, como a Comum; o polkit da Escolar deixou de negar o udisks inteiro; `validar_estatico.py` e `validar_escolar.py` conferem). Resultado: CA6 verde na Escolar. O `clamdscan` varrendo o pendrive não é parte deste item: depende da spec `seguranca/defesa-contra-malware`.
