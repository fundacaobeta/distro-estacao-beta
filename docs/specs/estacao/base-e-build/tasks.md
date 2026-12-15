# Tarefas — estacao/base-e-build

Tarefas com `[humano]` exigem pessoa: acesso físico, compra, aprovação ou custódia de chave.

## Fase 0: medição e prova de conceito

- [ ] T1 Escrever o script de inventário (RAM, nível de CPU pelo `ld.so --help`, disco rotacional ou SSD, BIOS ou UEFI, GPU, periféricos). Resultado: script versionado e testado em VM.
- [ ] T2 [humano] Rodar o inventário nas máquinas do laboratório e entregar a saída. Resultado: arquivos de inventário sem dado pessoal.
- [ ] T3 Consolidar a tabela do parque: percentual por RAM e por nível de CPU. Resultado: tabela publicada no repositório.
- [ ] T4 [humano] O dono confirma os limites da regra de saída (10%, 90%, 95%) antes da semana 2. Resultado: comentário "Decisão do dono" na #53.
- [ ] T5 Construir imagens mínimas reproduzíveis de Debian 13, Fedora bootc e AlmaLinux 10 Atomic v2, cada uma com receita e assinatura. Resultado: receitas no repositório e imagens que iniciam em VM.
- [ ] T6 Montar o espelho local (APT e registro OCI) e o fluxo de pendrive. Resultado: máquina em VM sem internet atualiza pelo espelho.
- [ ] T7 [humano] Disponibilizar as máquinas físicas, impressoras e tokens do laboratório e reinstalar cada máquina em duas bases. Resultado: máquinas prontas e registro de quem opera o espelho.
- [ ] T8 Spike de ABRoot em Debian em 6 máquinas dos estratos de 2 e 4 GB. Resultado: relatório de rollback e de bytes por atualização.

## Fase 1: bateria do laboratório

- [ ] T9 Escrever a bateria de rollback com corte de energia (10 repetições por finalista). Resultado: script e planilha de resultados.
- [ ] T10 [humano] Executar o corte de energia nas máquinas físicas. Resultado: planilha preenchida.
- [ ] T11 Rodar a bateria de contornos de `estacao/travas-shadow-ti` em cada finalista. Resultado: contornos bloqueados sobre tentados, por finalista.
- [ ] T12 [humano] Testar os modelos mais frequentes de impressora de Betim e as três famílias de token. Resultado: matriz modelo por base e forma de entrega do driver.
- [ ] T13 Medir atualização em link limitado (2 Mbit/s, 5% de perda) e offline. Resultado: bytes por atualização mensal e tempo, por finalista.
- [ ] T14 Registrar as horas-pessoa de cada operação (imagem nova, rebase, driver novo). Resultado: tabela por finalista.
- [ ] T15 Conferir o arquivo LICENSE de Exec Guard, ferramentas Pardus, mintupdate, mintinstall, mintsources, `security-misc` e ABRoot. Resultado: tabela de licenças com a decisão "pode redistribuir ou não".

## Fase 2: decisão e implementação do pipeline

- [ ] T16 Consolidar o relatório do laboratório e aplicar a regra de decisão (CA8). Resultado: relatório com a base recomendada por edição.
- [ ] T17 Redigir o rascunho do ADR da base com status "proposto" a partir do relatório. Resultado: `docs/adr/estacao/base-da-distro.md` atualizado.
- [ ] T18 [humano] O dono aceita ou ajusta a decisão da base e responde "uma ou duas bases". Resultado: comentário "Decisão do dono" na #2 e ADR com status atualizado.
- [ ] T19 Implementar o pipeline definitivo com SBOM e assinatura, usando o contrato de `seguranca/cadeia-de-software-segura`. Resultado: duas construções da mesma revisão com o mesmo digest dos artefatos reproduzíveis, ou lista do que difere.
- [ ] T20 [humano] Gerar e guardar as chaves de assinatura, com duas pessoas de acesso. Resultado: custódia registrada em `seguranca/cadeia-de-software-segura`.
- [ ] T21 Implementar o arquivo `build/pacotes-substituidos.yaml` e o teste de CI que reprova entrada sem dono ou sem data de retirada. Resultado: CI vermelha nos dois casos de teste.
- [ ] T22 Implementar os canais piloto, teste e estável e a ordem de atualização (réplica de identidade primeiro). Resultado: uma estação de teste promove da piloto para a estável em VM.
- [ ] T23 Teste de `full-upgrade` entre dois pontos da base com o repositório de sobreposição, em 10 máquinas. Resultado: zero intervenção manual.
- [ ] T24 Escrever o critério de abandono da base escolhida e o plano de saída. Resultado: seção no ADR da base.

## Fase 3: homologação Alpha por ondas

- [ ] T27 Definir o plano de ondas: estratos por perfil de hardware (RAM, nível de CPU, disco, firmware, GPU, periféricos), tamanho, critério de avanço e de parada. Resultado: documento do plano com os estratos e o sorteio reprodutível (semente registrada).
- [ ] T28 Gerar o sorteio estratificado a partir do inventário da prefeitura. Resultado: lista de máquinas por onda, sem dado pessoal, com semente e script versionados.
- [ ] T29 [humano] Aprovar o plano de ondas e o calendário com a prefeitura. Resultado: aprovação registrada.
- [ ] T30 [humano] Executar cada onda com a TI da prefeitura e coletar chamados. Resultado: relatório por onda com instalações concluídas, intervenções e chamados.
- [ ] T31 Consolidar o relatório de cada onda e propor avanço ou parada. Resultado: recomendação à aprovação humana.

## Fase 4: sustentação

- [ ] T25 Agendar a reconstrução semanal e o alerta de falha da CI. Resultado: histórico de quatro semanas sem falha ou com falhas tratadas.
- [ ] T26 [humano] Abrir contato com os mantenedores upstream que o dono indicar (Pardus, Zorin, Mint, Vanilla OS, Endless). Resultado: registro de contato em `produto/governanca-e-licencas`.
