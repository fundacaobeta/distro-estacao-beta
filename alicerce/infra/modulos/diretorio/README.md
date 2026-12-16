# diretorio

Servidor de domínio. Modo `conteiner-teste`: LDAP de teste (GLAuth) com os grupos do tenant, uma conta de leitura e dois usuários de teste com senha gerada. Modo `externo`: não cria nada; entrega o contrato LDAP e `vm_spec` (vCPU, RAM, disco e réplicas por porte) para o provedor de VMs. **Fora do alcance:** instalar o UCS e promover o Samba AD (Ansible, PoC `[humano]`). Os valores de `vm_spec` são de partida, não medidos.

**Provedores:** kreuzwerker/docker, hashicorp/random

**Teste:** `alicerce/infra/tofu.sh modulos/diretorio test`
