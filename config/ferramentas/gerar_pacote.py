#!/usr/bin/env python3
"""Gera o pacote de configuracao do tenant (plan.md secao 3.4), sem assinar.

Saida, dentro de --saida:
    pacote-<sha256>.tar.zst        tarball deterministico (tar.gz se o Python nao tiver zstd)
    pacote-<sha256>.indice.json    hash do tar, hash do arquivo compactado, tamanho
    canais/<canal>.json            ponteiro do canal para o hash (SEM assinatura)

<sha256> e o hash do tar nao compactado, que nao depende da versao do compressor.
Dentro do tar: manifest.json (hash por arquivo), orgao.json, secretarias/*.json,
maquinas/*.json, travas.json e, se --raiz-politicas for informado, estacao/politicas/*.

Mesma entrada e mesma --data-emissao geram os mesmos bytes. O tar usa mtime fixo, dono 0,
modo 0644, nomes ordenados e formato GNU.

Assinatura: este script NAO assina. O pipeline de release assina o arquivo e o ponteiro
com minisign (ou cosign com chave local, sem Sigstore publico). Veja config/README.md.
"""
from __future__ import annotations

import argparse
import datetime as dt
import gzip
import hashlib
import io
import json
import os
import sys
import tarfile
from pathlib import Path

import compor
import validar

try:  # Python 3.14+
    from compression import zstd as _zstd
except ImportError:  # pragma: no cover - depende da versao do Python
    _zstd = None


class ErroPacote(Exception):
    pass


def json_canonico(obj) -> bytes:
    return (json.dumps(obj, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode("utf-8")


def sha256(dados: bytes) -> str:
    return hashlib.sha256(dados).hexdigest()


def instante_emissao(texto: str | None) -> dt.datetime:
    if texto:
        d = dt.datetime.fromisoformat(texto.replace("Z", "+00:00"))
        return d if d.tzinfo else d.replace(tzinfo=dt.timezone.utc)
    epoca = os.environ.get("SOURCE_DATE_EPOCH")
    if epoca:
        return dt.datetime.fromtimestamp(int(epoca), dt.timezone.utc)
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0)


def montar_arquivos(comp: compor.Composicao, raiz_politicas: Path | None) -> tuple[dict[str, bytes], list[str]]:
    """Arquivos do pacote (sem o manifesto). Devolve tambem as politicas pendentes."""
    ar: dict[str, bytes] = {}
    ar["orgao.json"] = json_canonico(validar.derivar_campos(comp.orgao))
    for slug, doc in comp.secretarias.items():
        ar[f"secretarias/{slug}.json"] = json_canonico(validar.derivar_campos(doc))
    for mid, doc in comp.maquinas.items():
        ar[f"maquinas/{mid}.json"] = json_canonico(validar.derivar_campos(doc))
    ar["travas.json"] = json_canonico({"esquema": "beta.travas/v1", "travas": comp.regras})

    refs = set((comp.orgao.get("politicas") or {}).get("arquivos", []) or [])
    for p in (comp.orgao.get("perfis") or {}).values():
        refs.update(p.get("politicas", []) or [])
    pendentes: list[str] = []
    for ref in sorted(refs):
        if raiz_politicas is not None and (raiz_politicas / ref).is_file():
            ar[ref] = (raiz_politicas / ref).read_bytes()
        else:
            pendentes.append(ref)
    if raiz_politicas is not None and pendentes:
        raise ErroPacote("politicas citadas e nao encontradas em %s: %s" % (raiz_politicas, ", ".join(pendentes)))
    return ar, pendentes


def montar_tar(arquivos: dict[str, bytes], epoca: int) -> bytes:
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w", format=tarfile.GNU_FORMAT) as tf:
        for nome in sorted(arquivos):
            info = tarfile.TarInfo(nome)
            info.size = len(arquivos[nome])
            info.mtime = epoca
            info.mode = 0o644
            info.uid = info.gid = 0
            info.uname = info.gname = ""
            tf.addfile(info, io.BytesIO(arquivos[nome]))
    return buf.getvalue()


def compactar(tar: bytes) -> tuple[bytes, str]:
    if _zstd is not None:
        return _zstd.compress(tar, level=19), "tar.zst"
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode="wb", mtime=0, filename="", compresslevel=9) as gz:
        gz.write(tar)
    return buf.getvalue(), "tar.gz"


def gerar(dir_tenant: Path, dir_nucleo: Path, saida: Path, canal: str | None = None,
          data_emissao: str | None = None, raiz_politicas: Path | None = None,
          hoje: dt.date | None = None, com_renderizados: bool = False) -> dict:
    rel, comp = validar.validar_tenant(dir_tenant, dir_nucleo, hoje or dt.date.today(), raiz_politicas)
    if not rel.ok or comp is None:
        raise ErroPacote("o tenant nao passa na validacao; nenhum pacote foi gerado:\n  - " + "\n  - ".join(rel.erros))

    emissao = instante_emissao(data_emissao)
    epoca = int(emissao.timestamp())
    arquivos, pendentes = montar_arquivos(comp, raiz_politicas)
    if com_renderizados:  # config/renderizadores: chromium, desktop, keycloak, opentofu, perfis
        sys.path.append(str(Path(__file__).resolve().parents[1] / "renderizadores"))
        import renderizar as _rend
        try:
            extras, _ = _rend.renderizar_tudo(comp)
        except _rend.ErroRender as e:
            raise ErroPacote(str(e)) from e
        for caminho, dados in extras.items():
            arquivos[f"renderizados/{caminho}"] = dados

    achados = []
    for nome, dados in arquivos.items():
        achados += validar.varrer_texto(dados.decode("utf-8", errors="replace"), nome)
    if achados:
        raise ErroPacote("o renderizador achou padrao de segredo ou dado pessoal; pacote recusado:\n  - " + "\n  - ".join(achados))

    canal = canal or comp.orgao["nucleo"]["canal"]
    validade = (comp.orgao.get("atualizacao") or {}).get("validade_pacote_dias", 30)
    manifesto = {
        "esquema_manifesto": "beta.pacote/v1",
        "tenant": comp.orgao["orgao"],
        "esquema_tenant": comp.orgao["esquema"],
        "nucleo": {"versao": comp.nucleo_versao, "sha256": comp.nucleo_hash},
        "canal_origem": canal,
        "emitido_em": emissao.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "valido_ate": (emissao + dt.timedelta(days=validade)).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "arquivos": {n: sha256(d) for n, d in sorted(arquivos.items())},
        "politicas_pendentes": pendentes,
        "sbom": None,
        "assinatura": "externa: pacote-<hash>.sig e canais/<canal>.json, gerados pelo pipeline de release",
    }
    arquivos["manifest.json"] = json_canonico(manifesto)

    tar = montar_tar(arquivos, epoca)
    h = sha256(tar)
    comprimido, formato = compactar(tar)

    saida.mkdir(parents=True, exist_ok=True)
    (saida / "canais").mkdir(exist_ok=True)
    nome_pacote = f"pacote-{h}.{formato}"
    (saida / nome_pacote).write_bytes(comprimido)
    indice = {
        "hash": h,
        "arquivo": nome_pacote,
        "formato": formato,
        "arquivo_sha256": sha256(comprimido),
        "tamanho": len(comprimido),
        "manifest_sha256": sha256(arquivos["manifest.json"]),
        "tenant": manifesto["tenant"],
    }
    (saida / f"pacote-{h}.indice.json").write_bytes(json_canonico(indice))
    ponteiro = {"canal": canal, "tenant": manifesto["tenant"], "pacote": h, "emitido_em": manifesto["emitido_em"], "assinatura": None}
    (saida / "canais" / f"{canal}.json").write_bytes(json_canonico(ponteiro))
    indice["_saida"] = str(saida / nome_pacote)
    indice["_pendentes"] = pendentes
    return indice


def verificar(caminho: Path) -> dict:
    """Confere o hash do tar e de cada arquivo contra o manifesto. NAO verifica assinatura."""
    bruto = caminho.read_bytes()
    if caminho.name.endswith(".tar.zst"):
        if _zstd is None:
            raise ErroPacote("este Python nao tem zstd (use 3.14 ou mais novo)")
        tar = _zstd.decompress(bruto)
    else:
        tar = gzip.decompress(bruto)
    esperado = caminho.name.split(".")[0].removeprefix("pacote-")
    if sha256(tar) != esperado:
        raise ErroPacote("o hash do conteudo difere do nome do arquivo (pacote adulterado)")
    with tarfile.open(fileobj=io.BytesIO(tar)) as tf:
        conteudo = {m.name: tf.extractfile(m).read() for m in tf.getmembers() if m.isfile()}
    manifesto = json.loads(conteudo["manifest.json"])
    for nome, h in manifesto["arquivos"].items():
        if nome not in conteudo or sha256(conteudo[nome]) != h:
            raise ErroPacote(f"o arquivo {nome} nao confere com o manifesto")
    extras = set(conteudo) - set(manifesto["arquivos"]) - {"manifest.json"}
    if extras:
        raise ErroPacote(f"arquivos fora do manifesto: {sorted(extras)}")
    return manifesto


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Gera o pacote de configuracao (sem assinar).")
    ap.add_argument("--tenant", type=Path)
    ap.add_argument("--nucleo", type=Path, default=compor.raiz_config() / "nucleo")
    ap.add_argument("--saida", type=Path, help="pasta de saida")
    ap.add_argument("--canal", choices=["dev", "piloto", "estavel"])
    ap.add_argument("--data-emissao", help="ISO 8601 (ex. 2026-01-15T12:00:00Z). Padrao: SOURCE_DATE_EPOCH ou agora")
    ap.add_argument("--raiz-politicas", type=Path, help="raiz do repositorio com estacao/politicas/ para embutir no pacote")
    ap.add_argument("--renderizar", action="store_true",
                    help="inclui no pacote a saida de config/renderizadores (em renderizados/)")
    ap.add_argument("--verificar", type=Path, help="confere um pacote ja gerado e sai")
    a = ap.parse_args(argv)
    try:
        if a.verificar:
            m = verificar(a.verificar)
            print(f"OK: {len(m['arquivos'])} arquivo(s) conferem com o manifesto (assinatura nao verificada).")
            return 0
        if not (a.tenant and a.saida):
            ap.error("informe --tenant e --saida")
        r = gerar(a.tenant, a.nucleo, a.saida, a.canal, a.data_emissao, a.raiz_politicas,
                   com_renderizados=a.renderizar)
    except ErroPacote as e:
        print(f"ERRO: {e}", file=sys.stderr)
        return 1
    print(f"Pacote: {r['_saida']}\nHash:   {r['hash']}")
    if r["_pendentes"]:
        print("AVISO: politicas citadas e nao embutidas (use --raiz-politicas): " + ", ".join(r["_pendentes"]))
    print("Sem assinatura. Assine com o pipeline de release, por exemplo:\n"
          f"  minisign -Sm {r['_saida']}   # e o ponteiro canais/<canal>.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
