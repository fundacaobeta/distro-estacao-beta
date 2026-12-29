# Spec estacao/navegador-gerenciado — Chromium padrão, personalizado sem fork, com políticas como código

## 1. Contexto

A #6 pergunta quais políticas aplicar ao navegador, como tratar extensões, certificados, proxy e sistemas legados e como variar por secretaria. O dono decidiu que o **Chromium é o navegador padrão** em todas as edições. Na medição da #60, com 3 sites de governo abertos, o Chromium usou cerca de 665 MiB contra cerca de 1.155 MiB do Firefox ESR (cerca de 40% menos RAM). O Firefox ESR foi descartado pelo dono em 16/12/2026 e não é instalado em nenhuma edição (R12). Decisão posterior do dono: o Chromium da Beta é **personalizado sem fork e sem rebuild**, para a equipe não ter de manter atualizações próprias. A personalização vem de políticas gerenciadas, `initial_preferences`, página inicial, favoritos e tema por extensão forçada, sobre o pacote upstream da base.

## 2. Objetivo

Entregar um Chromium com a cara e as travas da Beta, atualizado pelo canal normal da base, com a política renderizada a partir do repositório do tenant e testada por variante.

## 3. Requisitos

- **R1. Pacote upstream sem modificação.** O navegador é o pacote do Chromium da base, sem patch, sem fork e sem rebuild pela Beta. Toda personalização vem de arquivos de configuração e de uma extensão de tema.
- **R2. Atualização pelo canal da Beta.** O Chromium atualiza pelo mesmo canal de `estacao/base-e-build` (estável, teste, piloto), nunca pelo atualizador interno. Atualização de segurança do pacote chega à estação dentro do SLA de CVE crítico definido em `estacao/base-e-build`. O prazo do Chromium é o da ADR `estacao/prazo-de-correcao-do-chromium`: 7 dias após correção do upstream, 48 horas se explorada ativamente, 30 dias sem correção de segurança. Se a base atrasar, a TI recebe aviso no painel e o gate de CI falha.
- **R3. Políticas gerenciadas.** As políticas ficam em `/etc/chromium/policies/managed/*.json`. Cobrem lista de extensões permitidas, `PasswordManagerEnabled=false` (o cofre é o Bitwarden de `servidores/gerenciador-de-senhas`), DoH desligado (para o filtro de DNS funcionar), proxy, certificados e modo anônimo conforme o perfil, telemetria e sincronização desligadas.
- **R4. Sem política repetida.** Nenhuma política aparece em mais de um arquivo (a ordem de prevalência seria indefinida). Um gerador determinístico junta as camadas e emite arquivos disjuntos.
- **R5. Personalização.** `initial_preferences`, página inicial, favoritos gerenciados e tema por extensão forçada dão a identidade visual. O tema usa nome e arte da Beta, conforme `estacao/edicoes-e-ambiente-grafico`.
- **R6. Extensões.** Bloqueadas por padrão. Só entram as do catálogo aprovado, com ID e versão. A extensão do tema e a extensão do Bitwarden (`servidores/gerenciador-de-senhas`, com a URL do servidor por managed storage) são instaladas à força em todas as edições. Pedido de extensão nova segue o fluxo do repositório do tenant, com aprovação humana.
- **R7. PWA e web apps.** A instalação de PWA e de web apps é restrita à lista aprovada. Web apps de Microsoft 365 e Google por `WebAppInstallForceList` só entram em órgão que já tem a licença, e a lista tem dono e teste periódico.
- **R8. Certificados.** AC interna e ACs ICP-Brasil são confiáveis no navegador. O módulo PKCS#11 do token é registrado no NSS do usuário (`~/.pki/nssdb`). O conteúdo dos middlewares de token é de `aplicativos/certificados-e-assinatura`. Kerberos para sites internos usa `AuthServerAllowlist` e `DisableAuthNegotiateCnameLookup=true` na camada comum, com o SPN de cada alias cadastrado no diretório (`estacao/kerberos-spn-sem-cname`). A confiança na ICP-Brasil é por finalidade, conforme `aplicativos/certificados-e-assinatura`.
- **R9. DNS.** `DnsOverHttpsMode` fica `off` e travado, para o resolvedor do órgão valer. O filtro é de `servidores/dns-e-filtragem`.
- **R10. Proxy.** PAC explícito por política, ou nenhum, conforme o perfil. Proxy transparente não é padrão.
- **R11. Edição Escolar.** A Escolar aplica política mais restrita (modo anônimo bloqueado, lista de sites e de extensões mais curta), em conjunto com o filtro de DNS mais restrito.
- **R12. Sem Firefox ESR.** O Firefox ESR não é instalado em nenhuma edição (decisão do dono). O Chromium é o único navegador da Estação.
- **R13. Sistema legado.** Java e web antigo seguem `aplicativos/compatibilidade-windows` (Wine ou convivência com máquina Windows), sem navegador alternativo. IE e ActiveX só em máquina Windows em convivência. Cada exceção tem prazo.
- **R14. Máquina compartilhada.** Vale a interseção das políticas da máquina e do usuário (a mais restritiva). Exceção por prazo libera caso legítimo.
- **R15. Rastreabilidade.** Um arquivo `/etc/estacao-beta/navegador.origem.json` diz de qual camada veio cada valor. O estado de `chrome://policy` entra no relatório de conformidade.
- **R16. Permissões.** Arquivos de política `root:root 0644`, pastas `0755`. Usuário comum não grava.

## 4. Critérios de aceite

- **CA1 (R1).** A imagem contém o pacote Chromium da base sem diferença no hash do binário em relação ao repositório da base. Nenhuma tarefa da CI recompila o navegador.
- **CA2 (R2).** Uma atualização do pacote Chromium publicada no repositório da base chega à estação piloto pelo canal da Beta sem intervenção. O atualizador interno está desligado.
- **CA3 (R3, R4).** O gerador produz os mesmos bytes para a mesma entrada. Teste de CI reprova política duplicada entre arquivos e JSON inválido.
- **CA4 (R3, R9).** `chrome://policy` não mostra erro. A política `DnsOverHttpsMode` está `off` e o usuário não consegue ligá-la na interface.
- **CA5 (R5).** Na primeira execução, o navegador abre na página inicial da Beta, com os favoritos gerenciados e o tema aplicado. O usuário comum não remove o tema forçado.
- **CA6 (R6, R7).** A instalação de extensão fora do catálogo e de PWA fora da lista é bloqueada.
- **CA7 (R8).** AC interna e AC ICP-Brasil comprovadas em VM. Acesso Kerberos a site de teste concluído. Token de teste reconhecido pelo navegador.
- **CA8 (R11).** Em VM da edição Escolar, o modo anônimo está bloqueado e um site fora da lista falha. Na Comum, o mesmo site abre.
- **CA9 (R12, R13).** Nenhuma imagem das quatro edições contém o pacote do Firefox. Um site legado fora do catálogo de compatibilidade aparece como pendência, e não como exceção de navegador.
- **CA10 (R14).** Máquina compartilhada entre duas secretarias aplica a interseção em teste.
- **CA11 (R15, R16).** O arquivo de origem existe e lista a camada de cada chave. Usuário comum não consegue gravar nos arquivos de política.
- **CA12 (R1, R2).** Teste de comportamento automatizado tenta (a) abrir página de configuração restrita, (b) instalar extensão fora da lista, (c) mudar a página inicial, (d) abrir site fora da lista do perfil legado e (e) acessar site interno com Kerberos. Cada tentativa é bloqueada ou funciona conforme a variante.
- **CA13.** A matriz de variantes (núcleo puro, secretaria Saúde, secretaria Educação, perfil legado, máquina compartilhada, Escolar) passa em todos os testes acima.
- **CA14.** Medição em máquina real de 2 GB com 3 sites de governo: Chromium próximo de 665 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl ([sessao=xfce,navegador=chromium].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024=665~1 -->, com registro da diferença para a referência da #60.

## 5. Fora de escopo

- Fork, patch ou rebuild do Chromium. Chromium "de marca" próprio.
- Esquema, camadas e precedência da política: `gestao/configuracao-como-codigo`. Aqui só se renderiza o trecho do navegador.
- Servidor de DNS e filtragem: `servidores/dns-e-filtragem`.
- Middleware de token e assinador ICP-Brasil: `aplicativos/certificados-e-assinatura`.
- Escada de compatibilidade Windows e convivência com máquina Windows para IE/ActiveX: `aplicativos/compatibilidade-windows`.
- Navegador próprio para o BETA Workspace e demais aplicativos web: `servidores/beta-workspace`.
- Detecção de comportamento por navegador (IDS): `seguranca/deteccao-e-resposta`.

## 6. Dependências

- Specs: `gestao/configuracao-como-codigo` (esquema e tenant), `servidores/dns-e-filtragem`, `estacao/travas-shadow-ti` (travas de execução e eventos), `estacao/base-e-build` (canal de atualização e pacote da base), `estacao/edicoes-e-ambiente-grafico` (tema e identidade), `aplicativos/certificados-e-assinatura`, `aplicativos/compatibilidade-windows`, `identidade/identidade-na-estacao` (Kerberos e login), `gestao/inventario-auditoria-lgpd` (relatório de conformidade), `servidores/gerenciador-de-senhas` (extensão forçada e `PasswordManagerEnabled=false`).
- ADRs: `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/navegador-personalizado-sem-fork.md`, `docs/adr/estacao/kerberos-spn-sem-cname.md`, `docs/adr/servidores/gerenciador-de-senhas-vaultwarden.md`, `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/produto/desenvolver-o-minimo.md`.

## 7. Perguntas em aberto

- Onde fica a extensão de tema: Chrome Web Store (conta de desenvolvedor, taxa única de plataforma) ou servidor próprio com `update_url`? Para o custo zero de licença, a hipótese é servidor próprio, mas falta confirmar que o Chromium da base instala extensão por política fora da loja no Linux.
- Qual é o caminho real de `initial_preferences` no pacote do Chromium da base (nome do arquivo e diretório)? A verificar no pacote.
- O pacote do Chromium da base recebe correções de segurança dentro do SLA? Se não receber, a Beta precisa de outra origem do pacote sem rebuild, e o dono decide (#6, consequências).
- Proxy: PAC explícito ou nenhum, por perfil? A #6 sugere PAC explícito e o dono não decidiu.
- Sincronização e telemetria desligadas em todas as esferas, ou algum órgão precisa de sincronização de favoritos (Nextcloud, por exemplo)? (#6, pergunta 5)
- Máquina compartilhada: a interseção é sugestão da #6 (P3); o dono não respondeu.
- Quem mantém a lista de extensões aprovadas e com que critério (assinadas, código aberto, licença)? (#6, pergunta 8)
