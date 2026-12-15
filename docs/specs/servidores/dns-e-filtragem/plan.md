# Plano — servidores/dns-e-filtragem

## 1. Arquitetura

```
Estação (DHCP: resolvedor A e B da Beta; nunca DNS público)
  │
  ▼
[Camada 1] Filtro e política por grupo   (backend: ver pergunta em aberto 1)
  │   ├─ zonas internas, reversas, _msdcs, _tcp e _udp ──► [Camada 0] DNS do diretório (Samba AD ou FreeIPA)
  │   └─ todo o resto ───────────────────────────────────► [Camada 2] Unbound (DNSSEC, cache, serve-expired)
  │                                                            │
  │                                                            ▼
  │                                                     [Camada 3] Upstream: DoT a Quad9 ou recursão própria
  ▼
Logs ──► [Camada 4] SIEM (seguranca/deteccao-e-resposta), retenção LGPD
Borda e host: saída 53 e 853 só dos resolvedores; DoH bloqueado por lista.
Os DCs encaminham o que não é do AD ao Unbound, não ao filtro.
```

- O filtro fica na frente para ver o IP real da estação (regra por grupo e log por máquina). O diretório continua dono das zonas.
- O Unbound fica separado do filtro: o filtro faz política, o Unbound resolve, guarda cache e valida DNSSEC. Trocar o filtro não muda a resolução.
- Porte P: tudo na mesma máquina (filtro na porta 53, Unbound em 127.0.0.1:5335). Porte M: dois nós de filtro e Unbound em cada. Porte G: Blocky ou AdGuard atrás de dnsdist e fazenda de Unbound com RPZ por IXFR (fora do MVP). Escola: filtro e Unbound no mini-PC da escola, política central, funciona offline com a última política e cache expirado servido.
- Variante mínima de reserva: Unbound com RPZ de malware e lista de ameaças, sem regra por grupo.
- Política: arquivo neutro no repositório do tenant (herança núcleo Beta → consórcio ou estado → órgão → perfil), renderizado no CI para o backend, aplicado por reconciliação.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| Unbound | Recursivo validador (padrão) | BSD-3-Clause | RPZ completo desde a 1.14 |
| AdGuard Home | Filtro candidato a padrão | GPL-3.0 | Empresa privada por trás. Sincronizador adguardhome-sync (Apache-2.0) só se a interface aceitar edição |
| Blocky | Filtro candidato; opção no G | Apache-2.0 | YAML, sem estado, sem interface |
| Pi-hole v6 | Compatível documentado | EUPL | Grupos e listas ficam em SQLite |
| Technitium DNS | Fora do padrão; avaliado na prova de conceito | GPL-3.0 | Mantenedor principal único (não verificado) |
| Samba AD DNS ou FreeIPA (BIND) | DNS do diretório | GPL ou MPL | Dono: `identidade/servidor-de-identidade` |
| HaGeZi (TIF, Pro, bypass DoH/VPN) | Listas | GPL-3.0 | Baixar da origem, não embutir |
| URLhaus (abuse.ch) | Lista de malware | Dado público; exige chave gratuita | Licença do dado a confirmar |
| Quad9 | Upstream DoT | Serviço gratuito | Filtro local na frente: o upstream só vê o IP do órgão |
| nftables | Bloqueio de saída 53 e 853 | GPL-2.0 | Regra distribuída por `estacao/politicas-da-estacao` |
| dnsdist, PowerDNS, Knot, BIND | Porte G e zonas públicas | GPL, MPL | Fora do MVP |

Nota de equipe mínima: um filtro, um recursivo e um conjunto de listas bastam no MVP. Só se admite uma segunda peça de backend se a prova de conceito de R4 exigir.

### Dimensionamento por porte (a preencher)

O estudo aprofundado do dono está em andamento e será anexado. A tabela fica pronta para receber os valores. Entradas já conhecidas da #51: Pi-hole pede 512 MB de RAM, Blocky roda em Raspberry, Technitium passa de 100 mil consultas por segundo num i7-8700 (teste do autor), FreeIPA pede 1,2 GB de RAM com CA. Nenhum desses valores é medição da Beta.

| Item | P (até ~50 PCs) | M (50 a ~1.000) | G (estado, consórcio) | Escolar |
|---|---|---|---|---|
| Estações atendidas | a preencher | a preencher | a preencher | a preencher |
| Consultas por segundo (média e pico) | a preencher | a preencher | a preencher | a preencher |
| Nós de filtro e de Unbound | a preencher | a preencher | a preencher | a preencher |
| CPU e RAM por nó | a preencher | a preencher | a preencher | a preencher |
| Disco e log (30 dias identificável) | a preencher | a preencher | a preencher | a preencher |
| Cache e `serve-expired` | a preencher | a preencher | a preencher | a preencher |
| Fonte do número | estudo ou medição | estudo ou medição | estudo ou medição | estudo ou medição |

## 3. Contratos

| Contrato | Dono | Situação aqui |
|---|---|---|
| Identidade (domínio, SRV, realm) | `identidade/servidor-de-identidade` | Apenas referenciado |
| Repositório do tenant e esquema | `gestao/configuracao-como-codigo` | Apenas referenciado. A seção `dns:` (grupos, categorias, exceções, resolvedores, upstream, retenção) deve ser registrada lá |
| Esquema neutro de política de DNS | Este plano propõe; o dono do tenant incorpora | Campos: `grupos[]` (nome, faixas ou VLAN), `categorias[]` (lista, ação, modo `auditoria` ou `bloqueio`), `excecoes[]` (domínio, grupo, responsável, expira em), `upstream`, `falha` (`aberta` ou `fechada`), `retencao_dias` |
| Renderizador | Este plano | Entrada: `dns:`. Saídas: configuração do backend A e do backend B. Teste de equivalência (CA3) |
| Regras de firewall | `estacao/politicas-da-estacao` e `estacao/travas-shadow-ti` | Apenas referenciado |
| Política de DoH do navegador | `estacao/navegador-gerenciado` | Apenas referenciado: `DNSOverHTTPS Enabled=false`, `Locked=true`, `DnsOverHttpsMode=off` |
| Eventos do filtro para o SIEM | `seguranca/deteccao-e-resposta` | Apenas referenciado |

## 4. Decisões

ADRs referenciadas: `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `gestao/tudo-como-codigo`, `servidores/cloudflare-somente-workers-e-access` (nenhum DNS ou proxy Cloudflare no caminho de resolução), `estacao/nenhuma-instalacao-sem-ti`.

Escolhas locais (premissas da #51; sem decisão do dono registrada, revogáveis):

- **L1.** Filtro na frente do diretório. O risco de quebrar SRV ou atualização dinâmica vira teste de aceite (CA1).
- **L2.** Upstream DoT a Quad9 em P e escola rural, com queda para recursão própria; M e G com recursão própria e queda para Quad9.
- **L3.** Contorno nível b: política de navegador, canário e firewall. VPN fica com a trava do endpoint.
- **L4.** Retenção de 30 dias identificável por máquina e agregados por 13 meses. A ratificar com o encarregado.
- **L5.** Cada órgão opera o seu resolvedor, com política central. Resolvedor compartilhado só na fase 2, porque faria a Fundação operadora de dados de consultas com dever 24x7.
- **L6.** Falha aberta por padrão, fechada para a edição Escolar, e sempre pelo segundo resolvedor da Beta.
- **L7.** O filtro padrão fica como pergunta em aberto 1 da spec e o plano não o fixa. A prova de conceito compara os quatro filtros. O filtro escolar é decisão do dono (pergunta 11): edição Escolar com padrão mais restrito (R12), sem fixar ainda o backend.
- **L8.** Listas nunca vão na imagem. Isso evita redistribuição de licença e lista velha.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Filtro quebra `realm join`, SRV ou atualização dinâmica | CA1 em Samba AD e FreeIPA antes de qualquer release. Lista de passagem para SOA, SRV, `_msdcs` |
| Lista aponta para domínio legítimo e derruba serviço público | Modo auditoria para toda lista nova. Exceção com validade |
| Interface do filtro reescreve a configuração e gera deriva | R5. Se a prova de conceito falhar, Blocky vira padrão |
| Filtro único em P cai com a máquina | Cache da estação e do SSSD, segundo resolvedor opcional barato, falha aberta |
| Log de consultas vira dado pessoal sensível (crianças) | Retenção curta, log por máquina, turma em escola, parecer jurídico, texto de uso aceitável |
| Dependência de Quad9 (Suíça) ou do consórcio | Queda para recursão própria. Cloudflare 1.1.1.2 não entra (ADR de Cloudflare) |
| URLhaus exige chave | A chave fica no cofre do tenant. Fallback para lista TIF |
| Contorno por 4G, IP literal ou VPN própria | O DNS dá visibilidade, não impede. Trava no endpoint em `estacao/travas-shadow-ti` |
| Manutenção de listas e renderizador pesa para equipe mínima | IA mantém renderizador e testes. Pessoas só aprovam categorias e exceções |

## 6. Estratégia de teste

- **Integração com diretório:** CA1 em CI de laboratório com Samba AD e com FreeIPA.
- **Contorno:** CA2 com navegadores reais e consultas diretas.
- **Equivalência de backends:** CA3 com um conjunto fixo de domínios de teste.
- **Falha e recuperação:** CA6 e CA7, com cronometragem.
- **Carga:** CA11, com 1.000 clientes simulados (ferramenta de carga DNS de laboratório).
- **Detecção:** CA8 com tráfego sintético de malware, DGA e DoH.
- **Escola:** CA9 em dois grupos com listas distintas.
- **Privacidade:** conferir por script que nenhum log identificável passa de 30 dias.
