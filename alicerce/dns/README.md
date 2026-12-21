# alicerce/dns

DNS do diretório, filtro e resolvedor validador.

**Estado: protótipo provado em contêiner arm64; este diretório não tem código próprio.** O código e as medições vivem em dois outros lugares, e esta pasta só aponta para eles.

| Onde | O que é | Nível de prova |
|---|---|---|
| [`../infra/modulos/dns-filtro/`](../infra/modulos/dns-filtro/README.md) | Módulo OpenTofu: Blocky (política e listas) na frente do Unbound (recursivo, DNSSEC, cache, `serve-expired`). Zonas internas vão ao DNS do diretório por mapeamento condicional. Imagens fixadas: Blocky v0.28.2 e Unbound 1.22.0 | `tofu test` (`tests/dns.tftest.hcl`) e aplicado no laboratório da prefeitura: domínio bloqueado responde `0.0.0.0` e o permitido resolve pelo Unbound |
| [`../../lab/dns/`](../../lab/dns/README.md) | Dimensionamento (#51): AdGuard Home, Blocky, PowerDNS Recursor, Pi-hole v6, Technitium e Unbound com cerca de 1,08 milhão de domínios bloqueados e 1 milhão de consultas | Medido em arm64 nativo no Docker Desktop. O Blocky teve a menor RAM (cerca de 100 MiB) e a maior vazão |
| [`../servidor/imagem/`](../servidor/imagem/ESTUDO.md) | A imagem do servidor traz o par Blocky e Unbound na composição P | Composição P com 0 falhas, em contêiner |

## Achados que valem aqui

- O Blocky devolve `NXDOMAIN` para domínios de uso especial (`.test`, `.example`, `.invalid`), mesmo com registro local no Unbound. Zonas internas do tenant em `.test` não resolvem. Use um domínio real do órgão ou `.lab` (`alicerce/servidor/imagem/ESTUDO.md`).
- O Blocky é o único filtro implementado no módulo. A pergunta aberta AdGuard ou Blocky segue na spec, e o módulo recusa outro valor de `filtro`.

## O que não foi provado

- x86-64 de servidor. O estudo de dimensionamento usa margem de 2x e marca a medida como não verificada em x86.
- Recursão real: o laboratório usa um stub como upstream com 150 mil nomes em distribuição Zipf, então quase tudo vem do cache e o custo de cache frio não está medido.
- DoH para as estações (dependência de `estacao/navegador-gerenciado`) e a integração com as zonas de um AD real.

**Specs**
- [servidores/dns-e-filtragem](../../docs/specs/servidores/dns-e-filtragem/spec.md)
