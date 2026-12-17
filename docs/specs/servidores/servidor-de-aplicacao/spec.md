# Spec servidores/servidor-de-aplicacao — Servidor de aplicação (Dokploy núcleo, catálogo OCI, backup e atualização)

## 1. Contexto

A edição servidor da Estação Beta tem o papel Aplicação, que hospeda os apps do órgão em contêineres (#15, #17). O Dokploy é o painel escolhido, mas o repositório dele tem uma pasta `/proprietary` sob a licença "Dokploy Source Available", que exige acordo comercial para uso em produção. Nessa pasta ficam os roteadores `sso`, `audit-log`, `custom-role`, `scim` e `forward-auth` (escopo comercial exato não verificado). A prova de 17/12/2026 confirmou que são três pastas `proprietary` e que a imagem oficial as distribui (`alicerce/servidor/poc/ESTUDO.md`). O dono decidiu não pagar nada (comentário "Decisão do dono" em #17): usar só o núcleo Apache-2.0 e resolver SSO e auditoria fora do Dokploy. A #20 define a operação da "distro completa" (backup, recuperação de desastre, monitoramento, atualização); esta spec cobre essa operação **apenas para o papel Aplicação**.

## 2. Objetivo

Entregar um servidor de aplicação que um órgão sem TI consiga manter: Dokploy só com o núcleo Apache-2.0, login único e trilha de auditoria feitos fora do Dokploy, catálogo de apps portátil, backup com restauração testada e atualização com retorno. Tudo com custo de licença zero e com o mínimo de peças para operar.

## 3. Requisitos

- **R1.** O Dokploy instalado vem do código sob Apache-2.0 e **não contém** a pasta `/proprietary` nem código dela (verificável por varredura do artefato e da imagem).
- **R2.** Nenhuma função usada no piloto depende de roteador ou recurso de `/proprietary` (lista de funções usadas conferida contra a pasta).
- **R3.** O painel do Dokploy e cada app interno ficam atrás de um proxy com autenticação OIDC no Keycloak (oauth2-proxy ou equivalente OSI), sem expor o painel direto à internet. Só o grupo `beta-ti` abre o painel. O painel não publica porta própria; o Dokploy mantém uma conta local da TI, sem ligação técnica com o Keycloak.
- **R4.** A auditoria de acesso (quem entrou, quando, em qual app) vem dos logs do proxy e do host, com retenção definida e exportável. Não depende do `audit-log` do Dokploy.
- **R5.** O uso de Cloudflare se limita a Workers e Access, conforme `servidores/cloudflare-somente-workers-e-access`. Nenhum componente exige DNS, proxy, Tunnel ou WAF da Cloudflare. O Access é opcional.
- **R6.** O catálogo de apps é um conjunto de imagens OCI mais arquivos compose (ou helm), com imagens fixadas por digest e publicadas com SBOM e assinatura.
- **R7.** Nenhum componente do papel Aplicação exige licença paga. Existe uma lista de componentes com licença, conferida na release.
- **R8.** Backup do papel Aplicação cobre: banco e `/etc/dokploy` do Dokploy, volumes e bancos das apps, estado do OpenTofu do tenant e chaves. Segue 3-2-1 com cópia fora do órgão cifrada. Uma restauração completa é testada em laboratório.
- **R9.** Atualização do servidor de aplicação usa janela, snapshot antes e retorno (rollback). Dokploy, Docker e as apps têm versões fixadas e testadas em conjunto numa matriz de compatibilidade da release. A atualização pelo painel fica desativada (a rota recusa); a versão nova entra pelo pipeline da Beta, com imagem compilada, assinada e fixada por digest.
- **R10.** Observabilidade mínima (métricas e logs) avisa sobre disco, validade de certificado, backup não concluído e contêiner parado. O alerta chega ao consórcio ou parceiro, não ao órgão sem TI.
- **R11.** Existe saída documentada: o catálogo roda também em Coolify (Apache-2.0) ou k3s com Argo CD, provado com um app de exemplo.
- **R12.** A configuração do servidor (domínios, apps, política de backup) fica no repositório do tenant, como código, e não em cliques no painel.
- **R13.** No porte P (uma máquina), o papel Aplicação coexiste com a identidade na mesma caixa. Uma prova de conceito mede a pegada com Incus (nó único) e sem hipervisor. A Beta é neutra quanto ao hipervisor: a edição servidor roda em VM ou em máquina física de qualquer hipervisor, e o Proxmox fica documentado como opção, não como base (`servidores/hipervisor-neutro`, D15).

## 4. Critérios de aceite

- **CA1 (R1, R2).** Varredura da imagem e do repositório usados no build não encontra o caminho `proprietary/`. Um app de exemplo é implantado, atualizado e removido sem erro de "licença necessária".
- **CA2 (R3, R4).** Acesso ao painel sem login Keycloak retorna redirecionamento ao login, nunca o painel. Usuário fora do grupo `beta-ti` recebe 403. O log do proxy registra usuário, app e horário de 100% dos acessos do teste. Provado em laboratório (`poc/proxy-testar.sh`), em http; falta o teste com https e a retenção do log (T13).
- **CA3 (R5, R7).** A lista de componentes não contém item com licença paga ou fora de OSI/FSF nos componentes críticos. Uma varredura de configuração não encontra registro DNS, Tunnel ou proxy Cloudflare.
- **CA4 (R6).** Cada imagem do catálogo tem digest fixo, SBOM e assinatura verificáveis pelo fluxo de `seguranca/cadeia-de-software-segura`.
- **CA5 (R8).** Teste de restauração: um tenant de laboratório é apagado e recriado a partir do repositório do tenant mais o backup, com apps funcionando. RPO e RTO medidos ficam dentro das metas premissa: porte P RPO 24 h e RTO 2 dias; porte M RPO 4 h e RTO 8 h.
- **CA6 (R9).** Atualização de teste termina com o retorno ao estado anterior em um caso de falha injetada, com dados intactos.
- **CA11 (R10).** Há um quadro comparativo das quatro pilhas com licença verificada na fonte (Grafana, Loki, Prometheus, Elasticsearch, OpenSearch, Zabbix), memória e disco medidos no porte P e esforço de manutenção estimado.
- **CA7 (R10).** Parar um contêiner e encher o disco do laboratório gera alerta ao destino configurado.
- **CA8 (R11).** O app de exemplo sobe na alternativa (Coolify ou k3s com Argo CD) a partir do mesmo catálogo, sem reescrever as imagens.
- **CA9 (R12).** Mudança feita só no painel é detectada como deriva e o próximo ciclo a reverte ou alerta.
- **CA10 (R13).** Relatório de memória e CPU com identidade e aplicação na mesma máquina, para o hardware mínimo do porte P.

## 5. Fora de escopo

- Serviços de base da #20 que não são do papel Aplicação: arquivos (Samba), impressão, DHCP, implantação PXE, espelho de pacotes. São da spec `servidores/servicos-de-base`.
- Diretório e Keycloak: dono é `identidade/servidor-de-identidade`.
- Escolha de hipervisor por porte (neutro, `servidores/hipervisor-neutro`), Harvester, borda de rede (OPNsense) e UCS: não entram no MVP desta spec.
- Contrato de operação gerenciada e preço: `produto/operacao-gerenciada`.
- Contratar licença comercial do Dokploy (descartado pelo dono).

## 6. Dependências

- Specs: `identidade/servidor-de-identidade` (dono do contrato OIDC e dos realms), `gestao/configuracao-como-codigo` (dono do contrato do tenant), `seguranca/cadeia-de-software-segura`, `seguranca/deteccao-e-resposta`, `estacao/base-e-build`, `produto/operacao-gerenciada`, `servidores/dns-e-filtragem`.
- ADRs: `servidores/edicoes-servidor-keycloak-dokploy`, `servidores/dokploy-nucleo-compilado-pela-beta`, `servidores/cloudflare-somente-workers-e-access`, `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `gestao/tudo-como-codigo`, `gestao/opentofu-em-vez-de-terraform`, `identidade/identidade-multiprovedor-keycloak`, `estacao/base-da-distro`.

## 7. Perguntas em aberto

Sem decisão do dono registrada nas issues (as sugestões entram como premissa no plano e podem ser revogadas):

1. **Observabilidade padrão (#20, pergunta 3).** Por orientação do dono, comparar quatro pilhas: (a) Prometheus, Grafana e Loki; (b) Elastic (Elasticsearch e Kibana, com a opção AGPL-3.0 existente desde 2024); (c) OpenSearch (Apache-2.0); (d) Zabbix, sugestão original da #20 para P e M. Critérios: licença, RAM e disco no porte P, esforço de manter com equipe mínima, reuso pelo SIEM (Wazuh Indexer é baseado em OpenSearch). Decisão do dono depois da prova de conceito. Não se decide por métricas e logs em separado se uma pilha única servir.
2. **Quem paga o armazenamento remoto do backup (#20, pergunta 6)?** O custo de objeto remoto não é licença, mas fere o custo zero se o órgão não puder arcar.
3. **Cloudflare Access sem Tunnel (#15, #17):** o Access para app hospedado em servidor próprio normalmente usa Tunnel ou DNS proxied, o que a ADR de Cloudflare não permite. Há um modo compatível? Até a resposta, o padrão é oauth2-proxy com Keycloak (R3), provado em laboratório em 17/12/2026 (T3).
4. **Base do servidor (#15, pergunta 2):** Debian estável (sugestão) ou a base do desktop definida em `estacao/base-da-distro` (ADR ainda Proposto).
5. **Hipervisor do porte P (#15):** decidida em 17/12/2026 (D15, delegada): a Beta é neutra, e o Proxmox é opção documentada. A prova de conceito de R13 mede Incus ou libvirt só como referência de pegada.
6. **Calendário de releases do ecossistema (#20):** semestral com LTS de 5 anos (sugestão). Pertence também a `produto/governanca-e-licencas`.
