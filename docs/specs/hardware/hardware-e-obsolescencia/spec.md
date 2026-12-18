# Spec hardware/hardware-e-obsolescencia — Linha de hardware, certificação, periféricos e vida útil

## 1. Contexto
A #36 mediu as compras públicas de computadores de 2015 a 2026 (coleta de 15/12/2026): 2.842 itens federais de 2015–2020 (Compras.gov.br legado), 15.740 registros de preço de 2021–2026 e 12.572 editais do PNCP. Até 2019 a maior parte das compras era HDD com até 8 GB. O SSD passou a maioria em 2020 (55% só SSD). A #24 trata do fim do suporte do Windows 10 (14/10/2025) e da política de vida útil. A #23 trata da linha de hardware, da certificação, da garantia e do recondicionamento. A #31 trata de periféricos legados (impressoras, scanners, biometria, catracas, câmeras). O parque de referência é Betim, com mais de 7 mil máquinas.

## 2. Objetivo
Definir como a Beta classifica, certifica e prolonga a vida do hardware do setor público: pisos por edição, regra automática de classificação do inventário, lista de hardware testado, lista de periféricos com status e kit de upgrade HDD → SSD. Tudo executável com 1 IA + 1–2 pessoas + comunidade, e a parte física feita por pessoas.

## 3. Requisitos
- R1. A distro aceita máquinas de 64 bits com 2 GB de RAM ou mais (Lite) e não aceita 32 bits, conforme `estacao/edicoes-lite-comum-escolar` (a Escolar herda o piso do desktop que usar, segundo `estacao/base-e-build`).
- R2. Cada edição publica um **piso de hardware** por versão: RAM, nível de instruções da CPU (x86-64 v1, v2 ou v3), tipo de disco, firmware e GPU. O piso sai de medição em máquina real (spec laboratorio/laboratorio-e-benchmarks).
- R3. A classificação **Pleno, Estendido ou Fim de vida** é calculada por regra sobre o inventário (RAM, CPU, disco, TPM, firmware, drivers), sem depender da idade da máquina.
- R4. Existem três níveis de certificação: **Certificada**, **Compatível** e **Não recomendada**. A lista é pública, com modelo, data, versão testada, edição recomendada e resultado por teste.
- R5. A bateria mínima de testes de certificação cobre: boot UEFI e BIOS legado, suspensão e retomada, Wi-Fi e Ethernet, áudio, webcam, TPM 2.0, impressão, leitor de cartão ou token ICP-Brasil, tela e brilho, leitor de tela, GPU 2D/3D por edição e atualização de firmware pelo `fwupd`.
- R6. A homologação começa pelos modelos mais comprados: Positivo (Master N844/N644), Lenovo ThinkCentre M75q, Daten, Acer, Dell e Samsung XE310XDA/XE340XDA, nessa ordem de preparação das amostras, ajustada pelo parque real de Betim.
- R7. O dimensionamento do mercado usa os dados da #36 com universo, fonte e limites: ver as taxas de CA1 a CA3.
- R8. Máquina com 4 GB e HDD recebe oferta de SSD antes de ser classificada como fim de vida. O ganho do SSD é medido antes de ser prometido (laboratório L6).
- R9. Há um procedimento de recondicionamento: coleta, apagamento seguro de dados (LGPD), teste, troca de peças, instalação da edição, selo e destino do descarte.
- R10. O hardware novo comprado pela Beta ou indicado a órgãos tem firmware publicado no LVFS (ou compromisso de publicar), conferido por modelo.
- R11. Existe lista de periféricos prioritários com status: **suportado**, **em convivência (máquina Windows)**, **não suportado**. Impressoras e tokens são prioridade. Biometria, ponto, catraca e câmera ficam em convivência, em máquina Windows gerenciada pelo BETA Control, no piloto (degrau 4 de `aplicativos/compatibilidade-windows`; Windows remoto e VM não são usados).
- R16. O inventário usa os estratos de perfil de hardware das ondas de homologação Alpha, que cobrem a prefeitura inteira em ondas sorteadas (spec laboratorio/laboratorio-e-benchmarks), e a classificação de R3 é calculada sobre o parque inteiro de Betim.
- R12. Um levantamento do parque de pelo menos dois órgãos (Betim e outro) registra quantidade, geração de CPU, RAM, disco e TPM, para estimar quantas máquinas estão abaixo do piso do Windows 11.
- R13. A base de compras (script em `pesquisa/compras/`) identifica, por município, o que foi comprado e quando, como painel interno de mercado. Os dados são públicos.
- R14. A Beta comunica a data de fim de suporte por geração de hardware com 12 meses de aviso.
- R15. Nenhuma máquina tem suporte além do menor prazo entre kernel/base, driver gráfico e navegador.

## 4. Critérios de aceite
- CA1 (R7). A spec e os documentos derivados citam, da #36, a RAM por ano (≤ 4 GB / 5–8 GB / > 8 GB): 2015: 86/11/3; 2018: 17/64/19; 2020: 13/21/67; 2024: 9/2/89; 2026: 26/6/69. Para 2015–2018 alertam que 85–97% dos itens não tinham RAM legível.
- CA2 (R7, R8). Citam o armazenamento: 2015–2017 de 94–98% só HDD; 2019 64% só HDD; 2020 55% só SSD; 2024–2026 de 82–88% só SSD. O sistema operacional pedido é proprietário em 79–92% (2015–2019) e 93–99% (2020–2026).
- CA3 (R7). Citam o preço mediano nominal (desktop R$ 3.178 em 2015, R$ 5.690 em 2026; notebook R$ 2.540 em 2015, R$ 4.990 em 2026) e os limites: o valor de 2025 foi descartado por registro fora da escala, a contagem do PNCP é um piso, e CPU e TPM são inferidos pelo ano.
- CA4 (R2, R3). A regra de classificação roda sobre o inventário real de Betim e classifica 100% das máquinas inventariadas, com a tabela por nível.
- CA5 (R4, R5, R6). A primeira lista de certificação tem pelo menos um modelo por perfil escolhido, com resultado de cada teste de R5 (passou, falhou ou não testado).
- CA6 (R8). Em quatro máquinas (2 GB, 4 GB com HDD, 4 GB com SSD, 8 GB), o laboratório registra boot e abertura de aplicativos antes e depois do SSD.
- CA7 (R9). Uma máquina de Betim passa pelo procedimento de recondicionamento completo, com certificado de apagamento.
- CA8 (R10). Cada modelo certificado tem a coluna "firmware no LVFS" preenchida (sim, não ou a publicar).
- CA9 (R11). A lista de periféricos cobre os 30 modelos de impressora mais frequentes de Betim (ou todos, se forem menos), com status e forma de entrega do driver.
- CA10 (R12). O levantamento de dois órgãos publica as contagens sem dado pessoal.
- CA11 (R13). O painel lista, para os 3.192 municípios com editais de computador no PNCP (2021–2026, piso), o ano e o tipo da última compra encontrada.
- CA12 (R14, R15). Existe tabela de fim de suporte por geração de CPU com data e aviso.

## 5. Fora de escopo
- Fabricar ou importar hardware com marca própria. A pergunta de modelo de fornecimento está em aberto e a spec assume que a Beta só certifica e indica (ver Q1).
- Câmeras de vigilância e segurança pública.
- Margem de preferência, PPB e regras de compra (parecer jurídico à parte).
- Edição escolar para Chromebooks (spec setores/perfil-escola), exceto o teste de firmware, que fica aqui.
- Contrato de impressão por página (posição a definir; ver Q6).

## 6. Dependências
- Specs: laboratorio/laboratorio-e-benchmarks (medições, inventário e scripts em `pesquisa/compras/`), estacao/base-e-build (nível de CPU exigido pela base), estacao/edicoes-e-ambiente-grafico (pisos de RAM por edição), gestao/inventario-auditoria-lgpd (inventário e apagamento), setores/perfil-escola (Chromebooks), aplicativos/certificados-e-assinatura (tokens), gestao/beta-control-uem.
- ADRs: `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/estacao/base-da-distro.md` (Proposto), `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)), `docs/adr/produto/produto-nacional-betim-homologacao.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/custo-zero-de-licenca.md`. Não há ADR de hardware na lista atual. O ADR "Linha de hardware e certificação", pedido nos critérios da #23, é uma proposta a decidir (ver tarefa T21).

## 7. Perguntas em aberto
- Q1 (#23 P1). A Beta fabrica, revende hardware de parceiros certificados (sugestão) ou só certifica?
- Q2 (#23 P2). Quantos perfis entram no catálogo inicial: os cinco ou três (desktop padrão, thin client e mini PC, notebook escolar), com laboratório e servidor por projeto (sugestão)?
- Q3 (#23 P3, #24). Recondicionados: vender com selo e garantia menor para perfis leves (sugestão) ou não vender? Quem emite o certificado de apagamento e de descarte?
- Q4 (#23 P4). Exigir PPB dos parceiros e de quais perfis? Depende de parecer jurídico sobre PPB, margem de preferência e Decreto 7.174. **[humano: jurídico]**
- Q5 (#24 P1, P3, P4). O piso de suporte pleno é 4 GB, com 2 GB estendido (sugestão)? A vida útil se baseia em piso e componentes (sugestão) e quem faz e paga a troca de peças? A RAM mínima de 2 GB e os 64 bits já são decisão (Lite), mas o piso de CPU depende da base escolhida.
- Q6 (#31 P1 a P3). Reaproveitar e comprar novo por perfil (sugestão), tratar biometria e ponto por convivência (sugestão) e começar por lista interna de compatibilidade antes de um selo aberto (sugestão)? Posição sobre contrato de impressão com cobrança por página.
- Q7 (#36 P1 a P3). Usar a base de compras como ferramenta de vendas, vender o kit SSD e tratar Chromebooks escolares depois do fim do suporte do ChromeOS (testando antes o firmware com Coreboot ou MrChromebox nos XE310XDA e Positivo)? As três respostas têm só sugestão.
- Q8 (#24 pergunta 1). Quantas máquinas dos órgãos-alvo estão abaixo do piso do Windows 11? Só o levantamento responde (R12).
