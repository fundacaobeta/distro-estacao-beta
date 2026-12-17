# Firewall da estação (nftables)

Tabela `inet beta`: saída 53 e 853 só para os resolvedores do órgão, DoH público conhecido e VPN por porta bloqueados, entrada fechada. Edições Lite e Comum bloqueiam o que está na lista e deixam o resto passar. A Escolar só deixa passar o que está na lista de permissão.

Specs donas: `estacao/travas-shadow-ti` (R11, R17, CA7) e `servidores/dns-e-filtragem` (R7, CA2). Detalhes e fontes: [ESTUDO.md](ESTUDO.md).

## Arquivos

| Arquivo | Função |
|---|---|
| `nftables/beta.nft.modelo` | Modelo da tabela. As linhas `#@aberta` valem em Lite e Comum, as `#@escolar` só na Escolar. |
| `renderizar.sh` | Modelo + variáveis do tenant + edição gera `beta.nft` e `doh-sets.nft`. |
| `atualizar-doh.sh` | Gera os conjuntos de DoH: da semente (`--semente`) ou da lista da comunidade (`--baixar`). |
| `doh-semente-ipv4.txt`, `doh-semente-ipv6.txt` | Semente mínima, com origem e data. |
| `doh-nomes.txt` | Nomes de provedores de DoH, para a lista "bypass" do filtro de DNS. |
| `exemplo.env` | Variáveis do tenant (exemplo). |
| `systemd/beta-nftables.service` | Carrega a tabela no boot, antes da rede. |
| `systemd/beta-doh-atualizar.{service,timer}` | Atualização semanal da lista ampla (opcional, desligada por padrão). |
| `testes/` | `Dockerfile`, `par.sh` e `par_servidores.py` (a "internet" falsa), `cliente.sh` (a estação), `rodar-docker.sh`, `resultados/rede.tsv`. |
| `testar.sh` | Teste estático; com `BETA_COM_DOCKER=1`, também o teste em contêiner. |

## Variáveis do tenant

| Variável | Uso |
|---|---|
| `BETA_DNS_RESOLVEDORES_V4` (obrigatória), `BETA_DNS_RESOLVEDORES_V6` | Únicos destinos de 53 e 853. |
| `BETA_REDE_INTERNA` (padrão RFC 1918) | Destino de NTP, Kerberos (88, 464) e LDAP (389, 636, 3268, 3269). Na Escolar, também impressão IPP (631). |
| `BETA_GESTAO_V4` | Wazuh (1514, 1515) e BETA Agente e control (443). Na Lite e Comum a saída já é livre, mas a regra fica registrada. |
| `BETA_REDE_TI_SSH` | Quem pode abrir SSH de entrada. Vazio: entrada totalmente fechada. |

## Instalar (por edição)

```sh
./renderizar.sh --edicao comum --vars exemplo.env --saida /tmp/fw
# copiar para /etc/beta/nftables/ e ativar:
systemctl enable --now beta-nftables.service
# edicao Escolar: informe o perfil. So aluno (escola) recebe a saida restrita (D24):
./renderizar.sh --edicao escolar --perfil escola-professor --vars exemplo.env --saida /tmp/fw
# lista ampla de DoH (D25): a pipeline do tenant empacota (com rede); a estacao so le o pacote (sem rede):
./atualizar-doh.sh --empacotar /caminho/do/pacote/doh        # no repositorio/pipeline do tenant
./atualizar-doh.sh --pacote /var/lib/beta/pacote/doh --excluir "10.20.0.53" --saida /var/lib/beta/doh-sets.nft.novo && nft -c -f /var/lib/beta/doh-sets.nft.novo
# em producao o timer beta-doh-atualizar faz isto todo dia, sem acesso a rede (RestrictAddressFamilies sem AF_INET)
```

## Mapa: requisito, arquivo, teste

Teste **C** = `testes/rodar-docker.sh` (dois contêineres, `nft` real, 3 edições). **E** = `testar.sh` estático. Resultado de cada linha: `testes/resultados/rede.tsv`.

| Requisito | Arquivo | Teste |
|---|---|---|
| travas R11: saída 53 e 853 só dos resolvedores do órgão | `beta.nft.modelo` (regras 1 e 2 da saída) | C: `dig @8.8.8.8`, `dig +tcp @8.8.8.8`, `dig @IP-desconhecido`, `dig +tls @1.1.1.1` bloqueados nas 3 edições. `dig @orgao` (UDP, TCP e DoT 853) passa |
| dns R7, CA2: `dig @8.8.8.8`, `dig @1.1.1.1 +tls` e endpoint DoH falham | idem e conjuntos `doh4`/`doh6` | C: `dig +https @1.1.1.1`, `curl --http2` a `8.8.8.8` bloqueados. Sem o firewall os mesmos comandos passam (linhas `sem-fw`) |
| travas CA7: troca de resolvedor | idem | C: `/etc/resolv.conf` apontando para 8.8.8.8 não resolve; com o resolvedor do órgão resolve |
| travas CA7: DoT na 853 | idem | C |
| travas CA7: VPN | regra 4 da saída | C: OpenVPN `tcp 1194` e WireGuard `udp 51820` bloqueados. IPsec, L2TP, PPTP, GRE, ESP, Tor: só no modelo, **sem tráfego de teste** |
| travas CA7: "VPN por nome" | `doh-nomes.txt` (entrada do filtro de DNS) | Só por inspeção: o nome é bloqueado pelo filtro, não pelo nftables |
| travas CA7: Chromium e Firefox com DoH | `chromium/camada-comum/20-rede-e-privacidade.json` (outro diretório) | E de `estacao/politicas`. Aqui o DoH é testado com `dig` e `curl`, não com navegador. O Firefox não é usado |
| travas R11/dns R11: evento de consulta direta à 53 | prefixos `log prefix "beta-nft:..."` | C: o contador das regras com log registra pacotes. O texto do log no journal: **não verificado** (o kernel do contêiner não o expõe). Regra Wazuh 100571 em `eventos/` |
| travas R16, dns R12: Escolar mais restrita | linhas `#@escolar` | C: na Escolar `5353`, `tcp 22` e `tcp 8080` são bloqueados; em Lite e Comum passam (medido) |
| Entrada fechada, só a TI por SSH | cadeia `entrada` | C: de fora, `tcp 8000` bloqueado, `tcp 22` passa só da rede da TI, `ping` passa |
| Loopback, Kerberos 88, LDAP 389 liberados | cadeias `entrada` e `saida` | C: stub em `127.0.0.1`, `tcp 88` e `tcp 389` na rede interna passam nas 3 edições |
| DHCP e NTP liberados | regras `udp sport 67/68`, `udp dport 123` | **Só sintaxe** (`nft -c`). Sem servidor DHCP nem NTP no teste. `[humano]`: conferir numa estação real |
| Atualização do conjunto sem recarregar | `doh-sets.nft`, `atualizar-doh.sh` | C: após `atualizar-doh.sh`, o IP de teste passa a ser bloqueado; o resolvedor do órgão presente na lista é descartado; lista curta é recusada e o arquivo anterior fica |
| Convivência com firewalld | prioridade -10 | C: outra tabela com `accept` na prioridade 0 não reabre o DNS externo. firewalld real: não testado |
| Variável inválida não injeta regra | `renderizar.sh` | E: `10.0.0.1; flush ruleset` é rejeitado |
| Saída determinística | `renderizar.sh` | E |
| Unidade systemd | `systemd/beta-nftables.service` | **Não verificada** com `systemd-analyze verify`. `[humano]` na primeira imagem |

## Resultado do teste em contêiner (2026-12-16)

`BETA_COM_DOCKER=1 ./testar.sh`: 3 edições, 0 falhas. Cada linha tem esperado e observado, e o que passa também está na tabela. Imagem `beta-rede-teste` (Debian 13, nftables 1.1.3, BIND dig 9.20.30, dnsmasq 2.91, dnsdist 2.1.4), cerca de 490 MB.

## Lacunas

- IPv6: o conjunto `dns6` e as regras existem e a sintaxe passa, mas o teste de tráfego é só IPv4.
- DoH sobre QUIC (UDP 443 a IP da lista) e DoQ: regras no modelo, sem tráfego de teste.
- Estação real: DHCP, NTP, `systemd` e o log no journal ficam `[humano]`.
- Imagens bootc (Fedora e Alma): o firewall padrão da imagem não foi verificado.
- A lista ampla de DoH tem IPs de nuvem compartilhados. Ativar o timer é decisão do órgão.
