# Estação Beta

Distribuição Linux aberta da Fundação Beta para o setor público brasileiro. Tem quatro edições client (Lite, Comum, Escolar e Workstation), edições servidor e um ecossistema modular de gestão, identidade e serviços (BETA Alicerce). O ambiente de homologação é a Prefeitura de Betim.

- **Monorepo:** `estacao/` (distro), `alicerce/` (servidores), `config/` (tenant), `ferramentas/`, `lab/`, `pesquisa/`, `modelos/` e `ci/`. Veja o mapa no [AGENTS.md](AGENTS.md#monorepo).
- **Testes:** `make test`, ou `make test-<area>`.
- **Decisões:** [docs/adr/](docs/adr/README.md)
- **Specs e ordem de entrega:** [docs/specs/ROADMAP.md](docs/specs/ROADMAP.md)
- **Dossiê jurídico:** [docs/juridico/dossie-0.1.0.md](docs/juridico/dossie-0.1.0.md)
- **Regras para contribuir, inclusive para agentes de IA:** [AGENTS.md](AGENTS.md)
- **Discussões:** issues #1 a #60 (épico #13)

## Visão geral do ecossistema

```mermaid
flowchart LR
  subgraph T["Repositório do tenant (prefeitura)"]
    CFG["Configuração como código"]
  end
  NUC["Núcleo assinado (tag)"] --> CFG
  CFG --> EST["Estações"]
  CFG --> SRV["Servidores"]
  subgraph AL["BETA Alicerce"]
    ID["Identidade: Samba AD e Keycloak"]
    GES["Gestão: BETA Control"]
    DNS["DNS e filtragem"]
    APL["Servidor de aplicação"]
    WS["BETA Workspace"]
    DET["Detecção e resposta"]
  end
  SRV --- AL
  EST -->|"login único"| ID
  EST -->|"telemetria do agente"| GES
  EST -->|"consultas DNS"| DNS
  EST -->|"serviços web"| APL
  EST -->|"e-mail, arquivos, reunião"| WS
  EST -->|"eventos"| DET
  DNS -->|"logs"| DET
  ID -->|"logs"| DET
```

Cada componente do Alicerce é opcional por prefeitura. Detalhes de cada bloco estão nas specs de `identidade/`, `gestao/`, `servidores/` e `seguranca/`.
