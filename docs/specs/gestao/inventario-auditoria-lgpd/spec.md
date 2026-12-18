# Spec gestao/inventario-auditoria-lgpd — Inventário, auditoria e privacidade (LGPD)

## 1. Contexto

A Estação Beta coleta inventário e eventos de segurança de máquinas de servidores públicos, e isso toca a Lei Geral de Proteção de Dados (LGPD) (#9). As edições servidor trazem novos dados pessoais (usuários e logs de login do diretório e do Keycloak, logs de acesso das aplicações, backups), e cada prefeitura é controladora, enquanto quem opera (Fundação, consórcio) é operador. A série de segurança (#39 a #42) acrescentou a lista de eventos a auditar e a retenção proposta. Esta spec define a política de dados e de telemetria, a lista de eventos auditados, a fonte única de inventário e a resposta a incidente. O dono decidiu o custo zero (ADR `produto/custo-zero-de-licenca`) e que a equipe é uma IA mais uma ou duas pessoas, então as decisões jurídicas ficam com pessoas.

## 2. Objetivo

Ter um inventário confiável e uma trilha de auditoria suficiente para segurança e conformidade, coletando o mínimo de dado pessoal, com base legal, retenção e acesso definidos por tenant, e transparência ao servidor público.

## 3. Requisitos

- **R1.** Há **uma fonte de inventário por frota**: o osquery, consumido pelo painel de `gestao/beta-control-uem`, até a medição T3 de RAM do BETA Agente, que decide a fonte (`gestao/osquery-ate-a-medicao-t3`, D30). O Wazuh, quando instalado, fornece eventos de segurança, integridade de arquivos e avaliação de configuração, e não é uma segunda fonte de inventário. O GLPI, se existir, recebe o inventário por API, sem agente próprio.
- **R2.** Existe uma **lista aprovada de tabelas e consultas do osquery**, versionada, publicada ao servidor público e ligada a esta política. Nada fora da lista é coletado.
- **R3.** Por padrão **não se coleta**: URL navegada, conteúdo de arquivos e de e-mails, tela, teclas. A exclusão está escrita na política e no aviso de transparência.
- **R4.** Existe uma **lista de eventos auditados**, cada um com origem, base legal, retenção e quem acessa. A lista inicial é: login e falha de login (diretório, Keycloak, SSH); elevação de privilégio; criação e alteração de conta privilegiada; negação do bloqueio de execução e de dispositivos; alteração de arquivos de política e de `/etc`; instalação e remoção de pacote; alerta de detecção de intrusão; bloqueio por CrowdSec ou fail2ban; execução suspeita em contêiner; falha de verificação de assinatura de pacote ou imagem; promoção de canal, alteração de trava, exceção, rotação de chave e acesso ao cofre (`gestao/configuracao-como-codigo`).
- **R5.** A **retenção** padrão é de 90 dias pesquisável e 12 meses em arquivo cifrado por tenant, ou o prazo definido pelo controlador. O valor é proposta, e a validação cabe ao encarregado e ao jurídico. Esta spec é a dona da tabela de retenção. O registro de consultas do DNS é exceção explícita (`servidores/dns-e-filtragem` R8).
- **R6.** IP e usuário em log são dado pessoal. Os logs de segurança têm base legal e finalidade próprias, acesso restrito, separação por tenant e **registro de quem consulta**.
- **R7.** **Nenhuma telemetria da distro vai à Fundação por padrão.** A Fundação só recebe o que ela mesma publica (SBOM e versões de release) e, do tenant, apenas contagens agregadas, como a versão do núcleo e o número de máquinas por edição, sem dado individual (`gestao/telemetria-agregada-para-a-fundacao`, D34). Qualquer envio externo de sinais (por exemplo, CrowdSec Central API) é desligado por padrão, opt-in, decidido pelo controlador e feito por um único ponto do consórcio.
- **R8.** O relato do agente de configuração e o inventário identificam a **máquina e a secretaria, não a pessoa**, por padrão. O vínculo máquina-usuário só existe onde a política o justificar.
- **R9.** Há **relatório de conformidade por secretaria** (máquinas atualizadas, atrasadas, com deriva, exceção a vencer, avaliação de configuração do Wazuh quando houver), sem dado pessoal além do necessário.
- **R10.** Há um **aviso de transparência** ao servidor público, em português claro, que diz o que é coletado, para quê, por quanto tempo e quem acessa.
- **R11.** A **resposta a incidente** tem runbook: o alerta inicia o relógio de 3 dias úteis para comunicar a ANPD quando houver dado pessoal com risco relevante (Resolução CD/ANPD 15/2024); estão pré-aprovados isolar estação por regra de rede, revogar credencial e encerrar sessões no Keycloak, e reinstalar a imagem. O runbook diz quem decide.
- **R12.** Os **papéis LGPD** por tenant ficam registrados: prefeitura controladora, Fundação ou consórcio operador, com contrato e registro das operações por tenant.
- **R13.** Dados e relatórios de segurança (resultados de DAST, relatórios de SBOM por órgão) têm o mesmo controle de acesso dos logs, por tenant.
- **R14.** Dado que sai do país tem regra: terminação TLS e logs na Cloudflare podem configurar transferência internacional. A política por classe de dado respeita a Resolução CD/ANPD 19/2024 e o ADR `servidores/cloudflare-somente-workers-e-access`. O desktop não passa por Zero Trust da Cloudflare por padrão.
- **R15.** Os logs centrais têm retenção, acesso e separação por tenant, e a Fundação não recebe logs de usuário por padrão.
- **R16.** O descomissionamento de um tenant e o pedido de um titular (acesso, correção, eliminação) têm procedimento testado.
- **R17.** O inventário guarda, por máquina com Windows 10, 7 ou XP, o **prazo de saída** (`DATA_SAIDA`) e a **justificativa** (`JUSTIFICATIVA_ID`) registrados pelo kit Windows (`estacao/kit-windows` R3, `estacao/prazo-de-saida-do-windows-10`). A máquina com prazo vencido aparece no relatório de conformidade (R9).

## 4. Critérios de aceite

- **CA1 (R1).** O inventário de uma frota de teste vem só do osquery. Desligar o Wazuh não remove nenhum campo de inventário.
- **CA2 (R2).** A lista de tabelas está versionada e um teste falha quando uma consulta usa tabela fora dela (o mesmo teste de `gestao/beta-control-uem`, T11). O texto da lista está publicado em português.
- **CA3 (R3).** Uma verificação automatizada confirma que nenhuma consulta, regra ou coletor configurado captura URL, conteúdo de arquivo, tela ou teclas. Um teste com um navegador aberto mostra que a URL não aparece no inventário nem nos logs.
- **CA4 (R4).** A tabela de eventos auditados está publicada com as colunas origem, base legal, retenção e quem acessa, e todo evento da lista R4 está presente em pelo menos uma fonte configurada (teste em laboratório que provoca cada evento).
- **CA5 (R5).** A configuração de retenção do tenant de teste apaga ou arquiva os dados nos prazos configurados (teste com prazos curtos). Os valores finais constam como validados pelo encarregado ou como "pendente de validação" na issue, não no texto da política.
- **CA6 (R6).** Um usuário sem o papel `beta-auditor` não consegue ler logs. Uma consulta de `beta-auditor` gera registro de quem consultou, quando e o quê.
- **CA7 (R7).** Uma captura de tráfego de uma estação de teste, em uso normal por 24 horas, não mostra envio de telemetria à Fundação nem a terceiros, além das atualizações e da verificação de assinatura. O compartilhamento de sinais vem desligado na configuração padrão.
- **CA8 (R8).** O relato da máquina e o inventário de teste não contêm nome de usuário por padrão.
- **CA9 (R9).** O relatório por secretaria é gerado para o tenant de teste com 5 VMs e mostra quantas aplicaram o pacote atual.
- **CA10 (R10).** O aviso de transparência está redigido, revisado pelo encarregado e disponível na estação e no portal. [humano] a revisão jurídica.
- **CA11 (R11).** Um exercício de mesa percorre o runbook: alerta, decisão, isolamento, revogação, comunicação. O tempo de cada passo é medido, e o relógio de 3 dias úteis está no roteiro.
- **CA12 (R12).** O contrato modelo de operador e o registro de operações por tenant existem e estão revisados. [humano]
- **CA13 (R14).** A política por classe de dado diz o que pode passar pela Cloudflare e o que não pode, com a base na Resolução CD/ANPD 19/2024. [humano] revisão jurídica.
- **CA14 (R15).** Os logs de dois tenants de teste ficam separados, e um operador de um tenant não lê o outro.
- **CA15 (R16).** O descomissionamento de um tenant de teste apaga dados dentro da retenção definida, e um pedido de titular de teste é atendido no prazo definido.
- **CA16 (R17).** O inventário de teste lista uma máquina Windows 10 com prazo de saída e justificativa, e o relatório de conformidade marca a de prazo vencido.

## 5. Fora de escopo

- A escolha e a operação do SIEM, do IDS/IPS e do EDR (`seguranca/deteccao-e-resposta`). Esta spec só define o que é coletado, retido e acessado.
- Os módulos de identidade e os eventos gerados por eles (`identidade/servidor-de-identidade`), exceto a lista de eventos auditados.
- Mapeamento ao PPSI 2.0 (referência voluntária para município). Só depois de ler o Guia do Framework.
- Monitoramento da produtividade do servidor público. A Beta não oferece.
- Zero Trust no desktop.
- Pareceres jurídicos. Esta spec prepara os insumos e as pessoas decidem.

## 6. Dependências

- Specs: `gestao/beta-control-uem` (osquery, painel, lista de tabelas), `gestao/configuracao-como-codigo` (relato, auditoria de mudança, log imutável), `identidade/servidor-de-identidade` (eventos, papéis `beta-auditor`), `seguranca/deteccao-e-resposta` (Wazuh, IDS, CrowdSec), `seguranca/cadeia-de-software-segura` (SBOM), `servidores/servidor-de-aplicacao` (logs das aplicações), `produto/operacao-gerenciada` (papéis de operador e contrato), `produto/governanca-e-licencas`.
- ADRs: `produto/custo-zero-de-licenca`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `gestao/tudo-como-codigo`, `servidores/cloudflare-somente-workers-e-access`, `gestao/beta-control-uem-multiplataforma`.

## 7. Perguntas em aberto

1. **Retenção:** 90 dias e 12 meses são proposta (#9). Validar com o encarregado e o jurídico, e se a retenção varia por secretaria.
2. **Base legal dos logs de segurança** (proposta: segurança, LGPD art. 46, a validar) e da finalidade do inventário (#9).
3. **Telemetria da distro:** a regra "nenhuma por padrão" é proposta de #9. Falta o dono registrar (nenhuma, opt-in ou opt-out).
4. **Super-console da Fundação:** pode ler inventário individual de todos os tenants? Impacto LGPD (#54). Decidido em 17/12/2026 (D34): só contagens agregadas por tenant, sem dado individual.
5. **O relato da máquina identifica o usuário?** Adotado: não, por padrão (#45, pergunta 8). Base legal e prazo se houver exceção.
6. **Quem lê o log imutável e por quanto tempo** (controladoria, TCE e TCU, DPO) (#45, pergunta 7).
7. **CrowdSec e compartilhamento de sinais:** decisão em #41 (P2). Adotado: nenhum envio por padrão.
8. **Papéis no consórcio:** como se registra o contrato de operador por tenant, e o que muda se o operador for estrangeiro.
9. **Wazuh obrigatório?** Em alguma edição ou órgão com requisito de SIEM, ou sempre opcional (#55). Adotado: opcional.
