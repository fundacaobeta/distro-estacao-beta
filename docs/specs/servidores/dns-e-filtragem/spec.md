# Spec servidores/dns-e-filtragem — DNS, filtragem e controle de contorno

## 1. Contexto

O DNS é a dependência crítica do diretório (Samba AD e FreeIPA usam SRV para Kerberos e LDAP) e o ponto de controle de rede mais barato da Estação Beta: bloqueia malware e phishing, dá visibilidade contra shadow TI e filtra conteúdo em escolas (#51, com #15 e #20). A #51 compara Pi-hole, AdGuard Home, Technitium e Blocky, e propõe camadas: filtro por grupo na frente, diretório para as zonas internas, Unbound como recursivo validador. O desenho precisa funcionar do porte P (até ~50 PCs, sem TI) ao G e continuar de pé com link ruim.

## 2. Objetivo

Entregar uma arquitetura de DNS em camadas, com política de filtragem escrita como código, que não quebre o login por Kerberos, não possa ser contornada por DoH, DoT ou DNS externo, e que registre consultas com retenção compatível com a LGPD.

## 3. Requisitos

- **R1.** Arquitetura em camadas: estação → filtro (por grupo) → zonas internas ao DNS do diretório e o resto ao Unbound → upstream. Os controladores de domínio encaminham o que não é do AD ao Unbound, nunca ao filtro.
- **R2.** O filtro não bloqueia nem reescreve SOA, SRV, `_msdcs` e atualizações dinâmicas de zona. `realm join` e o registro do host funcionam passando pelo filtro, com Samba AD e com FreeIPA.
- **R3.** O DHCP entrega só resolvedores da Beta. Nunca um DNS público como secundário.
- **R4.** A política de DNS (grupos, categorias, exceções com validade e responsável) é um arquivo no repositório do tenant, renderizado para o backend do filtro. A mesma política produz o mesmo bloqueio em pelo menos dois backends.
- **R5.** Alteração feita na interface do filtro sem commit gera alerta de deriva e é revertida no ciclo seguinte. Exceção urgente pela interface tem prazo de expiração.
- **R6.** Listas de bloqueio são baixadas da origem (ou de espelho do consórcio) e não embutidas na imagem. Toda lista nova entra primeiro em modo auditoria. A lista de fontes registra licença e forma de obtenção (inclusive a chave gratuita do URLhaus).
- **R7.** Contorno bloqueado: política de DoH desligada e travada nos navegadores gerenciados, domínio canário respondido, firewall (borda e host) permitindo saída 53 e 853 só dos resolvedores da Beta e lista de DoH bloqueada.
- **R8.** Registro de consultas (exceção explícita à tabela de retenção de `gestao/inventario-auditoria-lgpd` R5): 30 dias com a máquina identificável, depois só agregados por grupo e por dia, sem IP de cliente, por 13 meses. Escola: por turma ou laboratório, nunca por aluno. A política de uso aceitável informa finalidade, prazo e quem acessa.
- **R9.** Com o filtro fora do ar, a estação mantém o login Kerberos por ticket e cache SSSD. O comportamento do DNS na falha segue a premissa: falha aberta em P, M e G (queda para o Unbound ou segundo resolvedor da Beta) e falha fechada em escola.
- **R10.** Sem internet por 72 h, a estação resolve nomes internos e externos em cache, e o filtro volta a atualizar listas sozinho.
- **R11.** Os logs do filtro vão ao SIEM, com ao menos 4 regras: 5 ou mais bloqueios de malware em 10 minutos por estação, pico de NXDOMAIN, consulta a VPN ou DoH não aprovado, consulta direta à porta 53 externa registrada no firewall.
- **R12.** Escola: perfis `alunos`, `professores` e `administrativo` por VLAN, faixa de IP ou laboratório. **Decisão do dono (pergunta 11): o padrão da escola é mais restrito que o conservador, e haverá uma edição Escolar.** O perfil base cobre malware, phishing, adulto, apostas, bypass e SafeSearch, mais as categorias restritivas a definir (interpretação desta spec: redes sociais, vídeo e jogos bloqueados para `alunos`, liberados por exceção pedagógica com prazo). A secretaria pode afrouxar por exceção, sempre via repositório do tenant.
- **R15.** Dimensionamento: a spec e o plano têm uma tabela de dimensionamento por porte (P, M, G e Escolar) com CPU, RAM, disco, consultas por segundo e número de nós. Os valores vêm do estudo da #51 e da medição em `lab/dns/`. O que depende de tráfego real fica marcado como estimativa.
- **R13.** Custo zero: todos os componentes têm licença aberta e uso gratuito. Resolvedores públicos usados como upstream são gratuitos.

## 4. Critérios de aceite

- **CA1 (R1, R2).** Teste automatizado com Samba AD e com FreeIPA: `realm join`, atualização dinâmica de DNS e resolução de `_ldap._tcp`, `_kerberos._tcp` e `_msdcs` passam pelo filtro.
- **CA2 (R3, R7).** Da estação com a política aplicada, `dig @8.8.8.8`, `dig @1.1.1.1 +tls` e uma consulta a endpoint DoH conhecido falham. O Chromium usa o resolvedor do órgão.
- **CA3 (R4, R5).** Uma política de exemplo renderizada para dois backends bloqueia o mesmo conjunto de domínios de teste. Uma mudança só na interface dispara alerta de deriva.
- **CA4 (R6).** A lista de fontes tem licença e forma de obtenção por entrada. Nenhum arquivo de lista está na imagem.
- **CA5 (R8).** A configuração aplicada tem retenção identificável de 30 dias e agregados de 13 meses. O encarregado aprovou o texto (tarefa `[humano]`).
- **CA6 (R9).** Reiniciar o filtro no porte P: resolução volta em até 60 s (meta a ratificar). Derrubar um nó no porte M: failover em até 5 s (meta a ratificar). Login Kerberos de estação com ticket continua.
- **CA7 (R10).** Teste de 72 h sem internet: nomes internos e em cache resolvem, e listas recarregam ao voltar o link sem intervenção.
- **CA8 (R11).** As 4 regras disparam com tráfego de teste no SIEM.
- **CA9 (R12).** Estação do grupo `alunos` e do grupo `professores` recebem respostas diferentes para o mesmo domínio de teste. Na edição Escolar, rede social, vídeo e jogo de teste são bloqueados para `alunos` por padrão, e `professores` seguem o filtro padrão (D24) e a exceção com validade os libera.
- **CA12 (R15).** A tabela de dimensionamento P, M, G e Escolar está preenchida, cada linha com a fonte (estudo ou medição) e o teste de carga que a confirma.
- **CA10 (R13).** Lista de componentes sem licença paga.
- **CA11 (R1).** Carga com 1.000 clientes simulados, com latência de resolução medida, nos filtros comparados na prova de conceito.

## 5. Fora de escopo

- Zona pública do órgão e DNSSEC de zona pública em `.gov.br` (quem opera, secundário): depende da decisão de Cloudflare e fica para spec futura.
- Resolvedor compartilhado operado pela Fundação ou consórcio (fase 2).
- Bloqueio agressivo de VPN por IP e protocolo. A trava real é no endpoint (`estacao/travas-shadow-ti`).
- IDS de rede (`seguranca/deteccao-e-resposta`).
- Diretório em si (`identidade/servidor-de-identidade`).
- Parecer jurídico em si (a spec só exige que exista).
- DHCP: convivência com o DHCP do órgão é tratada em `servidores/servicos-de-base`.

## 6. Dependências

- Specs: `estacao/edicoes-e-ambiente-grafico` (nova edição Escolar), `identidade/servidor-de-identidade` (dono do contrato de identidade e dos SRV), `gestao/configuracao-como-codigo` (dono do contrato do tenant; o esquema de política de DNS entra nele), `estacao/travas-shadow-ti`, `estacao/navegador-gerenciado` (política de DoH), `estacao/politicas-da-estacao`, `gestao/inventario-auditoria-lgpd` (retenção), `seguranca/deteccao-e-resposta` (SIEM), `setores/perfil-escola`, `setores/perfil-saude-e-assistencia`, `servidores/servidor-de-aplicacao`.
- ADRs: `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `gestao/tudo-como-codigo`, `servidores/cloudflare-somente-workers-e-access`, `estacao/nenhuma-instalacao-sem-ti`.

## 7. Perguntas em aberto

Pergunta 10 segue sem decisão. A pergunta 11 (filtro escolar) foi decidida pelo dono e está em R12. Um estudo mais profundo, com dimensionamento por porte, está em andamento e será anexado; ele pode fechar a pergunta 10.

1. **Filtro de DNS padrão (#51, P1). Decidida pelo dono em 17/12/2026: o Blocky é o padrão** (`servidores/dns-filtro-blocky`), com base na medição em `lab/dns/` (Blocky cerca de 48 mil QPS, AdGuard Home entre 3,2 mil e 8,3 mil, pico estimado de Betim cerca de 21 mil). A política continua neutra, e a troca de backend não muda o repositório do órgão. O alcance do filtro Escolar foi decidido em 17/12/2026 (D24, delegada): vale só para a rede e os perfis de alunos, e professores usam o filtro padrão.
2. **Categorias da edição Escolar.** Que categorias exatas o perfil restritivo cobre. A edição é rótulo de política mais perfil sobre o desktop da Comum ou da Lite, sem imagem própria (D33, `estacao/edicoes-lite-comum-escolar`), e o conteúdo é de `setores/perfil-escola`. Depende ainda do parecer jurídico sobre a Estação Beta como produto de acesso provável por crianças.

Premissas adotadas pela sugestão da #51 (sem decisão registrada, revogáveis): posição do filtro na frente do diretório (P2), upstream DoT a Quad9 em P e escola rural com queda para recursão própria e o inverso em M e G (P3), contorno nível b (P4), retenção 30 dias mais agregados (P5), recursivo local por órgão em vez de resolvedor compartilhado (P7), falha aberta com exceção da escola, que é fechada (P8).

Pontos que ainda dependem de parecer ou levantamento (não são decisões do dono): ECA Digital e escopo da Estação Beta; guarda de registros DNS em consórcio com rede e AS próprios; existência de resolvedor público do governo (RNP, Serpro, Dataprev); estação fora do órgão (teletrabalho).
