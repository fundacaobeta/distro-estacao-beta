# Avaliações de qualidade

Medições automáticas do repositório, sem rede e sem chave de API. Spec: [laboratorio/avaliacao-de-qualidade](../../docs/specs/laboratorio/avaliacao-de-qualidade/spec.md).

- `make avaliar` roda `*/avaliar.sh` de cada módulo e falha se algum bloquear.
- `make placar` chama `placar/gerar.sh`, quando existe.
- Cada módulo tem `avaliar.sh`, `testar.sh` (entra em `make test-ferramentas`) e `README.md`.
- A saída JSON de cada módulo vai para `saida/<modulo>.json`, ignorada pelo Git.

| Módulo | Requisitos | O que mede |
|---|---|---|
| [regras](regras/README.md) | R1, R3 | O que as ADRs proíbem nos arquivos de produto e os testes pulados contra uma linha de base |
| `rastreio/` | R2 | IDs de R e CA contra os testes que os cobrem |
| `mutacao/` | R4 | Mutação nas baterias de segurança |
| `perguntas/` | R7 | Golden set de perguntas para IA |
| `placar/` | R10 | Tabela de resultados por versão |
