# Spec produto/governanca-e-licencas — Governança, licenças, marca e contribuição

## 1. Contexto
A #11 pergunta qual licença usar, como tratar a marca "Estação Beta", quem aprova contribuições, o que fica aberto e como divulgar vulnerabilidades. A #14 reúne lições de distros governamentais anteriores: base mainstream, entidade mantenedora com parceiros e entrada por camadas. A #48 traz a decisão do dono de **custo zero de licença**, ajustada depois para **aceitar custos obrigatórios de plataforma**, como o Apple Developer Program. Outras decisões do dono valem aqui: política de licenças OSI/FSF (proposta), hard fork só com gatilho e upstream first com o ArtCraft.

## 2. Objetivo
Ter um conjunto curto e verificável de regras de licença, contribuição, marca e custo que a equipe (1 IA + 1–2 pessoas + comunidade) consiga aplicar por automação, com revisão humana só nas exceções.

## 3. Requisitos
- R1. Nenhum componente da Estação Beta ou do BETA Alicerce exige licença, assinatura ou edição paga (Premium, Enterprise, Pro) quando existe caminho livre.
- R2. Toda issue ou ADR que adote um componente declara que a função usada está na edição livre. Se a função só existe na edição paga, a saída é montar o equivalente com outros componentes ou deixar a função fora.
- R3. Taxas obrigatórias de plataforma são aceitas e ficam num registro com valor, periodicidade, quem paga (Beta ou prefeitura), a função que liberam e a data da última conferência. A lista inicial é: Apple Developer Program (push de MDM e gerenciamento de iOS, iPadOS e macOS), custo de registro do Android Enterprise ou da Android Management API (se houver), domínios e certificados sem opção gratuita, e D-U-N-S ou cadastro equivalente.
- R4. Um inventário de componentes lista, para cada um, a licença SPDX, se é aprovada pela OSI e/ou considerada livre pela FSF, e a edição usada. O inventário é gerado por script a partir das imagens e dos manifestos.
- R5. Componentes críticos (sistema base, navegador, escritório, identidade, gestão, segurança) só entram se a licença for aprovada pela OSI ou livre segundo a FSF (política em estado Proposto). Exceções exigem ADR.
- R6. Para componente cuja licença deixou de ser livre, a Beta mantém um espelho da última versão aberta, com o hash e a data, e registra o gatilho de substituição.
- R7. A política de contribuição é "upstream first": correção e melhoria vão ao projeto de origem, em especial ao ArtCraft, antes de qualquer patch local. Todo patch local tem issue de origem e prazo de reavaliação.
- R8. Hard fork só com gatilho registrado (abandono do projeto, mudança de licença para não livre, bloqueio de correção crítica por prazo definido, risco de segurança sem resposta). Sem o gatilho, a opção é integrar, configurar ou contribuir.
- R9. O repositório público contém código, documentação e configuração de referência. Segredos e configuração específica de órgão ficam fora, em repositório privado do órgão.
- R10. Existe `SECURITY.md` com canal e prazo de resposta para divulgação de vulnerabilidade, e `CONTRIBUTING.md` com fluxo de revisão e sign-off de origem (DCO).
- R11. A marca "Estação Beta" tem política escrita: uso permitido, uso de terceiros, variantes de outros governos e uso em produto modificado.
- R12. A licença do código próprio e dos artefatos da distro está definida e registrada em `LICENSE` na raiz, compatível com os componentes incluídos.
- R13. O CI falha quando um componente novo não consta no inventário, quando a licença não está na lista permitida, ou quando a edição paga é detectada.
- R14. A Beta publica a meta de economia só depois de um baseline medido em pilotos (sugestão a ratificar na pergunta Q5).

## 4. Critérios de aceite
- CA1 (R1, R2, R13). Um pull request de teste que adiciona um componente em edição paga falha no CI, e um que adiciona componente livre com declaração passa.
- CA2 (R3). O arquivo de custos obrigatórios tem uma linha para cada item da lista inicial de R3, com os campos preenchidos ou marcados "a confirmar" com data.
- CA3 (R4, R5). O inventário cobre 100% dos pacotes e imagens do build, e o relatório indica número de componentes por licença e as exceções à política.
- CA4 (R6). Para cada componente com risco de mudança de licença conhecido, existe espelho com hash verificável.
- CA5 (R7, R8). A tabela de patches locais está vazia ou cada linha tem issue upstream e prazo. O registro de hard forks está vazio ou cada linha tem gatilho.
- CA6 (R9, R10). `SECURITY.md` e `CONTRIBUTING.md` existem, e uma varredura de segredos no repositório público não encontra achados.
- CA7 (R11, R12). `LICENSE` e `docs/produto/politica-de-marca.md` existem e foram aprovados por pessoa.
- CA8 (R14). O texto público de economia não traz número sem baseline, universo e fonte.

## 5. Fora de escopo
- Escolha técnica dos componentes (cada spec de domínio decide).
- Parecer jurídico sobre a Fundação e a contratação (spec produto/operacao-gerenciada).
- Política de compras e licitação.
- Certificação de hardware (spec hardware/hardware-e-obsolescencia).

## 6. Dependências
- Specs: laboratorio/laboratorio-e-benchmarks (mesma onda, produz o inventário de pacotes), estacao/base-e-build (gera as imagens e o CI), aplicativos/beta-apps-artcraft (relação upstream), gestao/beta-control-uem (custos Apple e Android), seguranca/cadeia-de-software-segura (assinatura e SBOM).
- ADRs: `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/politica-de-licencas-osi-fsf.md` (Proposto), `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/contribuicao-upstream-artcraft.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/produto-nacional-betim-homologacao.md`.

## 7. Perguntas em aberto
- Q1 (#11). Qual licença vale para o código próprio e para os artefatos (GPL, MIT, Apache)? **[humano: dono e jurídico]**
- Q2 (#11). Qual é a política de marca para forks e variantes de outros governos?
- Q3 (#11). Quem aprova contribuições de governos e da comunidade (mantenedores, regra de dois olhos)?
- Q4 (#11). O projeto entra no Portal do Software Público Brasileiro? Que diretrizes do SPB se aplicam?
- Q5 (#14 pergunta 5). A meta de economia pública será a baseline medida em 5 pilotos ou outra? A sugestão registrada é a baseline.
- Q6 (#14 pergunta 1). A organização mantenedora é a Fundação com parceiros certificados (sugestão) ou um consórcio?
- Q7 (#48). Quais são os valores atuais dos custos obrigatórios (Apple, Android, D-U-N-S)? Estão "a confirmar".
- Q8 (#11). Qual é o prazo e o canal de divulgação de vulnerabilidades?
