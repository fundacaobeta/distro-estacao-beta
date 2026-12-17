# Diretório do tenant (identidade/servidor-de-identidade).
#
# O que é declarativo e viável aqui:
#  - contêiner LDAP de teste para o laboratório;
#  - a especificação da VM do servidor de domínio (UCS ou Samba AD) e o contrato LDAP de ligação.
# O que NÃO é feito aqui: instalar o UCS ou promover o Samba AD (Ansible, tarefa [humano] da PoC).

locals {
  teste = var.modo == "conteiner-teste"

  # dc=ad,dc=betim-exemplo,dc=mg,dc=gov,dc=br
  base_dn   = join(",", [for p in split(".", var.maquina.dominio) : "dc=${p}"])
  grupos    = toset(var.grupos)
  grupos_id = { for i, g in sort(tolist(local.grupos)) : g => 5500 + i }

  ldap_teste = {
    url            = "ldap://ldap:3893"
    bind_dn        = "cn=beta-leitura,ou=svcaccts,${local.base_dn}"
    users_dn       = local.base_dn
    groups_dn      = "ou=groups,${local.base_dn}"
    object_classes = ["posixAccount"]
    # O GLAuth publica os grupos de ou=groups como groupOfUniqueNames, com uniqueMember (DN).
    # O posixGroup com memberUid existe só em ou=users, fora da base de grupos (issue #65).
    grupo_classes         = ["groupOfUniqueNames"]
    grupo_membro_atributo = "uniqueMember"
    grupo_membro_tipo     = "DN"
  }

  ldap_externo = var.ldap_externo == null ? null : {
    url            = var.ldap_externo.url
    bind_dn        = var.ldap_externo.bind_dn
    users_dn       = var.ldap_externo.users_dn
    groups_dn      = var.ldap_externo.groups_dn
    object_classes = ["posixAccount"]
    # Padrão do UCS e de OpenLDAP com posixGroup; ajustar por var.ldap_externo.
    grupo_classes         = var.ldap_externo.grupo_classes
    grupo_membro_atributo = var.ldap_externo.grupo_membro_atributo
    grupo_membro_tipo     = var.ldap_externo.grupo_membro_tipo
  }

  usuarios_teste = { for u, v in local.usuarios_candidatos : u => v if contains(local.grupos, v.papel) }

  usuarios_candidatos = {
    "ana.teste" = { uid = 5001, grupo = "sec-saude", papel = "beta-servidor" }
    "ti.teste"  = { uid = 5002, grupo = "sec-administracao", papel = "beta-ti" }
    # Só no grupo nativo TI-Prefeitura (mapeamento_grupos): recebe beta-ti pelo grupo do realm.
    # Só existe se o grupo nativo estiver em var.grupos.
    "nativo.teste" = { uid = 5003, grupo = "sec-administracao", papel = "TI-Prefeitura" }
  }

  # Recursos de VM por porte e edição (valores de partida; medir na PoC, ver ESTUDO.md).
  vm_por_porte = {
    P = { vcpu = 2, ram_gb = 4, disco_gb = 60 }
    M = { vcpu = 4, ram_gb = 8, disco_gb = 100 }
    G = { vcpu = 4, ram_gb = 16, disco_gb = 200 }
  }
}

resource "random_password" "bind" {
  count   = local.teste ? 1 : 0
  length  = 24
  special = false
}

resource "random_password" "usuario" {
  for_each = local.teste ? local.usuarios_teste : {}
  length   = 20
  special  = false
}

resource "docker_image" "ldap" {
  count        = local.teste ? 1 : 0
  name         = var.imagem
  keep_locally = true
}

resource "docker_container" "ldap" {
  count       = local.teste ? 1 : 0
  name        = "${var.prefixo}-ldap"
  image       = docker_image.ldap[0].image_id
  restart     = "unless-stopped"
  memory      = 128
  memory_swap = 2 * 128
  must_run    = true

  networks_advanced {
    name    = var.rede
    aliases = ["ldap"]
  }

  dynamic "ports" {
    for_each = var.porta_host == null ? [] : [1]
    content {
      internal = 3893
      external = var.porta_host
      ip       = "127.0.0.1"
    }
  }

  command = ["/app/glauth", "-c", "/app/config/config.cfg"]

  upload {
    file = "/app/config/config.cfg"
    content = templatefile("${path.module}/glauth.cfg.tftpl", {
      base_dn   = local.base_dn
      grupos    = local.grupos_id
      bind_hash = sha256(random_password.bind[0].result)
      usuarios = {
        for u, v in local.usuarios_teste : u => {
          uid      = v.uid
          primaria = local.grupos_id[v.grupo]
          outros   = [local.grupos_id[v.papel]]
          hash     = sha256(random_password.usuario[u].result)
        }
      }
    })
  }

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }
}
