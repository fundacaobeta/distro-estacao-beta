# servicos-base

Espelho OCI (Zot), arquivos (Samba) e impressão (CUPS) como contêineres; DHCP e implantação por rede saem como `dhcp_config` para o Ansible. Só o espelho foi aplicado em laboratório. Samba e CUPS foram testados apenas com provider simulado. Cota por pasta não é aplicada pelo Samba (é do sistema de arquivos do host).

**Provedores:** kreuzwerker/docker

**Teste:** `alicerce/infra/tofu.sh modulos/servicos-base test`
