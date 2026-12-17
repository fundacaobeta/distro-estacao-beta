# Tarefas — servidores/gerenciador-de-senhas

`[humano]` marca o que um agente de IA não faz sozinho.

## Fase 1: servidor
- [ ] T1 Subir o Vaultwarden com versão fixada, TLS e `/alive`. Resultado: CA1.
- [ ] T2 Criar organização e coleção por API e compartilhar um item entre dois usuários com o `bw`. Resultado: CA2.
- [ ] T3 Ligar o login SSO ao Keycloak do tenant. Resultado: CA3.
- [ ] T4 Escrever o backup cifrado e restaurar em instância nova. Resultado: CA7.
- [ ] T5 Escrever o procedimento de recuperação e de saída com `bw export` e executá-lo em instância de teste. Resultado: CA10.

## Fase 2: estação
- [ ] T6 Gerar a política da extensão forçada com `PasswordManagerEnabled=false` e conferir em `chrome://policy`. Resultado: CA4.
- [ ] T7 Reempacotar o `.deb` oss- no repositório apt assinado e instalá-lo só na Comum. Resultado: CA6.
- [ ] T8 `[humano]` Provar o `fapolicyd` com o app instalado e com o binário solto em `/home`. Resultado: CA5.
- [ ] T9 Reprovar na CI cliente `bit-`, Flatpak, snap e AppImage e rodar o teste de compatibilidade a cada versão. Resultado: CA9.

## Fase 3: Windows e macOS
- [ ] T10 `[humano]` Testar a GPO em máquina Windows e o perfil em Mac. Resultado: CA8.

## Pendências de decisão
- [ ] T11 Decidir com o dono entre sincronizador de grupos e gestão manual das coleções. Resultado: R6 sem pergunta aberta `[humano]`.
