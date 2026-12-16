"""dconf, xfconf/Xfce Kiosk e KDE Kiosk por secretaria, a partir das travas e do perfil.

Saida em `desktop/<secretaria>/`, no mesmo layout de estacao/politicas/desktop. Os arquivos
de dconf levam o prefixo `10-tenant` para somar-se ao `00-travas` do nucleo (o dconf junta os
arquivos da pasta em ordem alfabetica; o travamento em `locks/` e do mesmo jeito).

As chaves foram escolhidas pela documentacao de cada ambiente; o efeito real em sessao
grafica so se confirma em maquina real [humano] (veja README).
"""
from __future__ import annotations

from comum import Contexto, perfil_da, texto_bytes

# minutos de inatividade ate o bloqueio, por tipo de sessao do perfil
OCIOSIDADE_MIN = {"pessoal": 10, "compartilhada": 5, "efemera": 3, "quiosque": 3}
USB_RESTRITO = {"alertar", "bloquear-por-padrao", "bloquear"}


def _bool(b: bool) -> str:
    return "true" if b else "false"


def plano(sec: dict) -> dict:
    """Decisoes de desktop de uma secretaria, independentes do formato de saida."""
    perfil = perfil_da(sec)
    travas = sec.get("travas") or {}
    sessao = perfil.get("sessao", "pessoal")
    # A troca rapida de usuario (modulo troca-rapida-usuario) fica a cargo do modulo; o renderizador
    # nao afrouxa a trava do nucleo (disable-user-switching).
    modulos = set(perfil.get("modulos") or [])
    publico = sessao in ("quiosque", "compartilhada") or "acesso-publico" in modulos
    return {
        "ociosidade_min": OCIOSIDADE_MIN.get(sessao, 10),
        "sem_linha_de_comando": publico,
        "sem_salvar_em_disco": perfil.get("dados") == "sigiloso",
        "usb_restrito": travas.get("usb") in USB_RESTRITO,
        "sem_admin_local": travas.get("sudo_local") == "nao",
        "sem_instalacao": travas.get("instalacao_sem_ti") == "bloquear",
        "publico": publico,
    }


def dconf(p: dict) -> tuple[str, str]:
    """Devolve (keyfile, locks). Cada chave do keyfile aparece nos locks."""
    chaves: list[tuple[str, str, str]] = [
        ("org/gnome/desktop/session", "idle-delay", f"uint32 {p['ociosidade_min'] * 60}"),
        ("org/gnome/desktop/screensaver", "lock-enabled", "true"),
        ("org/gnome/desktop/screensaver", "lock-delay", "uint32 0"),
    ]
    # Travas de lockdown so entram quando RESTRINGEM: o renderizador nunca afrouxa o que o
    # nucleo fixou em 00-travas (ex.: disable-user-switching continua true).
    for chave, ativo in (("disable-command-line", p["sem_linha_de_comando"]),
                         ("disable-save-to-disk", p["sem_salvar_em_disco"]),
                         ("user-administration-disabled", p["sem_admin_local"])):
        if ativo:
            chaves.append(("org/gnome/desktop/lockdown", chave, "true"))
    if p["usb_restrito"]:
        chaves += [
            ("org/gnome/desktop/media-handling", "automount", "false"),
            ("org/gnome/desktop/media-handling", "automount-open", "false"),
            ("org/gnome/desktop/media-handling", "autorun-never", "true"),
        ]
    if p["sem_instalacao"]:
        chaves += [
            ("org/gnome/software", "allow-updates", "false"),
            ("org/gnome/software", "download-updates", "false"),
        ]
    linhas = ["# Gerado por config/renderizadores/desktop.py. Nao edite: mude o tenant.",
              "# Instalado em /etc/dconf/db/beta.d/. Rode `dconf update` depois."]
    ultimo = None
    for grupo, chave, valor in chaves:
        if grupo != ultimo:
            linhas += ["", f"[{grupo}]"]
            ultimo = grupo
        linhas.append(f"{chave}={valor}")
    locks = ["# Gerado por config/renderizadores/desktop.py."] + [f"/{g}/{c}" for g, c, _ in chaves]
    return "\n".join(linhas) + "\n", "\n".join(locks) + "\n"


def xfce_screensaver(p: dict) -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!-- Gerado por config/renderizadores/desktop.py: bloqueio por inatividade, travado. -->
<channel name="xfce4-screensaver" version="1.0" unlocked="root;@beta-ti">
  <property name="lock" type="empty">
    <property name="enabled" type="bool" value="true"/>
    <property name="saver-activation" type="empty">
      <property name="enabled" type="bool" value="true"/>
      <property name="delay" type="int" value="0"/>
    </property>
  </property>
  <property name="saver" type="empty">
    <property name="enabled" type="bool" value="true"/>
    <property name="idle-activation" type="empty">
      <property name="enabled" type="bool" value="true"/>
      <property name="delay" type="int" value="{p['ociosidade_min']}"/>
    </property>
  </property>
</channel>
"""


def xfce_kioskrc(p: dict) -> str:
    ti = "%beta-ti"
    publico = p["publico"]
    return f"""# Gerado por config/renderizadores/desktop.py. Instalado em /etc/xdg/xfce4/kiosk/kioskrc.
[xfce4-session]
CustomizeSplash={ti}
CustomizeChooser={ti}
CustomizeLogout={'NONE' if publico else ti}
CustomizeCompatibility={ti}
CustomizeSecurity=NONE
Shutdown={ti if publico else 'ALL'}

[xfce4-panel]
CustomizePanel={'NONE' if publico else ti}
"""


def kde_kdeglobals(p: dict) -> str:
    acoes = [
        ("action/shell_access", False),
        ("action/run_command", False),
        ("action/switch_user", False),
        ("plasma/plasmashell/unlockedDesktop", False),
        ("plasma/allow_configure_when_locked", False),
        ("action/lock_screen", True),
    ]
    if p["sem_instalacao"]:
        acoes.append(("ghns", False))
    linhas = ["# Gerado por config/renderizadores/desktop.py. Instalado em /etc/xdg/kdeglobals.",
              "# O sufixo [$i] torna a chave imutavel para o usuario.",
              "[KDE Action Restrictions][$i]"]
    linhas += [f"{k}={_bool(v)}" for k, v in acoes]
    linhas += ["", "[KDE Control Module Restrictions][$i]"]
    linhas += [f"{k}.desktop=false" for k in ("kcm_desktoptheme", "kcm_wallpaper", "kcm_lookandfeel", "kcm_kded")]
    return "\n".join(linhas) + "\n"


def kde_kscreenlocker(p: dict) -> str:
    return ("# Gerado por config/renderizadores/desktop.py. Instalado em /etc/xdg/kscreenlockerrc.\n"
            f"[Daemon][$i]\nAutolock=true\nLockOnResume=true\nTimeout={p['ociosidade_min']}\n")


def renderizar(ctx: Contexto) -> dict[str, bytes]:
    saida: dict[str, bytes] = {}
    for slug, sec in sorted(ctx.comp.secretarias.items()):
        p = plano(sec)
        base = f"desktop/{slug}"
        chaves, locks = dconf(p)
        saida[f"{base}/dconf/db/beta.d/10-tenant"] = texto_bytes(chaves)
        saida[f"{base}/dconf/db/beta.d/locks/10-tenant"] = texto_bytes(locks)
        saida[f"{base}/xfce/xfconf/xfce4-screensaver.xml"] = texto_bytes(xfce_screensaver(p))
        saida[f"{base}/xfce/kioskrc"] = texto_bytes(xfce_kioskrc(p))
        saida[f"{base}/kde/kdeglobals"] = texto_bytes(kde_kdeglobals(p))
        saida[f"{base}/kde/kscreenlockerrc"] = texto_bytes(kde_kscreenlocker(p))
    return saida
