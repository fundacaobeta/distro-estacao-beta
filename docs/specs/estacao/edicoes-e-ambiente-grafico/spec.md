# Spec estacao/edicoes-e-ambiente-grafico — Edições Lite, Comum e Escolar, ambiente gráfico, visual e fontes

## 1. Contexto

O dono decidiu primeiro duas edições de cliente, **Lite** e **Comum** (#21, rodada 4), e depois acrescentou a **Escolar**: são três edições. Depois o dono acrescentou a **Workstation** como quarta edição (#21, 17/12/2026; `estacao/quarta-edicao-workstation`), especificada em `estacao/edicao-workstation`. A ideia anterior de três embalagens (leve, Plasma, estado da arte) e a de três edições por uso (ultraleve, portaria, uso diário) foram substituídas. Portaria e periféricos viram perfil escolhido no instalador. O ambiente gráfico ainda não está decidido e deve sair dos números do laboratório. A #38 pede que a experiência seja familiar a quem vem do Windows, inspirada no Zorin sem derivar dele. A #60 trouxe a primeira medição própria de RAM, de navegador, de agentes e de fidelidade de layout. Nela, as fontes métricas livres subiram a igualdade de paginação com a régua de 52% para 67% nos DOCX. O dono decidiu incluir também as fontes substitutas do Zorin, após conferir a licença.

## 2. Objetivo

Definir as edições Lite, Comum e Escolar (a Workstation é definida em `estacao/edicao-workstation`; piso de hardware, desktop, sessão, tema, layouts e fontes) e a forma de decidir o ambiente gráfico por medição em máquinas reais, mantendo no máximo dois ambientes gráficos.

## 3. Requisitos

- **R1. Edições Lite, Comum e Escolar.** Lite (2–4 GB de RAM, CPU antiga), Comum (4 GB ou mais) e Escolar. A Escolar tem filtro de DNS mais restrito e perfil de laboratório. Ela é um rótulo de política mais perfil, sem imagem própria (D33, 17/12/2026, `estacao/edicoes-lite-comum-escolar`). A quarta edição, a Workstation, é decisão do dono (#21, 17/12/2026) e tem spec própria (`estacao/edicao-workstation`; ADR `estacao/quarta-edicao-workstation`). Portaria é perfil de uso, definido em `estacao/instalador-e-provisionamento`.
- **R16. Escolar.** A edição Escolar usa o ambiente gráfico da Comum ou da Lite, sem desktop novo e sem imagem própria, de modo que há no máximo dois ambientes gráficos para manter (D33). O que a diferencia é o perfil de laboratório (offline, sem instalação, sessões efêmeras) e o filtro de DNS mais restrito. O servidor de filtragem é de `servidores/dns-e-filtragem` e o conteúdo do perfil é de `setores/perfil-escola`. A Escolar é uma edição que se escolhe no instalador, definida em `estacao/instalador-e-provisionamento`. Na estação, o rótulo vira `estacao/politicas/instalar.sh --edicao escolar --perfil <perfil>`. Só o perfil `escola` (aluno) recebe as travas de aluno e a sessão descartável. `escola-professor` e `escola-secretaria` recebem o mesmo conjunto da Comum (D24). No pendrive de teste, a Escolar é uma entrada de menu sobre a candidata Lite, com os mesmos arquivos (`laboratorio/pendrives-de-teste`).
- **R2. No máximo dois ambientes gráficos.** Candidatos da Lite: Xfce, LXQt. Candidatos da Comum: KDE Plasma, Xfce, GNOME, COSMIC. As combinações em disputa são: (a) Xfce na Lite e Plasma na Comum; (b) LXQt na Lite e Plasma na Comum; (c) um ambiente só nas duas edições.
- **R3. Lite cabe em 2 GB.** Com o navegador padrão (Chromium) e o WordCraft abertos, a máquina de 2 GB não entra em OOM em 8 horas de uso simulado.
- **R4. Sessão por hardware.** A Lite mantém X11 estável. O Plasma 6.8 é só Wayland. O instalador testa aceleração OpenGL por hardware antes de propor Plasma/Wayland, e a GPU legada tem política documentada.
- **R5. GPU legada.** NVIDIA Maxwell, Pascal e Volta usam o ramo 580 ou o `nouveau`, e Turing em diante usa o ramo aberto. A escolha é do instalador, não do usuário. Intel Ivy Bridge ou anterior em Plasma/Wayland é teste obrigatório.
- **R6. Acessibilidade.** Orca, lupa, alto contraste e teclado funcionam em todas as edições, inclusive no instalador com fala. Um usuário real de leitor de tela valida.
- **R7. Layout familiar ao Windows.** Painel embaixo, menu iniciar à esquerda com busca, bandeja à direita, relógio, alternância de janelas na barra e atalhos equivalentes. Existem de dois a três layouts (Clássico, Moderno e, opcionalmente, Nativo) em todas as edições, com o inicial definido por perfil.
- **R8. Tema, nome e arte próprios.** Nenhum logotipo, ícone, nome ou arte do Zorin ou da Microsoft. Código GPL do Zorin só entra com o arquivo LICENSE conferido.
- **R9. Fontes métricas livres.** A imagem inclui Carlito (Calibri), Caladea (Cambria), Liberation e Croscore (Arial, Times New Roman, Courier New e equivalentes), com a regra de fontconfig que liga o nome Microsoft à substituta.
- **R10. Substitutas do Zorin.** Taquoma (Tahoma) e Springald (Trebuchet MS), em OFL-1.1, entram depois de conferir a licença. Hindoe UI (Segoe UI), Fauxdana (Verdana), Intos (Aptos), Outfit Gothic (Century Gothic) e Smack Dab (Impact) entram só se a licença permitir redistribuir. Cada fonte vai empacotada com os avisos de copyright.
- **R11. Fontes da Microsoft não vão na imagem.** As Core Fonts não são embutidas na ISO. Instalação opcional por download na máquina depende de parecer jurídico.
- **R12. Medição em máquina real.** RAM ociosa, tempo de login e RAM livre com navegador e escritório abertos são medidos em máquinas reais de 2 GB e de 4 GB (estratos E1 e E2 do laboratório).
- **R13. Facilidade de travar a interface.** KDE Kiosk, dconf e as chaves de Xfce/LXQt são comparados por facilidade de travar a interface por política. O mecanismo de aplicação é de `estacao/politicas-da-estacao`.
- **R14. Mesas digitalizadoras e ArtCraft.** Mesa digitalizadora e os apps ArtCraft funcionam no desktop escolhido. O catálogo e as associações DOCX/XLSX/PPTX são de `aplicativos/beta-apps-artcraft`.
- **R15. Teste de usabilidade.** Dez ou mais servidores públicos executam uma tarefa de 10 minutos em Windows 10, em Zorin 18.2 Core e no protótipo da Beta, com erros e tempo registrados.

## 4. Critérios de aceite

- **CA1 (R2, R12).** Tabela com RAM ociosa, tempo de login e RAM livre com Chromium e WordCraft abertos, por desktop candidato, em máquinas reais de 2 GB e de 4 GB. Referência da #60 (contêiner Debian 13 arm64 com Xvfb, não máquina real): LXQt 88 <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=lxqtm,navegador=nenhum].pss_usuario_kib)/1024=88 --> a 122 MiB, MATE 142 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=mate,navegador=nenhum].pss_usuario_kib)/1024=142 -->, Xfce 160 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=xfce,navegador=nenhum].pss_usuario_kib)/1024=160~1 -->, Plasma 462 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=plasma,navegador=nenhum].pss_usuario_kib)/1024=462~1 --> (o `plasmashell` usa 265 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl re:/plasmashell:(\d+)/=265~1 -->). Na máquina real, os números podem diferir e são os que valem.
- **CA2 (R3).** Soma medida de sessão, Chromium (3 sites de governo), agentes e WordCraft cabe em 2 GB com o sistema base incluso. Referência da #60, sem o sistema base: LXQt + Chromium cerca de 1,13 GB, Xfce + Chromium cerca de 1,17 GB, Xfce + Firefox ESR cerca de 1,66 GB. Sem OOM em 8 horas.
- **CA3 (R2).** Navegador: Chromium usa cerca de 665 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl ([sessao=xfce,navegador=chromium].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024=665~1 --> contra cerca de 1.155 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl ([sessao=xfce,navegador=firefox].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024=1155~1 --> do Firefox ESR com 3 sites (diferença de cerca de 40% <!-- evidencia: lab/resultados/rodada-1/de.jsonl 100*(1-([sessao=xfce,navegador=chromium].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024/(([sessao=xfce,navegador=firefox].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024))=40~3 -->). Repetir em máquina real.
- **CA4 (R2).** A decisão (a), (b) ou (c) está registrada com os números de CA1 e o custo de QA por ambiente adicional. O dono aceita decidir pelo laboratório.
- **CA5 (R4, R5).** Em máquina com GPU Intel de geração Ivy Bridge, o Plasma/Wayland ou inicia, ou o instalador cai para a Lite. A política de GPU legada está escrita.
- **CA6 (R6).** Matriz de acessibilidade por edição preenchida, com resultado de um usuário real de leitor de tela.
- **CA7 (R7).** Protótipo dos layouts Clássico e Moderno em pelo menos duas edições (Plasma e leve), com captura de tela e lista de componentes.
- **CA8 (R8).** Parecer jurídico sobre marca, trade dress e reuso do código GPL do Zorin registrado.
- **CA9 (R9, R10).** `fc-match Calibri` retorna Carlito e `fc-match Cambria` retorna Caladea na imagem. A tabela de licenças das fontes substitutas está preenchida com o arquivo de licença de cada uma.
- **CA10 (R9, R10).** Repetição do teste de layout da #60 (corpus de 99 DOCX de prefeituras, LibreOffice só como régua de laboratório) com as fontes da imagem: mesmo número de páginas em pelo menos 67% dos DOCX (valor com Carlito, Caladea e Tahoma do Wine) e, com Taquoma, Springald e as substitutas de Segoe UI e Verdana, o valor medido é registrado. As fontes usadas no corpus: Arial em 89 documentos, Times New Roman 87, Calibri 68, Tahoma 55, Segoe UI 35, Courier New 32, Verdana 21, Cambria 20.
- **CA11 (R13).** Tentativa de mudar papel de parede, bloquear tela e painel pela interface falha em todas as edições, com a política aplicada.
- **CA13 (R16).** A Escolar instalada em VM aplica o filtro de DNS mais restrito e o perfil de laboratório, sem instalar desktop adicional além do usado na Lite ou na Comum. Uma consulta a domínio bloqueado só na Escolar falha nela e passa na Comum.
- **CA12 (R15).** Resultado do teste de usabilidade registrado com N ≥ 10.

## 5. Fora de escopo

- Edição "estado da arte". A quarta edição, Workstation, está em `estacao/edicao-workstation`. COSMIC como padrão, Hyprland e niri: a sugestão da #21 é tratar COSMIC como piloto sem suporte e deixar os compositores tiling de fora, mas o dono não respondeu. As edições decididas não os incluem.
- GNOME como desktop, exceto exigência comprovada de um órgão (o app do Intune para Linux exige GNOME).
- Motor de documentos, associações de arquivo e fidelidade de layout do WordCraft: `aplicativos/beta-apps-artcraft`.
- Escada de compatibilidade Windows e detecção de `.exe` (Exec Guard): `aplicativos/compatibilidade-windows`. Esta spec só exige que o aviso siga o tema.
- Web apps de Microsoft 365 e Google por política do Chromium: `estacao/navegador-gerenciado`.
- Seleção da edição pelo instalador: `estacao/instalador-e-provisionamento`.
- Parceria ou OEM com o Zorin, e derivar do Zorin (Ubuntu 24.04, GNOME, marca de uso não comercial).

## 6. Dependências

- Specs: `laboratorio/laboratorio-e-benchmarks` (máquinas e método), `estacao/base-e-build` (a base restringe o desktop: bases imutáveis não trazem Xfce nem LXQt prontos), `estacao/instalador-e-provisionamento`, `estacao/politicas-da-estacao`, `aplicativos/beta-apps-artcraft`, `aplicativos/compatibilidade-windows`, `hardware/hardware-e-obsolescencia`, `produto/governanca-e-licencas` (parecer jurídico).
- ADRs: `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/estacao/fontes-metricas-livres.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/visual-inspirado-no-zorin.md` (proposto), `docs/adr/estacao/base-da-distro.md` (proposto), `docs/adr/aplicativos/escritorio-somente-artcraft.md`.

## 7. Perguntas em aberto

- Qual combinação de ambiente gráfico (a, b ou c)? O dono precisa aceitar decidir pelo laboratório (#21, rodada 4).
- A Lite em 2 GB com CPU v1 é relevante no parque? Se for e a base escolhida for imutável sem desktop leve, a Lite usa segunda base, imagem própria ou só existe para 4 GB (#21, P6).
- Piso de hardware da Escolar: herda o do ambiente gráfico que usar (Lite ou Comum). A decisão D33 fecha a questão da imagem própria. Falta só medir no parque escolar qual das duas bases cada laboratório recebe.
- Algum aplicativo ou periférico de Betim exige X11 na Comum? (#21, pergunta 4)
- Quantos layouts oferecer e qual o padrão: sugestão de dois ou três (#38, P2).
- Aceita Core Fonts como instalação opcional por download, ou só as métricas livres? Depende do parecer jurídico (#38).
- Como o usuário troca de edição depois de instalado sem reinstalar? (#21, pergunta 7)
- Matriz de acessibilidade é a mesma em todas as edições? (#21, pergunta 6)
- Quem mantém o tema comum? Com a equipe mínima, a sugestão é a IA manter e uma pessoa aprovar (#21, pergunta 4).
