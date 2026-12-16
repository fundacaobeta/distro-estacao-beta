#!/usr/bin/env python3
"""Verificacao da cadeia de confianca da Estacao Beta (so biblioteca padrao).

Cadeia (docs/specs/gestao/configuracao-como-codigo, plan.md 3.4):

    chave publica da Fundacao (na imagem)
      -> autorizacao do tenant (JSON assinado pela Fundacao: tenant, chave, validade)
        -> pacote-<hash>.tar.zst e canais/<canal>.json (assinados pela chave do tenant)
    + lista de revogacao (JSON assinado pela Fundacao, com validade curta e serial)

Subcomandos (saida 0 = confiavel; 2 = recusado, com o motivo em stderr):
    cadeia   confere tudo de um tenant e imprime o hash do pacote do canal (JSON)
    nucleo   confere que a tag do nucleo em nucleo.lock e assinada (git tag -v) e que o hash confere
    extrair  extrai um pacote ja verificado, recusando caminhos perigosos
    trocar   troca um link simbolico de forma atomica (rename)
"""
from __future__ import annotations

import argparse
import datetime as dt
import gzip
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import minisign_py as ms  # noqa: E402
from minisign_py import ChavePublica, ErroAssinatura  # noqa: E402

try:  # Python 3.14+
    from compression import zstd as _zstd
except ImportError:  # pragma: no cover
    _zstd = None

SKEW = dt.timedelta(minutes=5)  # tolerancia de relogio para "emitido no futuro"


class Recusado(ErroAssinatura):
    """Algo na cadeia nao e confiavel: nada deve ser aplicado."""


def agora_utc() -> dt.datetime:
    return dt.datetime.now(dt.timezone.utc)


def parse_tempo(texto: str) -> dt.datetime:
    try:
        d = dt.datetime.fromisoformat(texto.replace("Z", "+00:00"))
    except (ValueError, AttributeError) as e:
        raise Recusado(f"data invalida: {texto!r}") from e
    return d if d.tzinfo else d.replace(tzinfo=dt.timezone.utc)


def sha256(dados: bytes) -> str:
    return hashlib.sha256(dados).hexdigest()


def _sig_de(caminho: Path) -> str:
    sig = Path(str(caminho) + ".minisig")
    if not sig.is_file():
        raise Recusado(f"sem assinatura: falta {sig.name}")
    return sig.read_text(encoding="utf-8")


def _verificar_arquivo(caminho: Path, chave: ChavePublica) -> tuple[bytes, dict]:
    dados = caminho.read_bytes()
    try:
        comentario = ms.verificar(dados, _sig_de(caminho), chave)
    except ErroAssinatura as e:
        raise Recusado(f"{caminho.name}: {e}") from e
    return dados, ms.comentario_para_dict(comentario)


def _json(dados: bytes, o_que: str) -> dict:
    try:
        d = json.loads(dados)
    except ValueError as e:
        raise Recusado(f"{o_que}: JSON invalido") from e
    if not isinstance(d, dict):
        raise Recusado(f"{o_que}: esperado um objeto JSON")
    return d


# ---------------------------------------------------------------- metadados da Fundacao

def verificar_revogacao(caminho: Path, fundacao: ChavePublica, agora: dt.datetime, serial_minimo: int = 0) -> dict:
    dados, _ = _verificar_arquivo(caminho, fundacao)
    r = _json(dados, "revogacao")
    if r.get("esquema") != "beta.revogacao/v1":
        raise Recusado("revogacao: esquema desconhecido")
    if parse_tempo(r["valida_ate"]) <= agora:
        raise Recusado("revogacao: a lista expirou (valida_ate); busque uma nova antes de aplicar qualquer pacote")
    if parse_tempo(r["emitida_em"]) > agora + SKEW:
        raise Recusado("revogacao: emitida no futuro (relogio da maquina errado?)")
    if int(r["serial"]) < serial_minimo:
        raise Recusado(f"revogacao: serial {r['serial']} menor que o ja visto ({serial_minimo}); possivel volta a versao antiga")
    return r


def verificar_autorizacao(caminho: Path, tenant: str, fundacao: ChavePublica, revogacao: dict,
                          agora: dt.datetime) -> ChavePublica:
    dados, _ = _verificar_arquivo(caminho, fundacao)
    a = _json(dados, "autorizacao")
    if a.get("esquema") != "beta.autorizacao/v1":
        raise Recusado("autorizacao: esquema desconhecido")
    if a.get("tenant") != tenant:
        raise Recusado(f"autorizacao: e do tenant {a.get('tenant')!r}, esta maquina e do tenant {tenant!r}")
    if not (parse_tempo(a["valido_de"]) - SKEW <= agora < parse_tempo(a["valido_ate"])):
        raise Recusado("autorizacao: fora da validade")
    chave = ms.ler_chave_publica(a["chave_publica"])
    if chave.id_hex != a["id_chave"]:
        raise Recusado("autorizacao: id_chave nao bate com a chave publica")
    if chave.id_hex in set(revogacao.get("chaves_revogadas", [])):
        raise Recusado(f"a chave do tenant {chave.id_hex} foi revogada")
    return chave


# ---------------------------------------------------------------- canal e pacote

def verificar_canal(caminho: Path, tenant: str, canal: str, chave: ChavePublica,
                    emitido_em_visto: str | None = None) -> dict:
    dados, com = _verificar_arquivo(caminho, chave)
    p = _json(dados, "canal")
    if com.get("tenant") != tenant or com.get("canal") != canal:
        raise Recusado("canal: o comentario assinado nao bate com tenant e canal esperados")
    if p.get("tenant") != tenant or p.get("canal") != canal:
        raise Recusado("canal: o ponteiro e de outro tenant ou canal")
    if not re.fullmatch(r"[0-9a-f]{64}", str(p.get("pacote", ""))):
        raise Recusado("canal: hash do pacote invalido")
    if emitido_em_visto and parse_tempo(p["emitido_em"]) < parse_tempo(emitido_em_visto):
        raise Recusado("canal: ponteiro mais antigo que o ja aplicado (ataque de volta a versao antiga)")
    return p


def _descompactar(nome: str, bruto: bytes) -> bytes:
    if nome.endswith(".tar.gz"):
        return gzip.decompress(bruto)
    if nome.endswith(".tar.zst"):
        if _zstd is not None:
            return _zstd.decompress(bruto)
        try:
            return subprocess.run(["zstd", "-dc"], input=bruto, capture_output=True, check=True).stdout
        except (OSError, subprocess.CalledProcessError) as e:
            raise Recusado("este sistema nao descompacta zstd (Python 3.14+ ou o programa zstd)") from e
    raise Recusado(f"formato de pacote desconhecido: {nome}")


def verificar_pacote(caminho: Path, tenant: str, chave: ChavePublica, revogacao: dict, agora: dt.datetime,
                     hash_esperado: str | None = None) -> tuple[dict, dict[str, bytes]]:
    """Assinatura -> hash -> manifesto -> validade -> proibicoes. Devolve (manifesto, arquivos)."""
    m = re.fullmatch(r"pacote-([0-9a-f]{64})\.tar\.(zst|gz)", caminho.name)
    if not m:
        raise Recusado(f"nome de pacote invalido: {caminho.name}")
    h = m.group(1)
    if hash_esperado and h != hash_esperado:
        raise Recusado("o pacote baixado nao e o que o canal aponta")
    bruto, com = _verificar_arquivo(caminho, chave)
    if com.get("tenant") != tenant or com.get("hash") != h:
        raise Recusado("pacote: o comentario assinado nao bate com tenant e hash")
    if h in set(revogacao.get("pacotes_proibidos", [])):
        raise Recusado("pacote proibido pela lista de revogacao (versao com falha de seguranca)")
    tar = _descompactar(caminho.name, bruto)
    if sha256(tar) != h:
        raise Recusado("o conteudo nao confere com o hash do nome do arquivo")
    with tarfile.open(fileobj=io.BytesIO(tar)) as tf:
        arquivos = {x.name: tf.extractfile(x).read() for x in tf.getmembers() if x.isfile()}
        if any(not x.isfile() for x in tf.getmembers()):
            raise Recusado("pacote com entrada que nao e arquivo comum (link, dispositivo, pasta)")
    manifesto = _json(arquivos.get("manifest.json", b""), "manifest.json")
    if manifesto.get("tenant") != tenant:
        raise Recusado("manifesto: pacote de outro tenant")
    for nome, hh in manifesto.get("arquivos", {}).items():
        if nome not in arquivos or sha256(arquivos[nome]) != hh:
            raise Recusado(f"manifesto: {nome} nao confere")
    if set(arquivos) - set(manifesto.get("arquivos", {})) - {"manifest.json"}:
        raise Recusado("manifesto: ha arquivos fora do manifesto")
    if parse_tempo(manifesto["valido_ate"]) <= agora:
        raise Recusado("pacote expirado (valido_ate)")
    if manifesto.get("nucleo", {}).get("versao") in set(revogacao.get("nucleo_versoes_proibidas", [])):
        raise Recusado("a versao do nucleo deste pacote esta proibida")
    return manifesto, arquivos


def cadeia(a: argparse.Namespace) -> tuple[dict, dict[str, bytes] | None]:
    agora = parse_tempo(a.agora) if a.agora else agora_utc()
    fundacao = ms.ler_chave_publica(Path(a.fundacao_pub).read_text(encoding="utf-8"))
    meta = Path(a.meta)
    rev = verificar_revogacao(meta / "revogacao.json", fundacao, agora, a.serial_visto)
    chave = verificar_autorizacao(meta / f"autorizacao-{a.tenant}.json", a.tenant, fundacao, rev, agora)
    pont = verificar_canal(Path(a.canal_arquivo), a.tenant, a.canal, chave, a.emitido_em_visto)
    resultado = {"pacote": pont["pacote"], "emitido_em": pont["emitido_em"], "serial_revogacao": int(rev["serial"]),
                 "chave_tenant": chave.id_hex}
    arquivos = None
    if a.pacote:
        manifesto, arquivos = verificar_pacote(Path(a.pacote), a.tenant, chave, rev, agora, pont["pacote"])
        resultado["valido_ate"] = manifesto["valido_ate"]
        resultado["nucleo"] = manifesto.get("nucleo", {}).get("versao")
    return resultado, arquivos


# ---------------------------------------------------------------- extracao e troca atomica

def extrair(arquivos: dict[str, bytes], destino: Path) -> None:
    destino.mkdir(parents=True, exist_ok=True)
    raiz = destino.resolve()
    for nome, dados in sorted(arquivos.items()):
        alvo = (destino / nome).resolve()
        if nome.startswith("/") or ".." in Path(nome).parts or raiz not in alvo.parents:
            raise Recusado(f"caminho perigoso no pacote: {nome}")
        alvo.parent.mkdir(parents=True, exist_ok=True)
        alvo.write_bytes(dados)
        os.chmod(alvo, 0o644)


def trocar_link(link: Path, alvo: str) -> None:
    """Aponta `link` para `alvo` com rename(2), que e atomico: quem le ve o antigo ou o novo."""
    tmp = link.with_name(f".{link.name}.novo.{os.getpid()}")
    if tmp.is_symlink() or tmp.exists():
        tmp.unlink()
    os.symlink(alvo, tmp)
    os.replace(tmp, link)


# ---------------------------------------------------------------- tag do nucleo

def hash_nucleo(pasta: Path) -> str:
    """Mesmo algoritmo de config/ferramentas/compor.py (hash_nucleo); o teste garante a igualdade."""
    h = hashlib.sha256()
    for arq in sorted(p for p in pasta.rglob("*") if p.is_file() and "__pycache__" not in p.parts):
        h.update(arq.relative_to(pasta).as_posix().encode())
        h.update(b"\0")
        h.update(arq.read_bytes())
        h.update(b"\0")
    return h.hexdigest()


def ler_lock(caminho: Path) -> tuple[str, str]:
    texto = caminho.read_text(encoding="utf-8")
    v = re.search(r'^versao:\s*"?([0-9][^"\s#]*)"?', texto, re.M)
    s = re.search(r'^sha256:\s*"?([0-9a-f]{64})"?', texto, re.M)
    if not v or not s:
        raise Recusado("nucleo.lock sem versao ou sha256")
    return v.group(1), s.group(1)


def verificar_tag_nucleo(lock: Path, repo: Path, allowed_signers: Path | None = None,
                         caminho_nucleo: str = "config/nucleo") -> str:
    """A tag v<versao> do nucleo precisa ter assinatura valida (git tag -v) e o conteudo
    da tag precisa ter o sha256 do nucleo.lock. Devolve a versao."""
    versao, esperado = ler_lock(lock)
    tag = f"v{versao}"
    git = ["git", "-C", str(repo)]
    if allowed_signers:  # tags assinadas com chave SSH (gpg.format=ssh)
        git += ["-c", "gpg.format=ssh", "-c", f"gpg.ssh.allowedSignersFile={allowed_signers}"]
    r = subprocess.run(git + ["tag", "-v", tag], capture_output=True, text=True)
    if r.returncode != 0:
        raise Recusado(f"a tag {tag} do nucleo nao tem assinatura valida (git tag -v): {r.stderr.strip().splitlines()[-1:] or ''}")
    with tempfile.TemporaryDirectory(prefix="beta-nucleo-") as t:
        a = subprocess.run(git + ["archive", f"{tag}^{{tree}}", caminho_nucleo], capture_output=True)
        if a.returncode != 0:
            raise Recusado(f"nao consegui exportar {caminho_nucleo} da tag {tag}")
        with tarfile.open(fileobj=io.BytesIO(a.stdout)) as tf:
            tf.extractall(t, filter="data")
        obtido = hash_nucleo(Path(t) / caminho_nucleo)
    if obtido != esperado:
        raise Recusado(f"o nucleo da tag {tag} tem sha256 {obtido}, mas o nucleo.lock diz {esperado}")
    return versao


# ---------------------------------------------------------------- CLI

def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("cadeia")
    c.add_argument("--fundacao-pub", required=True)
    c.add_argument("--meta", required=True, help="pasta com revogacao.json e autorizacao-<tenant>.json (+ .minisig)")
    c.add_argument("--tenant", required=True)
    c.add_argument("--canal", required=True)
    c.add_argument("--canal-arquivo", required=True)
    c.add_argument("--pacote")
    c.add_argument("--serial-visto", type=int, default=0)
    c.add_argument("--emitido-em-visto")
    c.add_argument("--agora", help="ISO 8601 (so para teste)")
    n = sub.add_parser("nucleo")
    n.add_argument("--lock", required=True)
    n.add_argument("--repo-nucleo", required=True)
    n.add_argument("--allowed-signers")
    n.add_argument("--caminho-nucleo", default="config/nucleo")
    e = sub.add_parser("extrair")
    e.add_argument("--fundacao-pub", required=True)
    e.add_argument("--meta", required=True)
    e.add_argument("--tenant", required=True)
    e.add_argument("--canal", required=True)
    e.add_argument("--canal-arquivo", required=True)
    e.add_argument("--pacote", required=True)
    e.add_argument("--destino", required=True)
    e.add_argument("--serial-visto", type=int, default=0)
    e.add_argument("--emitido-em-visto")
    e.add_argument("--agora")
    t = sub.add_parser("trocar")
    t.add_argument("--link", required=True)
    t.add_argument("--alvo", required=True)
    a = ap.parse_args(argv)
    try:
        if a.cmd == "cadeia":
            print(json.dumps(cadeia(a)[0], sort_keys=True))
        elif a.cmd == "nucleo":
            v = verificar_tag_nucleo(Path(a.lock), Path(a.repo_nucleo), Path(a.allowed_signers) if a.allowed_signers else None, a.caminho_nucleo)
            print(f"OK: tag v{v} do nucleo assinada e com o hash do nucleo.lock")
        elif a.cmd == "extrair":
            r, arquivos = cadeia(a)
            extrair(arquivos, Path(a.destino))
            print(json.dumps(r, sort_keys=True))
        elif a.cmd == "trocar":
            trocar_link(Path(a.link), a.alvo)
    except (Recusado, ErroAssinatura) as ex:
        print(f"RECUSADO: {ex}", file=sys.stderr)
        return 2
    except (OSError, KeyError, ValueError) as ex:
        print(f"RECUSADO: entrada ilegivel ou incompleta ({type(ex).__name__}: {ex})", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
