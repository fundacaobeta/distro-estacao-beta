# Dossiê jurídico 0.1.0: perguntas para parecer

Anexo da issue #94 (`fundacaobeta/distro-estacao-beta`). Cada pergunta traz o trecho do repositório que a motiva e o que o repositório assume hoje. O documento não afirma conclusão jurídica nem conformidade: as suposições abaixo são hipóteses de trabalho, não posições da Fundação. Caminhos relativos à raiz do repositório.

## 1. Lei 14.133: contratar a Beta e descrever o produto no termo de referência
- **Pergunta:** qual enquadramento da Lei 14.133/2021 (dispensa, inexigibilidade ou licitação) vale para um órgão contratar o suporte e a operação gerenciada da Beta, e a citação da Estação Beta como exemplo de imagem de referência no termo de referência configura indicação de marca vedada?
- **Trecho:** `docs/specs/produto/operacao-gerenciada/spec.md` (Q4); `modelos/compras/termo-de-referencia-estacoes.md` (J1 a J7, em especial J4 e J5); `docs/adr/produto/modelo-comercial-aberto-20-por-cento.md` (Consequências).
- **O repositório assume hoje:** que o termo não cita marca nem modelo, que suporte e imagem são contratação separada da compra do equipamento, e que a natureza jurídica da Fundação (pública municipal, segundo o portal de Betim) ainda não foi analisada.

## 2. LGPD: telemetria de todo o parque
- **Pergunta:** a prefeitura como controladora e a Beta como operadora é o enquadramento correto para a telemetria do BETA Agente, e qual base legal do art. 7º ou 11 da LGPD sustenta a coleta de inventário, saúde e conformidade em máquinas de servidores?
- **Trecho:** `docs/adr/gestao/telemetria-regras-de-dados.md` (Decisão e Consequências); `docs/adr/gestao/telemetria-de-todo-o-parque.md`; `docs/specs/gestao/agente-beta/spec.md` (R15 e Perguntas abertas).
- **O repositório assume hoje:** a prefeitura é controladora e a Beta é operadora, com base legal e texto de transparência ainda por redigir (T28 do agente-beta).

## 3. LGPD: retenção dos dados de telemetria e de auditoria
- **Pergunta:** os prazos de 90 dias pesquisável e 12 meses em arquivo cifrado são adequados à finalidade e ao art. 46 e ao art. 15 e 16 da LGPD, e à Lei 12.965/2014 (Marco Civil) quando aplicável?
- **Trecho:** `docs/specs/gestao/inventario-auditoria-lgpd/plan.md` (tabela de retenção, linha de login); `docs/specs/gestao/extensao-navegador/spec.md` (pergunta #9).
- **O repositório assume hoje:** 90 dias e 12 meses como proposta, válida até decisão do encarregado e do jurídico.

## 4. LGPD: RIPD e agregação para a Fundação
- **Pergunta:** quem deve elaborar e assinar o Relatório de Impacto (RIPD) de cada prefeitura, e o envio de contagens agregadas por tenant à Fundação sai do escopo de dado pessoal?
- **Trecho:** `docs/adr/gestao/telemetria-regras-de-dados.md` (Consequências); `docs/adr/gestao/telemetria-agregada-para-a-fundacao.md`; `docs/specs/gestao/agente-beta/plan.md` (tabela de riscos, linha do RIPD).
- **O repositório assume hoje:** a Fundação vê só contagens agregadas por tenant, sem dado individual, e o RIPD é tarefa humana por prefeitura.

## 5. LGPD: extensão do navegador
- **Pergunta:** a coleta de domínio registrável (eTLD+1), contadores e método de login nos navegadores de servidores públicos exige consentimento, aviso ou outra base legal, e a minimização adotada é suficiente?
- **Trecho:** `docs/adr/gestao/extensao-navegador-escopo-de-coleta.md` (Decisão); `docs/adr/gestao/extensao-navegador-descoberta-saas.md` (Consequências); `alicerce/agente/contrato/beta.telemetria.v1.schema.json` (tipos `saas.uso` e `saas.login`, sem URL, título, e-mail nem usuário).
- **O repositório assume hoje:** coletar só o domínio e contadores, nunca URL, conteúdo, texto digitado nem dado de formulário.

## 6. ECA e a edição Escolar
- **Pergunta:** o filtro de DNS mais restrito e o perfil de laboratório para alunos, que podem ser crianças e adolescentes, exigem base legal específica (LGPD art. 14, ECA e a Lei 15.211/2025 quando aplicável) e algum registro ou aviso aos responsáveis?
- **Trecho:** `docs/adr/estacao/edicoes-lite-comum-escolar.md` (Contexto, edição Escolar); `docs/specs/estacao/travas-shadow-ti/modelo-de-ameacas.md` (ator Aluno).
- **O repositório assume hoje:** a Escolar é um rótulo de política com filtro de DNS mais restrito. Não há decisão registrada sobre coleta, sessão ou retenção de dado de aluno.

## 7. Licença do Stalwart (SELv3)
- **Pergunta:** o uso da edição aberta do Stalwart, com a checagem que falha se algum recurso Enterprise estiver ativo, evita infração à SELv3, e a Beta pode operar o servidor para vários órgãos sem licença Enterprise?
- **Trecho:** `docs/adr/servidores/workspace-sem-editor-nat-e-jitsi-por-oidc.md` (Consequências, item do Stalwart); `docs/specs/servidores/beta-workspace/plan.md` (tabela de componentes e riscos).
- **O repositório assume hoje:** o `verificar-sem-enterprise.sh` impede o uso de recursos Enterprise, e o parecer sobre a SELv3 continua pendente.

## 8. AGPL do Wazuh 5 e do Vaultwarden
- **Pergunta:** operar o Wazuh 5.x (AGPL-3.0) e o Vaultwarden (AGPL-3.0) como serviço para prefeituras, com modificações próprias, obriga a publicar o fonte a quais usuários, e a publicação como contribuição upstream ou fork público cumpre a obrigação?
- **Trecho:** `docs/adr/seguranca/wazuh-5-agpl.md` (Decisão); `docs/adr/servidores/gerenciador-de-senhas-vaultwarden.md` (Contexto e Consequências).
- **O repositório assume hoje:** toda modificação própria é publicada, e o uso do Vaultwarden com clientes oficiais do Bitwarden não tem suporte da Bitwarden.

## 9. Redistribuição de binários de terceiros e imagens derivadas
- **Pergunta:** a Beta pode distribuir imagens que incluem pacotes das bases (Debian, AlmaLinux, Fedora), firmware redistribuível e o driver NVIDIA instalado por exceção, e que obrigações de aviso e de oferta de código-fonte se aplicam a cada licença?
- **Trecho:** `docs/adr/estacao/workstation-driver-nvidia.md` (Contexto e Decisão); `docs/adr/aplicativos/confianca-icp-brasil-por-finalidade.md` (drivers de token não redistribuídos); `docs/specs/aplicativos/certificados-e-assinatura/spec.md` (R4); `modelos/compras/termo-de-referencia-estacoes.md` (J6).
- **O repositório assume hoje:** não redistribuir drivers de token, instalar o driver NVIDIA só por exceção a partir do repositório da base, listar firmware no SBOM e tratar o texto da licença NVIDIA como não verificado (`docs/specs/estacao/edicao-workstation/plan.md`).

## 10. Imagens geradas por IA nos sites
- **Pergunta:** quem detém os direitos de uso das ilustrações geradas por ferramenta de IA cujo modelo não foi informado, e que licença o repositório pode declarar para elas?
- **Trecho:** `apps/estacao/public/img/PROCEDENCIA.md` e `apps/alicerce/public/img/PROCEDENCIA.md` (nota final sobre licença de uso).
- **O repositório assume hoje:** as imagens foram geradas em 23/12/2026 pela ferramenta de IA do Codex, sem marcas nem pessoas reais, e a licença de uso aguarda decisão do dono.
