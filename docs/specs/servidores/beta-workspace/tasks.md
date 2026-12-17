# Tarefas — servidores/beta-workspace

`[humano]` marca o que um agente de IA não faz sozinho. O Workspace entra no 1.0 (decisão do dono), mas um serviço reprovado sai como experimental e não bloqueia a release.

## Fase 1 — Prova de conceito e medição

- [ ] T1 Subir Stalwart (edição aberta) e mailcow em laboratório com um domínio de teste. Resultado: comparação de esforço, entregabilidade e funções usadas.
- [ ] T2 Subir Nextcloud comunitário sem aplicativo de edição online, integrado ao Keycloak. Resultado: login único funcionando (parte do CA3).
- [ ] T3 Subir Jitsi Meet e Nextcloud Talk com login Keycloak. Resultado: reunião de teste com 10 participantes.
- [ ] T4 Federar Keycloak a Samba AD e a AD Microsoft e entrar nos quatro serviços. Resultado: CA3.
- [ ] T5 Testar migração de 20 caixas de teste do Microsoft 365 e do Google, e de volta (e-mail, agenda, contatos). Resultado: CA6. `[humano]` cria os tenants de teste e as contas.
- [ ] T6 Confirmar a licença do imapsync e a lista de funções de cada componente que a issue marca como "não verificado". Resultado: CA9.
- [ ] T7 Ler a documentação de coexistência (split delivery) de Microsoft e Google. Resultado: nota com limites de agenda e disponibilidade.
- [ ] T8 Medir dimensionamento de 500 caixas sem Kubernetes. Resultado: CA10.

## Fase 2 — Núcleo

- [ ] T9 Empacotar cada serviço como módulo do catálogo de `servidores/servidor-de-aplicacao`, com SBOM e assinatura. Resultado: CA1, instalação fatiada.
- [ ] T10 Gerar por código os registros de DNS de e-mail a partir do tenant. Resultado: texto entregue a quem opera a zona.
- [ ] T11 Configurar SPF, DKIM, DMARC (`p=none`), PTR, MTA-STS e TLS-RPT e o envio por retransmissor. Resultado: CA5. `[humano]` contrata ou libera o retransmissor e a porta 25.
- [ ] T12 Escrever o backup e o teste de restauração de caixa e de pasta. Resultado: CA7.
- [ ] T13 Guardar a última versão aberta de cada componente e testar a alternativa. Resultado: CA8.
- [ ] T14 Escrever o teste de varredura que reprova LibreOffice, Collabora, OnlyOffice e item pago. Resultado: CA2.
- [ ] T15 Verificar que nenhum DNS ou proxy do Workspace passa por Cloudflare. Resultado: CA4.

## Fase 3 — Aprovações e jurídico

- [ ] T16 `[humano]` Dono responde as perguntas em aberto 1 a 5 (editor online, retransmissor, servidor de e-mail, operação 24/7, dados em nuvem pública).
- [ ] T17 `[humano]` Jurídico: contrato de operador (LGPD), regras de arquivo público para e-mail de agente e transferência internacional do retransmissor.
- [ ] T18 `[humano]` Aprovar a lista de serviços que o órgão piloto liga.
- [ ] T19 Escrever as ADRs de e-mail e de ferramentas do Workspace depois da decisão do dono (fora desta spec; outro fluxo).

## Fase 4 — Entrega

- [ ] T20 Escrever o guia de coexistência com Microsoft 365 e Google e o procedimento de saída.
- [ ] T21 Escrever o runbook de reputação de IP e de lista de bloqueio. `[humano]` acompanha no dia a dia se o órgão contratar operação.
- [ ] T22 Atualizar a spec com as perguntas fechadas e o ROADMAP.
- [ ] T23 Incluir os módulos do Workspace e a matriz de versões na release 1.0 de teste (CA11).
- [ ] T24 `[humano]` Rever com o responsável do ROADMAP a onda deste domínio, hoje a 5, já que o Workspace entra no 1.0.
- [ ] T25 Ligar o milter do Stalwart (ou o rspamd) ao ClamAV do servidor do tenant, em conjunto com T7 de `seguranca/defesa-contra-malware`. Resultado: CA12.
