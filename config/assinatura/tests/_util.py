"""Apoio dos testes de assinatura. Chaves de teste sao geradas aqui, em pasta temporaria."""
import datetime as dt
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ASSINATURA = Path(__file__).resolve().parents[1]
CONFIG = ASSINATURA.parent
FERRAMENTAS = CONFIG / "ferramentas"
for p in (str(ASSINATURA), str(FERRAMENTAS)):
    if p not in sys.path:
        sys.path.insert(0, p)

TEM_MINISIGN = shutil.which(os.environ.get("BETA_MINISIGN", "minisign")) is not None
TEM_SSH_GIT = shutil.which("ssh-keygen") is not None and shutil.which("git") is not None
precisa_minisign = unittest.skipUnless(TEM_MINISIGN, "minisign nao encontrado (veja README: BETA_BIN ou instale)")

os.environ["BETA_PYTHON"] = sys.executable
os.environ["BETA_SEM_SENHA"] = "1"  # so nos testes: chaves descartaveis, sem senha


def sh(*args, cwd=None, entrada=None, env=None):
    """Roda um comando. Com BETA_SH=dash (por exemplo), os scripts .sh rodam nesse interpretador."""
    interprete = os.environ.get("BETA_SH")
    if interprete and str(args[0]).endswith(".sh"):
        args = (interprete,) + args
    return subprocess.run([str(a) for a in args], capture_output=True, text=True, cwd=cwd, input=entrada,
                          env={**os.environ, **(env or {})})


def agora():
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0)


def iso(d):
    return d.strftime("%Y-%m-%dT%H:%M:%SZ")


class Mundo:
    """Fundacao + dois tenants + espelhos em pasta temporaria."""

    def __init__(self, tenant="prefeitura-betim-exemplo"):
        self._tmp = tempfile.TemporaryDirectory(prefix="beta-assin-")
        self.raiz = Path(self._tmp.name)
        self.tenant = tenant
        self.chaves = self.raiz / "chaves"
        self.esp_f = self.raiz / "espelho-fundacao"
        self.esp_t = self.raiz / "espelho-tenant"
        self.estado = self.raiz / "estado"
        for nome in ("fundacao", "tenant", "outro", "intruso"):
            r = sh(ASSINATURA / "assinar.sh", "gerar-chave", nome, self.chaves)
            assert r.returncode == 0, r.stderr
        self.fundacao_pub = self.chaves / "fundacao.pub"
        self.esp_f.mkdir()
        self.esp_t.mkdir()

    def limpar(self):
        self._tmp.cleanup()

    def k(self, nome):
        return self.chaves / f"{nome}.key"

    def pub(self, nome):
        return self.chaves / f"{nome}.pub"

    def autorizar(self, tenant=None, chave="tenant", dias=365, serial=1, assinar_com="fundacao", destino_nome=None):
        tenant = tenant or self.tenant
        r = sh(ASSINATURA / "assinar.sh", "autorizacao", "--chave-fundacao", self.k(assinar_com), "--tenant", tenant,
               "--pub", self.pub(chave), "--dias", dias, "--serial", serial, "--saida", self.esp_f)
        assert r.returncode == 0, r.stderr
        if destino_nome:  # renomeia para simular arquivo trocado de lugar
            for suf in ("", ".minisig"):
                shutil.move(self.esp_f / f"autorizacao-{tenant}.json{suf}", self.esp_f / f"autorizacao-{destino_nome}.json{suf}")

    def revogar(self, serial=1, dias=7, chaves=(), pacotes=(), nucleos=()):
        args = ["revogacao", "--chave-fundacao", self.k("fundacao"), "--serial", serial, "--dias", dias, "--saida", self.esp_f]
        for c in chaves:
            args += ["--revogar-chave", c]
        for p in pacotes:
            args += ["--proibir-pacote", p]
        for n in nucleos:
            args += ["--proibir-nucleo", n]
        r = sh(ASSINATURA / "assinar.sh", *args)
        assert r.returncode == 0, r.stderr

    def publicar(self, saida_pacote, chave="tenant", tenant=None):
        """Assina o que gerar_pacote produziu e copia para o espelho do tenant."""
        r = sh(ASSINATURA / "assinar.sh", "pacote", "--chave", self.k(chave), "--tenant", tenant or self.tenant,
               "--saida", saida_pacote)
        assert r.returncode == 0, r.stderr
        (self.esp_t / "canais").mkdir(exist_ok=True)
        for f in Path(saida_pacote).glob("pacote-*"):
            shutil.copy(f, self.esp_t / f.name)
        for f in (Path(saida_pacote) / "canais").glob("*"):
            shutil.copy(f, self.esp_t / "canais" / f.name)

    def puxar(self, canal="piloto", **kw):
        args = [ASSINATURA / "puxar.sh", "--tenant", self.tenant, "--canal", canal, "--fundacao-pub", self.fundacao_pub,
                "--estado", self.estado, "--espelho-tenant", self.esp_t, "--espelho-fundacao", self.esp_f]
        for k, v in kw.items():
            args += ["--" + k.replace("_", "-"), v]
        return sh(*args)

    def atual(self):
        l = self.estado / "atual"
        return os.readlink(l) if l.is_symlink() else None
