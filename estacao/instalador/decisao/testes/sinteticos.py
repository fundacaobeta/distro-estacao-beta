"""Hardware sintetico (beta.inventario/v1 valido + extras) para os testes e os exemplos.

Nao sao maquinas reais: sao casos de borda escolhidos para exercitar a regra de decisao.
"""
import hashlib
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(RAIZ / "ferramentas" / "inventario"))

GPU_INTEL = {"fabricante": "Intel Corporation", "modelo": "HD Graphics 4000", "driver": "i915", "driver_versao": None}
GPU_NVIDIA = {"fabricante": "NVIDIA Corporation", "modelo": "GeForce GTX 1650", "driver": "nouveau", "driver_versao": None}
GPU_AMD = {"fabricante": "AMD", "modelo": "Radeon RX 6600", "driver": "amdgpu", "driver_versao": None}
USB_WACOM = {"barramento": "usb", "vid": "056a", "pid": "0374", "classes": ["03"]}
USB_LEITOR_CARTAO = {"barramento": "usb", "vid": "04e6", "pid": "5790", "classes": ["0b"]}
USB_ZEBRA = {"barramento": "usb", "vid": "0a5f", "pid": "0100", "classes": ["07"]}

CPU_POR_NIVEL = {
    0: dict(cpu_64bits=False), 1: dict(cpu_64bits=True), 2: dict(cpu_64bits=True),
    3: dict(cpu_64bits=True), 4: dict(cpu_64bits=True),
}


def maquina(serial="EXEMPLO-TESTE-0001", ram_mb=3900, nivel=2, gpus=(GPU_INTEL,), gl=True,
            discos=(("SSD", 256),), firmware="UEFI", tpm=True, secure_boot=True,
            perifericos=(), monitores=None):
    """Sonda beta.sonda/v1 sintetica. `ram_mb` e a RAM medida (menor que a nominal)."""
    id_maquina = hashlib.sha256(serial.encode()).hexdigest()[:16] if serial else "0" * 16
    flags = {"v%d" % i: nivel >= i for i in (1, 2, 3, 4)}
    inv = {
        "esquema": "beta.inventario/v1", "id_maquina": id_maquina, "id_origem": "serial",
        "coletado_em": "2026-01-15T12:00:00Z",
        "coletor": {"nome": "sintetico", "versao": "1", "plataforma": "linux", "executou_como_admin": None},
        "fabricante": "Sintetico", "modelo": "Caso de teste", "serial": serial,
        "cpu": {"modelo": "CPU sintetica", "fabricante": "GenuineIntel", "nucleos_fisicos": 2, "nucleos_logicos": 4,
                "arquitetura": "x86_64", "nivel_x86_64": nivel, "nivel_metodo": "flags", "flags_nivel": flags,
                **CPU_POR_NIVEL[nivel]},
        "ram_mb": ram_mb,
        "discos": [{"tipo": t, "barramento": "sata", "tamanho_gb": g} for t, g in discos],
        "gpus": list(gpus),
        "tpm": {"presente": bool(tpm), "versao": "2.0" if tpm else None, "metodo": "sintetico"},
        "firmware": firmware, "secure_boot": secure_boot if firmware == "UEFI" else None,
        "so": {"familia": "linux", "nome": "Sintetico", "versao": "1", "build": "6.12", "arquitetura": "x86_64"},
        "impressoras": [], "rede": [{"tipo": "ethernet", "mac": "02:00:00:00:00:01"}], "avisos": [],
    }
    return {"esquema": "beta.sonda/v1", "inventario": inv,
            "extras": {"gl_por_hardware": gl, "perifericos": list(perifericos), "monitores_conectados": monitores}}
