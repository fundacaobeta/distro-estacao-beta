# Plano — gestao/beta-control-uem

## 1. Arquitetura

```
 Fundação: painel agregado (somente leitura, contagens por tenant)
              ▲  APIs somente leitura de cada instância
   ┌──────────┴───────────────────────────────┐
   │ Instância por prefeitura (tenant)         │   (descrita como código: Dokploy + OpenTofu)
   │  Painel UEM (Fleet Free sem ee/)          │ ◄── login SAML: Keycloak do tenant
   │  MDM Apple (a definir)   Headwind CE      │
   │  Remoto: MeshCentral ou RustDesk OSS      │
   └───────▲───────────▲───────────▲───────────┘
           │           │           │
   Linux   │  Windows  │  macOS    │  Android / iOS-iPadOS
   osquery │  agente   │  Fleet/   │  Headwind CE | AMAPI /
   (+Wazuh)│  do painel│  OpenUEM  │  MDM Apple
   +pull   │  + GPO    │  + MDM    │
   (timer) │  (se AD)  │           │
```

Em diagrama:

```mermaid
flowchart BT
  subgraph LIN["Estações"]
    L["Linux: osquery e BETA Agente"]
    W["Windows: agente do painel e GPO"]
    M["macOS: Fleet ou OpenUEM e MDM"]
    MB["Android e iOS: Headwind CE ou MDM Apple"]
  end
  subgraph INS["Instância da prefeitura (tenant)"]
    UEM["Painel UEM: Fleet Free"]
    REM["Acesso remoto sob demanda"]
  end
  KC["Keycloak do tenant"] -->|"login SAML"| UEM
  L --> UEM
  W --> UEM
  M --> UEM
  MB --> UEM
  UEM --- REM
  UEM -->|"API somente leitura, contagens"| AGG["Painel agregado da Fundação"]
```

- **Uma instância por prefeitura.** O multi-tenant do Fleet é pago e o do OpenUEM não tem papéis por prefeitura, então a separação é física. Cada instância é implantada por código (módulo OpenTofu e catálogo do Dokploy, `servidores/servidor-de-aplicacao`), e um tenant novo é um pull request.
- **Painel agregado da Fundação.** Lê só contadores de cada instância (dispositivos, versão do pacote, conformidade) por API somente leitura. Dado pessoal e inventário individual não saem do tenant por padrão.
- **Linux.** Aplicação de política é feita pelo agente de pull (timer, não residente, definido em `gestao/configuracao-como-codigo`). O osquery (com o fleetd/orbit do painel, que conta como parte dele) é o agente residente de observação e confere o estado aplicado, ao lado do BETA Agente. Wazuh só entra se a T3 retirar o osquery.
- **Windows.** Onde há AD, a GPO continua. O agente do painel faz inventário e aplicativos. Sem AD, o Fleet Free faz a política por scripts (a instalação de pacote é Premium). O OpenUEM com Winget é o fallback documentado.
- **Apple e Android.** MDM por plataforma, em instância própria do tenant. Dependem de decisão e contas externas (seção 4).
- **Suporte remoto.** Sob demanda: o pedido de suporte inicia o serviço remoto, o usuário consente, e o serviço para ao fim.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Manutenção | Risco |
|---|---|---|---|---|
| osquery 5.x | Agente residente de observação, inventário e deriva | Apache-2.0 / GPL-2.0 (dupla) | Baixa | Tabelas aprovadas. 20 MB medidos <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].osquery_pss_kib)/1024=20 --> (#60) |
| Fleet Free compilado pela Beta (padrão) | Painel de inventário, consultas, políticas, scripts, MDM Apple básico. Servidor com painel web e agente fleetd/orbit, ambos sem `ee/` | MIT (`ee/` fora do build) | Média: 23 pacotes de substituto e reescrita de imports a cada tag | Sem papéis por tenant. Sem identidade de host por TPM nem assinatura HTTP (agente). Proxy Android do Fleet a conferir |
| Valkey 8.1 | Cache e filas do Fleet (consulta ao vivo) | BSD-3-Clause | Baixa | Versão fixada. Substitui o Redis 7.4 (RSALv2/SSPL) |
| OpenUEM (fallback documentado) | Painel de desktop: inventário, Winget, Flatpak, Brew. Sem consulta ao vivo, sem papéis, sem bloqueio nem limpeza | Apache-2.0 | Média | Fator ônibus 1 (cerca de 98% dos commits). 0.x. Sem Android nem iOS. Teste encerrado em 17/12/2026 |
| Wazuh agent (opcional) | FIM, avaliação de configuração, logs | GPL-2.0 / Apache-2.0 | Média | 26 MB medidos <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].wazuh_pss_kib)/1024=26 --> (#60). Só em 4 GB ou mais ou sob pedido do órgão |
| Headwind MDM Community | Android | Apache-2.0 | Média | Agente oficial só. Recompilar o agente é bloqueado pelo Play Protect |
| AMAPI + proxy da Fundação (alternativa Android) | Android | API do Google. Proxy: código novo pequeno | Alta | Exige contrato por órgão e aceite do Google |
| NanoMDM ou MicroMDM (alternativa Apple) | MDM Apple como componente | MIT | Alta (muito código em volta) | Faltam SCEP, ADE e API de comandos no NanoMDM |
| MeshCentral (candidato remoto) | Suporte remoto | Apache-2.0 | Média | Licença do MeshAgent não verificada |
| RustDesk OSS (candidato remoto) | Suporte remoto | AGPL-3.0 | Média | Só o servidor OSS, sem o Pro |
| Keycloak | OIDC dos operadores | Apache-2.0 | Já existente | `identidade/servidor-de-identidade` |
| GLPI (opcional) | ITSM, recebe inventário por API | GPL-3.0 | Média | Sem agente GLPI. Só se o órgão já usar |
| MyMDM | Não adotar agora | AGPL-3.0 (não verificado) | n/a | Maturidade não verificada |

Não entram: Fleet Premium, Ubuntu Pro (ADsys avançado), Tactical RMM (licença não aberta), RustDesk Pro, Rudder, Uyuni e Salt (cada um traz agente residente a mais).

## 3. Contratos

- **Agentes residentes por edição (limite de 2).**

| Edição (spec `estacao/edicoes-e-ambiente-grafico`) | Residentes | Observação |
|---|---|---|
| Lite (2 GB) | BETA Agente e osquery (restritivo) | Wazuh não instalado. Remoto e pull sob demanda ou temporizador |
| Comum (4 GB ou mais) | BETA Agente e osquery | No máximo 2 residentes. O fleetd/orbit conta como parte do osquery. Wazuh só entra se a T3 retirar o osquery. Terceiro agente só por ADR com medição (`gestao/limite-de-dois-agentes-residentes`) |

  O limite vale para qualquer combinação. O suporte remoto nunca fica residente sem ADR.
- **Limites de systemd por agente:** `MemoryMax`, `MemoryHigh`, `CPUQuota`, `Nice`, `IOSchedulingClass=idle`, `OOMScoreAdjust` alto. Os valores finais saem da medição em máquina de 2 GB. O osquery roda com o watchdog no nível restritivo (100 MB e 18% de CPU por 9 s como teto) até a medição indicar outro valor.
- **Lista de tabelas do osquery:** arquivo versionado `docs/dados/osquery-tabelas-aprovadas.md` (gestão em `gestao/inventario-auditoria-lgpd`). Consultas só usam tabelas dessa lista.
- **Intervalo de inventário:** 1 h por padrão (#55), com atraso aleatório. Rede lenta é tratada pelo agente de pull.
- **Instância:** definida pelo bloco `uem` do `tenant.yaml` (posição e esquema em `gestao/configuracao-como-codigo`): `uem.painel` (`fleet-free`|`openuem`), `uem.remoto`, `uem.apple`, `uem.android`, `uem.wazuh` (booleano). Os papéis de operador vêm de `identidade/servidor-de-identidade`.
- **API agregada da Fundação:** JSON somente leitura com contadores por tenant. Campos: `tenant`, `dispositivos_total`, `por_plataforma`, `versao_pacote`, `conformes`, `ultimo_contato`. Sem nome de usuário nem de máquina.

## 4. Decisões

ADRs referenciadas:

- `gestao/beta-control-uem-multiplataforma`: UEM de 5 plataformas sobre componentes livres, com PoC Fleet Free × OpenUEM.
- `produto/custo-zero-de-licenca`: Fleet Premium e Ubuntu Pro fora. Taxa da Apple aceita.
- `produto/desenvolver-o-minimo`: integrar antes de escrever código.
- `gestao/tudo-como-codigo`, `gestao/git-github-ou-git-da-prefeitura`: papéis e auditoria pela forja Git.
- `produto/equipe-ia-e-comunidade`: escolher o que dá menos manutenção.
- `produto/politica-de-licencas-osi-fsf`: componentes críticos só OSI/FSF.

Decisões do dono registradas em #54 e #55: Premium fora, instância por prefeitura com painel agregado da Fundação, bloqueio e limpeza remota por scripts assinados do pacote do tenant (o OpenUEM não tem essas funções, conferido na PoC), papéis por Keycloak e Git, auditoria por Git e Wazuh, Android por Headwind Community ou AMAPI direta, Apple dependente da conta paga e aceita, e limite de 2 agentes.

Escolhas locais do plano:

- **L1.** O painel padrão saiu da PoC de 17/12/2026: Fleet Free compilado pela Beta, só com o que está fora de `ee/`. Critério: menos manutenção e menos dependência de um mantenedor. O OpenUEM fica como saída documentada.
- **L2.** Suporte remoto sob demanda em todas as edições. Isso respeita o limite de 2 agentes e a RAM de 2 GB (a sugestão de #55 era residente em 4 GB, sem decisão do dono, e o plano não a adota).
- **L3.** Apple em fases: macOS e dispositivos Apple pelo MDM do painel escolhido (Fleet Free tem MDM Apple básico no plano gratuito). Se o painel não cobrir, NanoMDM mais código mínimo. A conta Apple Developer e o D-U-N-S do ABM são ações humanas. Até o MDM existir, o macOS é gerenciado de forma limitada pelo osquery.
- **L4.** Android em fases: Headwind Community com o agente oficial no laboratório, e a consulta ao Google em paralelo. A decisão entre Headwind e AMAPI com proxy espera a contagem de aparelhos.
- **L5.** O painel agregado da Fundação começa como um relatório gerado pelo CI a partir das APIs, e não como um sistema novo.
- **L6.** O agente de pull é o mecanismo de aplicação no Linux. O painel não executa política no Linux por conta própria, para não ter dois motores de configuração.
- **L7.** O agente fleetd/orbit também é compilado pela Beta sem `ee/` (3 substitutos), e o pacote da estação traz `--disable-updates`. O orbit oficial leva `ee/` e não atende ao CA11. Custo: sem identidade de host por TPM e sem assinatura HTTP, e as atualizações do agente passam a ser pacotes da cadeia da Beta.
- **L8.** O cache do Fleet é o Valkey, em versão fixada, porque o Redis 7.4 é RSALv2/SSPL.
- **L9.** O painel exige HTTPS na instância (o cookie `__Host-token` só existe sob TLS). O TLS vem do servidor Fleet ou do proxy do catálogo Dokploy.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| OpenUEM (fallback) com fator ônibus 1 e versão 0.x | Só entra se o build sem `ee/` deixar de ser mantível. Teste de escala não feito, de propósito |
| Fork mecânico do Fleet (imports `ee/` e substitutos) quebra a cada tag | `fleet/build-semee.sh` roda a cada tag. Símbolo novo de `ee/` vira erro de compilação. CI com `go list -deps` |
| Fleet Free sem papéis e com `ee/` de licença paga | Instância por tenant, build próprio sem `ee/` e varredura de `go list -deps` (CA11), saída: OpenUEM |
| Muitas instâncias para operar com 1 IA e 1 a 2 pessoas | Instância como código, atualização por canal, relatório agregado, parceiro do consórcio para suporte |
| Android: Google bloqueia agente recompilado e AMAPI exige contrato por órgão | Usar o agente oficial, adiar até contar aparelhos, consulta ao Google |
| Apple: certificado APNs expira e exige reinscrever tudo | Mesmo Apple ID, alerta 30 dias antes, procedimento no runbook |
| Apple: prefeituras sem D-U-N-S (ABM) | Verificar com Betim [humano]. Sem ABM, só inscrição manual |
| RAM em 2 GB estourada | Máximo 2 residentes, `MemoryMax`, medição em hardware real, ADR para terceiro agente |
| Telemetria excessiva e violação de LGPD | Lista de tabelas aprovada, painel agregado sem dado pessoal, transparência ao servidor |
| Medições vieram de contêiner arm64 (#60) | Repetir em x86 de 2 GB e 4 GB reais |
| Componentes de remoto (MeshAgent, RustDesk) sem medição | Medir na PoC, escolher um |

## 6. Estratégia de teste

1. **PoC de painel (50 máquinas):** Fleet Free × OpenUEM, itens do CA1, em Betim começando pelo Windows atual, mais VMs Linux. [humano] liberar as máquinas.
2. **Medição de agentes:** PSS (`smem` ou `smaps_rollup`), CPU (`pidstat`), disco, rede, efeito no navegador, por 7 dias, em 2 GB e 4 GB reais, em acordo com `laboratorio/laboratorio-e-benchmarks`.
3. **Carga:** 1.000 agentes simulados, projeção para 7.000, escala por instância.
4. **Segurança funcional:** operador de um tenant tenta acessar outro tenant e função paga, e deve falhar.
5. **Plataformas móveis e Apple:** aparelhos de teste (um Android, um Mac, um iPhone ou iPad), inscrição e política.
6. **Conformidade de licença:** varredura de dependências, bloqueio de `ee/` e de componentes pagos no CI.
7. **Remoto:** sessão em X11 e Wayland, com consentimento e encerramento.
