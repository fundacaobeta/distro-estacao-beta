# Spec servidores/servicos-de-base — Serviços de base da edição servidor

## 1. Contexto
A edição servidor do BETA Alicerce entrega, além de identidade e aplicação, os serviços de base de que uma prefeitura precisa para operar as estações: arquivos, impressão, DHCP, implantação por rede, espelho de pacotes e imagens, e backup (#20). O DNS tem spec própria (`servidores/dns-e-filtragem`), e a identidade também (`identidade/servidor-de-identidade`). O mesmo conjunto precisa funcionar numa prefeitura de 10 PCs sem TI e num parque de 7 mil máquinas como Betim. A operação fica com uma IA, uma ou duas pessoas e a comunidade ([produto/equipe-ia-e-comunidade](../../../adr/produto/equipe-ia-e-comunidade.md)).

## 2. Objetivo
Entregar os serviços de base como código, com componentes livres e de baixa manutenção. Cada um deve ser instalável sozinho, ter backup e restauração testados e ser recriável a partir do repositório do tenant.

## 3. Requisitos
- **R1** Arquivos: compartilhamento SMB com ACL por grupo do diretório, cotas e versões anteriores (snapshots) acessíveis ao usuário.
- **R2** Impressão: servidor de impressão central com filas por setor, IPP Everywhere (driverless) como padrão e drivers legados só no servidor, nunca instalados na estação.
- **R3** DHCP: o serviço convive com o DHCP do órgão (modo proxy ou relay) ou o substitui, conforme o tenant. Entrega as opções de boot por rede e do servidor de implantação.
- **R4** Implantação por rede: boot por HTTP/iPXE que entrega a imagem da edição e o manifesto do instalador. O contrato do perfil é de `estacao/instalador-e-provisionamento`.
- **R5** Espelho: guarda localmente as imagens OCI das edições, os pacotes do catálogo e as atualizações. As estações atualizam a partir dele, inclusive sem internet.
- **R6** Backup no padrão 3-2-1, com uma cópia cifrada fora do órgão e uma cópia imutável nos portes M e G. A chave fica fora do servidor.
- **R7** Teste de restauração automatizado e periódico. Backup sem restauração testada não conta como backup.
- **R8** Monitoramento: métricas e alertas de todos os serviços de base, na pilha escolhida em `servidores/servidor-de-aplicacao`.
- **R9** Todos os serviços são declarados no repositório do tenant (contrato de `gestao/configuracao-como-codigo`) e aplicados por módulos OpenTofu ou Ansible, sem passo manual.
- **R10** Custo zero de licença ([produto/custo-zero-de-licenca](../../../adr/produto/custo-zero-de-licenca.md)).
- **R11** Atualização com janela, ordem definida (réplica antes da principal) e rollback por snapshot.

## 4. Critérios de aceite
- **CA1 (R1)** Usuário de um grupo acessa só a pasta do seu setor. Uma versão anterior de um arquivo é restaurada pelo próprio usuário.
- **CA2 (R2)** Uma estação imprime numa fila do servidor sem driver instalado localmente, em pelo menos 3 modelos do parque de Betim, entre eles um legado.
- **CA3 (R3, R4)** Uma máquina sem sistema dá boot pela rede e instala a edição com o perfil do pré-cadastro, sem interação.
- **CA4 (R5)** Com a internet cortada, 50 estações de laboratório atualizam a partir do espelho.
- **CA5 (R6, R7)** Um tenant de laboratório é destruído e recriado a partir do código e do backup, dentro da meta de recuperação (RTO) do porte.
- **CA6 (R8)** Cada serviço tem pelo menos 3 alertas ativos: serviço parado, disco acima de 85% e backup não concluído.
- **CA7 (R9)** Uma prefeitura de laboratório sobe todos os serviços de base a partir de um `tenant.yaml`, com um único comando.
- **CA8 (R11)** Uma atualização com falha é revertida por snapshot em até 15 minutos.

## 5. Fora de escopo
- DNS e filtragem: `servidores/dns-e-filtragem`.
- Diretório e SSO: `identidade/servidor-de-identidade`.
- E-mail, arquivos web e colaboração: `servidores/beta-workspace`.
- Inventário e auditoria: `gestao/inventario-auditoria-lgpd`.

## 6. Dependências
- **Specs:**
  - `identidade/servidor-de-identidade` (grupos e Kerberos para SMB e impressão);
  - `gestao/configuracao-como-codigo` (contrato do tenant);
  - `estacao/instalador-e-provisionamento` (contrato do perfil e do manifesto);
  - `estacao/base-e-build` (imagens OCI);
  - `servidores/servidor-de-aplicacao` (monitoramento).
- **ADRs:**
  - [servidores/edicoes-servidor-keycloak-dokploy](../../../adr/servidores/edicoes-servidor-keycloak-dokploy.md)
  - [gestao/tudo-como-codigo](../../../adr/gestao/tudo-como-codigo.md)
  - [gestao/opentofu-em-vez-de-terraform](../../../adr/gestao/opentofu-em-vez-de-terraform.md)
  - [estacao/imutavel-preferido](../../../adr/estacao/imutavel-preferido.md)

## 7. Perguntas em aberto
1. Metas de RPO e RTO por porte (proposta da #20: P com 24 h e 2 dias; M com 4 h e 8 h; G com 15 min e 1 h para identidade). Quem paga o armazenamento remoto (#20)?
2. DHCP: substituir ou conviver com o DHCP do roteador do órgão, como padrão (#20)?
3. Arquivos web e sincronização: só SMB na 1.0, ou o compartilhamento web entra pelo BETA Workspace (#20, #57)?
4. Ferramenta de implantação: iPXE com HTTP próprio, ou FOG, Foreman ou MAAS como referência (#20, #10)?
