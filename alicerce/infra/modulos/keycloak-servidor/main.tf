# Servidor Keycloak do tenant (identidade/servidor-de-identidade). O realm é do módulo keycloak-realm.

resource "docker_image" "keycloak" {
  name         = var.imagem
  keep_locally = true
}

resource "docker_volume" "dados" {
  name = "${var.prefixo}-keycloak"
}

resource "docker_container" "keycloak" {
  name        = "${var.prefixo}-keycloak"
  image       = docker_image.keycloak.image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true
  command     = var.modo == "dev" ? ["start-dev"] : ["start", "--optimized"]

  env = concat(
    [
      "KC_BOOTSTRAP_ADMIN_USERNAME=${var.admin_usuario}",
      "KC_BOOTSTRAP_ADMIN_PASSWORD=${var.admin_senha}",
      "KC_HEALTH_ENABLED=true",
      "JAVA_OPTS_KC_HEAP=-Xms128m -Xmx${var.heap_mb}m",
    ],
    var.hostname == null ? [] : ["KC_HOSTNAME=${var.hostname}"],
    var.db_url == null ? [] : ["KC_DB=postgres", "KC_DB_URL=${var.db_url}"],
  )

  networks_advanced {
    name    = var.rede
    aliases = ["keycloak"]
  }

  dynamic "ports" {
    for_each = var.porta_host == null ? [] : [1]
    content {
      internal = 8080
      external = var.porta_host
      ip       = "127.0.0.1"
    }
  }

  volumes {
    volume_name    = docker_volume.dados.name
    container_path = "/opt/keycloak/data"
  }

  # A imagem não tem curl. A sonda usa bash e /dev/tcp na porta de gestão (9000).
  healthcheck {
    test = [
      "CMD-SHELL",
      "exec 3<>/dev/tcp/127.0.0.1/9000 && printf 'GET /health/ready HTTP/1.0\\r\\nHost: localhost\\r\\n\\r\\n' >&3 && grep -q '\"UP\"' <&3",
    ]
    interval     = "5s"
    timeout      = "5s"
    retries      = 40
    start_period = "20s"
  }

  wait         = true
  wait_timeout = 240

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }

  lifecycle {
    precondition {
      condition     = var.modo == "dev" || (var.db_url != null && var.hostname != null)
      error_message = "modo producao exige db_url e hostname."
    }
  }
}
