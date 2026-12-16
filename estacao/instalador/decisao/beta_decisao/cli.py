"""CLI da decisao (beta-plan). Subcomandos: plan, validar, campo, gerar-pin-hash, sondar."""
import argparse
import getpass
import json
import os
import sys
from pathlib import Path

from . import hardware, pergunta, precadastro, ti
from .catalogo import Catalogo
from .decidir import agora_utc, bloqueios, decidir, sugerir_edicao
from .erros import ErroDecisao
from .validar import validar_manifesto

AQUI = Path(__file__).resolve().parents[1]


def carregar_regras(caminho=None):
    with open(caminho or AQUI / "regras.json", encoding="utf-8") as f:
        return json.load(f)


def _tenant(args):
    from .decidir import carregar_tenant
    if args.tenant:
        return carregar_tenant(args.tenant, args.endpoint)
    return {"orgao": args.orgao or "orgao-nao-informado", "ibge": "", "esfera": None, "dominio": None,
            "canal": None, "nucleo_versao": "", "endpoint_implantacao": args.endpoint}


def cmd_plan(args, entrada=input, saida=print, ler_pin=None):
    regras = carregar_regras(args.regras)
    cat = Catalogo(args.catalogo)
    sonda = hardware.carregar_sonda(args.sonda) if args.sonda else hardware.sondar_local()
    hw = hardware.resumir(sonda)
    tenant = _tenant(args)
    via = args.via
    if via == "auto":
        via = "precadastro" if args.precadastro else "pergunta"
    gerado_em = args.data or os.environ.get("BETA_DATA_FIXA") or agora_utc()
    modulos_extra, forcada, just, descoberta = [], None, None, args.descoberta

    if via == "precadastro":
        if not args.precadastro:
            raise ErroDecisao("--via precadastro exige --precadastro ARQUIVO", "precadastro_ausente")
        tabela = precadastro.carregar(args.precadastro, args.precadastro_sha256, regras["seriais_invalidos"])
        e = precadastro.buscar(tabela, hw["serial"], regras["seriais_invalidos"])
        perfil_id, modulos_extra, forcada, just = e["perfil"], e["modulos_extra"], e["edicao_forcada"], e["justificativa"]
        descoberta = "serie"
    else:
        derivado = ti.derivado_configurado()
        sug = hardware.modulos_detectados(hw, regras)
        ler = ler_pin or (lambda: getpass.getpass("PIN da TI: "))
        r = pergunta.perguntar(
            cat, hw, tenant.get("esfera"),
            lambda pid: sugerir_edicao(cat.perfil(pid), hw, regras)[0],
            [m for m in sug if m in cat.modulos], ler, derivado, entrada, saida)
        perfil_id, modulos_extra, forcada, just = r.perfil, r.modulos_extra, r.edicao_forcada, r.justificativa

    m = decidir(sonda, cat, regras, perfil_id, tenant, via, descoberta=descoberta,
                modulos_extra=modulos_extra, edicao_forcada=forcada, justificativa=just,
                base=args.base, gerado_em=gerado_em, dhcp_opcao=args.dhcp_opcao)
    erros = validar_manifesto(m, cat)
    if erros:
        raise ErroDecisao("manifesto gerado nao passou na validacao: " + "; ".join(erros), "manifesto_invalido")
    texto = json.dumps(m, indent=2, sort_keys=True, ensure_ascii=False) + "\n"
    if args.saida:
        Path(args.saida).write_text(texto, encoding="utf-8")
    else:
        sys.stdout.write(texto)
    for a in m["configuracao"]["avisos"]:
        print("[%s] %s: %s" % (a["gravidade"], a["codigo"], a["mensagem"]), file=sys.stderr)
    return 3 if bloqueios(m) else 0


def cmd_validar(args):
    cat = Catalogo(args.catalogo)
    m = json.loads(Path(args.manifesto).read_text(encoding="utf-8"))
    erros = validar_manifesto(m, cat)
    for e in erros:
        print("ERRO " + e, file=sys.stderr)
    if not erros:
        print("manifesto valido (hash %s)" % m["hash_configuracao"])
    return 1 if erros else 0


def cmd_campo(args):
    """Imprime um campo do manifesto por caminho pontilhado (para o instalar.sh, sem jq)."""
    v = json.loads(Path(args.manifesto).read_text(encoding="utf-8"))
    for parte in args.caminho.split("."):
        v = v[int(parte)] if isinstance(v, list) else v[parte]
    if isinstance(v, list):
        print("\n".join(str(i) for i in v))
    elif isinstance(v, bool):
        print("true" if v else "false")
    elif v is None:
        print("")
    else:
        print(v)
    return 0


def cmd_bloqueios(args):
    """Lista os codigos de bloqueio; sai com 3 se houver algum (usado pelo motor)."""
    m = json.loads(Path(args.manifesto).read_text(encoding="utf-8"))
    b = bloqueios(m)
    for a in b:
        print("%s: %s" % (a["codigo"], a["mensagem"]))
    return 3 if b else 0


def cmd_exportar_env(args):
    """Campos que o motor usa, como VAR='valor' com aspas de shell (para `eval` no instalar.sh)."""
    import shlex
    m = json.loads(Path(args.manifesto).read_text(encoding="utf-8"))
    c = m["configuracao"]
    campos = {
        "ASSINATURA": m["assinatura"]["estado"], "EDICAO": c["edicao"], "BASE": c["base"], "MOTOR": c["motor"],
        "PERFIL": c["perfil"]["id"], "HASH": m["hash_configuracao"], "CANAL": c["tenant"]["canal"] or "",
        "EMITIDO": m["origem"]["gerado_em"], "IMAGEM_MANIFESTO": c["imagem"]["ref"],
        "FS": c["disco"]["sistema_arquivos"],
    }
    for k, v in campos.items():
        print("%s=%s" % (k, shlex.quote(str(v))))
    return 0


def cmd_registro_perfil(args):
    """Registro de perfil para o inventario (beta.inventario.perfil/v1). Sem serial, sem segredo."""
    m = json.loads(Path(args.manifesto).read_text(encoding="utf-8"))
    c, o = m["configuracao"], m["origem"]
    print(json.dumps({
        "esquema": "beta.inventario.perfil/v1",
        "id_maquina": o["id_maquina"],
        "perfil": c["perfil"]["id"],
        "edicao": c["edicao"],
        "modulos": c["modulos"],
        "hash_configuracao": m["hash_configuracao"],
        "via": o["via"],
        "gravado_em": o["gerado_em"],
    }, indent=2, sort_keys=True, ensure_ascii=False))
    return 0


def cmd_gerar_pin_hash(args):
    pin = getpass.getpass("Novo PIN da TI: ")
    if getpass.getpass("Repita: ") != pin:
        print("PINs diferentes", file=sys.stderr)
        return 1
    print(ti.gerar_hash_pin(pin))
    return 0


def cmd_sondar(args):
    print(json.dumps(hardware.sondar_local(), indent=2, ensure_ascii=False))
    return 0


def montar_parser():
    p = argparse.ArgumentParser(prog="beta_plan", description="Decisao do instalador da Estacao Beta.")
    sub = p.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("plan", help="gera o manifesto beta.instalacao/v1")
    a.add_argument("--sonda", help="JSON beta.sonda/v1 ou beta.inventario/v1 (padrao: sondar esta maquina, so Linux)")
    a.add_argument("--via", choices=["pergunta", "precadastro", "auto"], default="auto")
    a.add_argument("--precadastro", help="CSV ou JSON serie -> perfil")
    a.add_argument("--precadastro-sha256", help="sha256 esperado do arquivo de pre-cadastro")
    a.add_argument("--tenant", help="pasta do repositorio do tenant (le tenant.yaml)")
    a.add_argument("--orgao", help="nome do orgao quando nao ha --tenant (so teste)")
    a.add_argument("--endpoint", help="URL https do servidor de implantacao do orgao")
    a.add_argument("--descoberta", choices=["serie", "token", "dhcp", "manual"], default="serie")
    a.add_argument("--dhcp-opcao", type=int, help="numero da opcao DHCP que trouxe o endpoint (128 a 254, RFC 2132); so com --descoberta dhcp")
    a.add_argument("--base", help="fedora-bootc, alma-atomic ou debian")
    a.add_argument("--catalogo", help="padrao: config/nucleo/perfis.yaml (somente leitura)")
    a.add_argument("--regras", help="padrao: decisao/regras.json")
    a.add_argument("--saida", help="arquivo do manifesto (padrao: stdout)")
    a.add_argument("--data", help="gerado_em fixo (AAAA-MM-DDTHH:MM:SSZ), para reproduzir")
    v = sub.add_parser("validar", help="valida um manifesto contra o esquema, o hash e o catalogo")
    v.add_argument("manifesto")
    v.add_argument("--catalogo")
    c = sub.add_parser("campo", help="imprime um campo do manifesto (caminho pontilhado)")
    c.add_argument("manifesto")
    c.add_argument("caminho")
    b = sub.add_parser("bloqueios", help="lista bloqueios do manifesto (sai 3 se houver)")
    b.add_argument("manifesto")
    e = sub.add_parser("exportar-env", help="campos do manifesto como VAR='valor' (uso do motor)")
    e.add_argument("manifesto")
    r = sub.add_parser("registro-perfil", help="imprime o registro de perfil para o inventario")
    r.add_argument("manifesto")
    sub.add_parser("gerar-pin-hash", help="gera o derivado do PIN da TI (nao guarda o PIN)")
    sub.add_parser("sondar", help="sonda esta maquina (Linux) e imprime beta.sonda/v1")
    return p


def main(argv=None):
    args = montar_parser().parse_args(argv)
    try:
        return {"plan": cmd_plan, "validar": cmd_validar, "campo": cmd_campo, "bloqueios": cmd_bloqueios, "exportar-env": cmd_exportar_env, "registro-perfil": cmd_registro_perfil,
                "gerar-pin-hash": cmd_gerar_pin_hash, "sondar": cmd_sondar}[args.cmd](args)
    except ErroDecisao as e:
        print("ERRO [%s] %s" % (e.codigo, e), file=sys.stderr)
        return 4
    except KeyboardInterrupt:
        print("interrompido", file=sys.stderr)
        return 130
