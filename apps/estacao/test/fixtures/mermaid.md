# Fixture de diagramas

```mermaid
flowchart LR
  accTitle: Fluxo de teste
  A["Entrada {com chaves}"] --> B{"a < b > c?"}
  B -->|sim| C[Fim]
```

```sh
echo "isto não é diagrama"
```

```mermaid
sequenceDiagram
  accTitle: Sequência de teste
  Técnico->>Instalador: escolhe o perfil
  Instalador-->>Técnico: manifesto
```
