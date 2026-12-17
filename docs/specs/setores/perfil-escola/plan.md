# Plano — setores/perfil-escola

## 1. Arquitetura
- **Perfil como configuração:** o perfil Escola é um conjunto declarativo de pacotes, políticas e papéis. O instalador o escolhe (`docs/adr/estacao/instalador-pergunta-o-uso.md`) e o BETA Control o mantém. O formato é da spec `estacao/instalador-e-provisionamento`. Este plano só preenche o conteúdo.
- **Papéis:** aluno, professor e secretaria são grupos com política própria (instalação bloqueada, mídia, sessão efêmera no aluno).
- **Edição Escolar:** edição própria, além da Lite e da Comum, com filtro de DNS restrito por padrão. O perfil de uso Escola soma pacotes e papéis a ela. O que cabe em 2 GB é decidido pela medição de RAM e GPU.
- **Filtro de DNS restrito:** a edição Escolar aponta por padrão para a política de DNS restrita de `servidores/dns-e-filtragem`. A configuração vem do tenant (`gestao/configuracao-como-codigo`) e a TI da secretaria pode relaxá-la com registro.
- **Login Google:** a estação autentica pelo Keycloak, que faz o broker com a conta Google. O contrato e o servidor são de `identidade/servidor-de-identidade` e `identidade/identidade-na-estacao`.
- **Cache local por unidade:** um espelho de pacotes e de imagens, em máquina da escola ou em ponto regional, atende as estações da unidade. A estação tenta o cache primeiro e a internet em seguida. Se não houver cache, ela segue o fluxo normal.
- **Atualização:** imagem atômica com rollback e janela fora do expediente. A base imutável é preferida (proposta).
- **Offline:** login com credencial em cache (contrato de `identidade/servidor-de-identidade`), documentos locais, impressão local e apps instalados. O que precisa da rede é declarado.
- **Filtro e proteção de menores:** DNS filtrado e políticas do navegador gerenciado (`servidores/dns-e-filtragem`, `estacao/navegador-gerenciado`).
- **Gestão sem TI local:** inventário, atualização e reimagem remotos pelo BETA Control, com chamado.

## 2. Componentes escolhidos e licenças
| Componente | Função | Licença | Observação |
|---|---|---|---|
| WordCraft, GridCraft, DeckCraft, PdfCraft | Escritório | MIT ou Apache-2.0 | Alfa. Ver `aplicativos/beta-apps-artcraft` |
| GeoGebra | Matemática | GPL-3.0 para o código, com termos próprios para materiais. Conferir | Entrada só após conferência |
| Scilab, Octave | Cálculo científico | GPL-2.0+ ou CeCILL, GPL-3.0+ | Homologado |
| Stellarium | Astronomia | GPL-2.0+ | Homologado |
| Scratch (offline), Thonny, Arduino IDE | Programação e robótica | BSD-3, MIT, AGPL-3.0 e GPL (conferir cada um) | Arduino IDE sob AGPL: conferir a política OSI/FSF |
| Krita, Kdenlive, Audacity, Inkscape | Arte e vídeo | GPL-2.0+ ou 3.0+ | Homologado |
| Orca | Leitor de tela | LGPL-2.1+ | Padrão |
| Veyon (a avaliar) | Controle do professor | GPL-2.0 | Entra só após avaliação |
| Chromium | Navegador | BSD-3-Clause | Padrão do ADR |
| Keycloak | Broker de identidade (login Google) | Apache-2.0 | Dono do contrato: `identidade/servidor-de-identidade` |
| Resolvedor de DNS com filtragem | DNS restrito da edição Escolar | A definir em `servidores/dns-e-filtragem` | Escolher o de menor manutenção |
| Espelho de pacotes e cache pull-through de registro OCI | Cache por unidade | A escolher na PoC | Escolher o que dá menos manutenção |
| Fontes métricas | Layout de documentos | OFL-1.1 e Apache-2.0 | Vêm de `aplicativos/beta-apps-artcraft` |

As licenças acima são do conhecimento geral. Cada item é conferido na entrada do catálogo (critério 1 de #8) antes de entrar na imagem.

## 3. Contratos
- **Perfil Escola:** lista de `id` do catálogo de `aplicativos/beta-apps-artcraft`, por papel e por edição. O formato pertence a `estacao/instalador-e-provisionamento`.
- **Requisitos de hardware:** tabela de RAM, CPU, GPU e disco por papel e por edição, publicada pela spec `hardware/hardware-e-obsolescencia` e preenchida pelas medições.
- **Cache da unidade:** endpoint de pacotes e de imagens, com assinatura verificada na estação. O cache não é fonte de confiança, e a assinatura continua sendo da Beta.
- **Funções offline:** lista em arquivo versionado com teste associado (`funcoes-offline.yaml`).
- **Indicador de uso:** horas de laboratório por escola, por `gestao/inventario-auditoria-lgpd`, sem dado pessoal do aluno.

## 4. Decisões
- ADRs: `docs/adr/estacao/instalador-pergunta-o-uso.md`, `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/identidade/identidade-multiprovedor-keycloak.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/imutavel-preferido.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`.
- **Escolhas locais (premissas até o dono decidir):**
  1. O modelo para links ruins é cache local por unidade, com a estação autônoma nas funções críticas (sugestão de #30).
  2. Conviver com Google Workspace for Education, sem substituí-lo, com login Google via Keycloak (decisão do dono) e política do Chromium para os web apps.
  2a. Filtro de DNS restrito por padrão na edição Escolar (decisão aprovada do dono). A lista de categorias é proposta pelo agente e aprovada por pessoa [humano].
  3. Sem serviço de Wi-Fi no piloto, só guia (sugestão de #30).
  4. A escolha do cache usa o que já existe. Código novo só se nenhuma ferramenta atender (`desenvolver-o-minimo`).
  5. O catálogo pedagógico começa pequeno e cresce por demanda da escola, pois manutenção de muitos apps não cabe na equipe.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Apps ArtCraft em alfa, pt-BR de GridCraft (~43%) e DeckCraft (0%) | Prioridade de contribuição upstream e aviso ao professor |
| Orca com falha no WordCraft | Declarar a limitação e priorizar no upstream |
| GPU antiga e 2 GB | Medir na Lite, deixar PhotoCraft e VectorCraft fora quando não couberem |
| Filtro de DNS restrito bloqueia site legítimo | Lista revisada com a secretaria, exceção por política com registro |
| Link ruim e pouca banda | Cache local, atualização em janela noturna |
| Queda de energia | Imagem atômica, rollback, nobreak recomendado |
| Escola sem TI | Gestão remota, reimagem remota, guia de suporte |
| Privacidade de crianças (LGPD Art. 14) | Sem telemetria, sem dado local do aluno, retenção mínima |
| Arduino IDE sob AGPL e GeoGebra com termos mistos | Conferir antes de incluir, trocar por equivalente se necessário |
| Equipe pequena | Perfil enxuto e formação por material da Fundação |

## 6. Estratégia de teste
- **Instalação limpa por papel:** lista de pacotes, ausência de LibreOffice, associação de formatos.
- **DNS restrito:** categorias bloqueadas na edição Escolar e liberadas na Comum, em instalação nova.
- **Login Google:** entrar na estação com conta Google via Keycloak, com o servidor de identidade de teste.
- **Aluno:** login duplo para provar a sessão limpa, teste de instalação e de mídia removível.
- **Offline:** link cortado, instalação pelo cache, funções de R11.
- **Energia:** corte durante a atualização, 10 vezes, em hardware de teste [humano].
- **Rede lenta:** tráfego limitado, medição de reimagem e de atualização.
- **Acessibilidade:** Orca real com usuário [humano].
- **Desempenho:** RAM e abertura em 2 GB e 4 GB com GPU antiga.
- **Piloto:** uma ou duas escolas, com indicador de horas de uso [humano].
