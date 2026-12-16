# backup

restic em contêiner: `backup`, `forget --keep-within`, `prune` e `check` em laço. Repositório local num volume ou S3 compatível. A senha do repositório é gerada e sai como `sensitive`: guardar fora do servidor. **Fora do alcance:** cópia imutável dos portes M e G e teste periódico de restauração agendado (R7), que continuam `[humano]`/Ansible.

**Provedores:** kreuzwerker/docker, hashicorp/random

**Teste:** `alicerce/infra/tofu.sh modulos/backup test`
