# Spec estacao/politicas-da-estacao — Como a estação aplica políticas equivalentes a GPO

## 1. Contexto

Administradores vêm do GPO do Windows e esperam gestão central de configurações (#5). Com o modelo "tudo como código", a política é arquivo versionado no repositório do tenant, herda por camada e vira, na máquina, um mecanismo nativo do Linux. O dono quer várias formas de identidade (AD, Google, Entra, Keycloak, SAML, OIDC, LDAP), então GPO só serve onde há AD. Esta spec trata do lado da **estação**: quais mecanismos nativos aplicam cada política, como a estação reage a alteração local e como se prova o que foi aplicado.

O esquema das políticas, as camadas, a precedência, o repositório do tenant e a reconciliação por pull são do dono `gestao/configuracao-como-codigo`. Esta spec só os referencia.

## 2. Objetivo

Cada política que o administrador conhecia do GPO (papel de parede, energia, privilégio, USB, firewall, certificados, proxy, impressoras, pastas, scripts) tem equivalente nativo declarativo na estação, aplicado a partir do pacote do tenant, travado contra alteração local e auditável, sem licença paga.

## 3. Requisitos

- **R1. Tabela de equivalência.** Existe um guia "do GPO ao Linux" com cada categoria de política, o mecanismo nativo de destino e o caminho do arquivo. Categorias mínimas: aparência e energia (dconf, kconfig, chaves do Xfce), privilégio (polkit, sudoers), dispositivos USB (USBGuard), firewall (nftables ou firewalld), certificados (store do sistema e do navegador), proxy, impressoras (CUPS), pastas de rede (autofs ou `pam_mount` com Kerberos/SSSD), execução permitida (`estacao/travas-shadow-ti`), scripts de logon e inicialização (systemd e PAM), instalação de software (repositório e remote fixos).
- **R2. Cinco políticas de prova.** Papel de parede travado, bloqueio de tela por inatividade, USB só leitura por padrão para armazenamento (escrita por pedido à TI, D23) e dispositivo não aprovado bloqueado, com exceção por grupo, elevação polkit para configurar rede e certificado de AC interna.
- **R3. Reação a alteração local.** Cada política tem uma classe: `impedir` (trava na origem, como `locks` do dconf e chaves imutáveis do kconfig), `reverter` (só o que não puder ser impedido) ou `alertar`. A classe de cada política vem do esquema do tenant.
- **R4. Núcleo vence.** Nenhuma fonte externa (por exemplo GPO) afrouxa uma trava do núcleo. Em conflito, vale a configuração calculada pelo repositório do tenant.
- **R5. Uma configuração calculada.** A máquina recebe uma única configuração resolvida. Não existem dois arquivos que definam a mesma política.
- **R6. Cobertura por tipo de diretório.** Em órgão com AD, a estação aceita `samba-gpupdate` como backend opcional para senha, Kerberos, `smb.conf`, scripts e sudo, sempre dentro das travas do núcleo. Em órgão sem AD, só o agente de pull aplica. Para identidades OIDC e Keycloak, a política não depende do diretório.
- **R7. Sem ADsys.** O ADsys só funciona em Ubuntu e metade dos recursos exige Ubuntu Pro (US$ 25 por máquina por ano, ou US$ 175.000 por ano para 7.000 máquinas). Ele está fora do plano, por causa do custo zero de licença e porque Ubuntu saiu das candidatas à base por RAM.
- **R8. Política por usuário e por máquina.** A máquina recebe o pacote da secretaria. O usuário recebe perfil por grupo do diretório no login. O mecanismo de escolha do perfil dconf por grupo é lacuna a validar.
- **R9. Dois desktops.** O esquema da estação usa mecanismos do desktop da edição. Começa pelo desktop definido para a edição de maior volume e generaliza no segundo quando houver dois exemplos reais.
- **R10. Auditoria.** O agente relata o hash do pacote aplicado e os itens alterados. `samba-gpupdate --rsop` informa o estado em órgão com AD. osquery (ou o coletor do `gestao/beta-control-uem`) confere o aplicado.
- **R11. Teste antes de produção.** Cada papel de política tem teste automático (Molecule e Testinfra, ou equivalente) em VM efêmera com sessão gráfica, depois piloto.
- **R12. Reversão.** Todo pacote de política pode ser revertido para a versão anterior, e a reversão fica no relatório.
- **R13. Perda de trabalho.** Em máquina de uso crítico (saúde), a reversão automática não pode fechar nem sobrescrever o trabalho do usuário. O limite do `reverter` fica definido por perfil.

## 4. Critérios de aceite

- **CA1 (R1).** Guia "do GPO ao Linux" revisado por um administrador com experiência em AD, com cada linha de equivalência apontando para um arquivo ou comando verificável.
- **CA2 (R2, R3).** PoC com as cinco políticas aplicadas por pacote em VM, com testes verdes e prova de que o usuário comum não consegue desfazê-las pela interface.
- **CA3 (R3).** Teste de reação à alteração local nas três classes (`impedir`, `reverter`, `alertar`), com pelo menos três itens por classe somados.
- **CA4 (R4, R5).** Um GPO que tenta afrouxar a trava de USB não altera o resultado. Teste de unicidade reprova política duplicada entre arquivos.
- **CA5 (R6).** PoC em órgão de teste com AD usando `samba-gpupdate`, e em máquina sem AD usando só o agente de pull, com resultado, reversão e relatório. Linhas de navegador, firewall e impressora do backend `samba-gpupdate` confirmadas por teste.
- **CA6 (R8).** Em laboratório compartilhado de teste, dois usuários de grupos diferentes recebem perfis diferentes no mesmo computador.
- **CA7 (R10).** O relatório da estação lista o hash do pacote e os itens alterados. Uma alteração manual de política aparece no relatório.
- **CA8 (R11, R12).** Reverter o pacote para a versão anterior restaura o estado anterior em VM. O teste cobre as cinco políticas.
- **CA9 (R13).** Em perfil de saúde, uma reversão automática não fecha uma sessão de usuário com documento aberto.
- **CA10 (R7).** Nenhum componente do plano exige Ubuntu Pro ou licença paga.

## 5. Fora de escopo

- Esquema, camadas, precedência e repositório do tenant: `gestao/configuracao-como-codigo`.
- GitOps, pull e detecção de deriva: `gestao/configuracao-como-codigo` e `gestao/beta-control-uem`.
- Conteúdo das travas (USBGuard, execução, DoH, Flatpak): `estacao/travas-shadow-ti`.
- Política do navegador: `estacao/navegador-gerenciado`.
- Conversor de GPO existente para o esquema da Beta.
- Reaproveitamento de arquivos ADMX do Windows. Reaproveita-se o conhecimento do administrador, não os arquivos.
- ADsys e Ubuntu Pro.
- Servidor FreeIPA (HBAC e sudo rules) como serviço. Só o cliente `ipaclient` roda no Debian, e o servidor está fora do plano da estação.

## 6. Dependências

- Specs: `gestao/configuracao-como-codigo` (dono do esquema), `gestao/beta-control-uem` (agente e auditoria), `identidade/identidade-na-estacao` e `identidade/servidor-de-identidade` (diretório e grupos), `estacao/travas-shadow-ti`, `estacao/navegador-gerenciado`, `estacao/edicoes-e-ambiente-grafico` (mecanismos por desktop), `estacao/base-e-build` (pacotes e polkit na base).
- ADRs: `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/identidade/identidade-multiprovedor-keycloak.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/estacao/base-da-distro.md` (proposto).

## 7. Perguntas em aberto

- Git é a fonte única das políticas e o GPO entra só como backend opcional dentro das travas do núcleo? A sugestão da #5 é essa; o dono não respondeu.
- A reação padrão é `impedir` na origem, `reverter` o resto e `alertar` o restante? A sugestão da #5 (P2) aguarda confirmação.
- Quanto de abstração entre desktops: começar por um e generalizar depois (sugestão da #5, P3)? Depende da decisão de ambiente gráfico (#21).
- Qual a fonte de impressoras: CUPS local por secretaria ou publicação em diretório? (#5, pergunta 5)
- Como aplicar política por usuário em laboratório compartilhado sem ADsys? (#5, pergunta 4)
- Quem decide o que é padrão e o que é trava em cada política do núcleo? (#5, pergunta 9)
