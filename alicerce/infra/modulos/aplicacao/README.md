# aplicacao

Dokploy (núcleo Apache-2.0) com Postgres e Redis. Desligado por padrão. Recusa a imagem oficial `dokploy/dokploy` até a varredura de `/proprietary`. Esqueleto: o Dokploy exige Swarm e acesso ao socket do Docker, e a instalação real não foi testada. Só `tofu test` com provider simulado.

**Provedores:** kreuzwerker/docker, hashicorp/random

**Teste:** `alicerce/infra/tofu.sh modulos/aplicacao test`
