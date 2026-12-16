# Estudo: firewall local da estação (nftables)

Data: 2026-12-16. Specs: `estacao/travas-shadow-ti` (R11, R17, CA7), `servidores/dns-e-filtragem` (R7, CA2), `seguranca/deteccao-e-resposta`. Issues #7, #41, #51 (só leitura).

## O que foi consultado e o que mudou no desenho

| Pergunta | Achado | Fonte | Efeito no desenho |
|---|---|---|---|
| Qual firewall em cada base? | Debian: nftables é o framework padrão desde o Debian 10; `nftables.service` carrega `/etc/nftables.conf`; o firewalld é opcional. | https://wiki.debian.org/nftables | No Debian 13 a unidade `beta-nftables.service` basta. |
| Fedora e Alma? | O firewalld usa o backend nftables por padrão (`FirewallBackend=nftables`). Quais pacotes a imagem `fedora-bootc` e a `almalinux-bootc` trazem de firewall: **(não verificado)**. | https://firewalld.org/documentation/man-pages/firewalld.conf.html | A Beta não depende do firewalld: usa tabela própria `inet beta`, que convive com ele. |
| Convivência de duas tabelas | Num mesmo gancho, `drop` de qualquer cadeia base vale, e `accept` só encerra a própria cadeia. Prioridade menor roda antes. | Semântica do netfilter; **confirmada por teste** (`outra tabela com accept nao reabre o DNS externo`). O firewalld real não foi rodado **(não verificado)**. | Tabela `inet beta` com prioridade -10. Não se apaga nem se altera a tabela do firewalld. |
| Como checar sintaxe | `nft -c -f arquivo` valida sem aplicar. Exige `CAP_NET_ADMIN` (sem ela dá `cache initialization failed`). | Teste no Debian 13 (nftables 1.1.3). | O `testar.sh` padrão só roda `nft -c` se houver permissão; o teste completo roda no contêiner. |
| Como testar em contêiner | `--cap-add NET_ADMIN` basta. O contêiner da estação aplica a tabela e um segundo contêiner faz o papel da "internet": recebe `8.8.8.8`, `1.1.1.1` e `203.0.113.7` como endereços locais e a estação os alcança por rota. Sem internet real. | Teste. | Dá controle positivo (sem firewall, tudo passa) e prova que a falha vem da regra. |
| DoH real no teste | O `dig +https` do BIND 9.20 exige HTTP/2 (`ALPN for HTTP/2 failed` com um servidor HTTP/1.1). O servidor de teste é o `dnsdist` 2.1.4 (`addDOHLocal`). | Teste. | O teste de DoH é DoH de verdade (RFC 8484), com `dig +https` e `curl --http2`. |
| Lista de DoH | A lista da comunidade `dibdot/DoH-IP-blocklists` (GPL-3.0) tem 1.681 IPv4 e 1.108 IPv6 em 2026-12-16, e inclui IPs de nuvem compartilhados (por exemplo `3.33.139.32`, de uma conta AWS). `crypt0rr/public-doh-servers` (MIT) lista 238 nomes. | https://github.com/dibdot/DoH-IP-blocklists, https://github.com/crypt0rr/public-doh-servers | Dois níveis. A **semente** (46 IPv4 e 12 IPv6 de provedores conhecidos, conferidos na lista) é versionada. A **lista ampla** é baixada por `atualizar-doh.sh` e nunca versionada (`servidores/dns-e-filtragem` R6). O timer fica desligado por padrão, pelo risco de bloquear IP de nuvem compartilhado. |
| Nome de domínio no nftables | O nftables não casa por nome (nem por SNI). | Limitação conhecida. | `doh-nomes.txt` é entregue ao filtro de DNS (`servidores/dns-e-filtragem`), que bloqueia por nome. "VPN por nome" é do filtro; aqui só há VPN por porta e protocolo. |
| Log para o Wazuh | O Wazuh lê o journal (`log_format journald`, com `filter` por campo). O kernel grava o `log` do nftables no journal. | https://documentation.wazuh.com/current/user-manual/reference/ossec-conf/localfile.html | Cada regra de bloqueio tem `log prefix "beta-nft:<motivo> "`, com limite de 12 por minuto. O decoder nativo `kernel` do Wazuh já extrai IPs e portas. |

## Decisões de desenho

1. **Tabela própria `inet beta`, prioridade -10**, em `input` e `output`. Não há `forward`: a estação não roteia.
2. **Ordem da saída**: loopback; resolvedor do órgão; bloqueio de 53/853 para o resto; DoH; VPN; só depois `established`, DHCP, ICMP, NTP, Kerberos, LDAP e gestão. Bloqueios vêm antes de `established` para cortar também conexões que já estavam abertas ao carregar a regra.
3. **Edições**: Lite e Comum têm política `accept` com os bloqueios acima. A Escolar tem política `drop` e só libera web (80, 443 e QUIC), impressão IPP 631 na rede interna e o que a estação precisa. As duas saem do mesmo modelo por marcação de linha.
4. **Entrada fechada.** Os agentes (BETA Agente e Wazuh) só abrem conexão de saída, então nenhuma porta de entrada é aberta para eles. A única porta é SSH (22) vindo da rede da TI (`BETA_REDE_TI_SSH`, vazia por padrão), com 6 conexões novas por minuto.
5. **Variáveis do tenant** validadas por caractere (`renderizar.sh` rejeita `;`, `{`, aspas). O ambiente vence o arquivo, como em `instalar.sh`.
6. **Atualização sem recarga.** `doh-sets.nft` esvazia e repõe os conjuntos numa transação. `atualizar-doh.sh` recusa lista menor que 50 endereços, descarta IP privado e retira os resolvedores do órgão (se a lista ampla contiver o resolvedor do órgão, ele continua funcionando).

## Fora do alcance (CA7, honesto)

Passam pelo firewall, e isso foi medido (coluna "esperado=PASSA" em `testes/resultados/rede.tsv`): DoH, VPN ou proxy em IP fora da lista na porta 443; IP literal; DNS em porta alternativa (5353) nas edições Lite e Comum; SSH de saída nessas edições; 4G e dispositivo pessoal fora da rede (não se mede num contêiner).
