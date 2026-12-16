use contrato::dados::{Cpu, Disco, Hardware, So, TipoDisco};
use sysinfo::{CpuRefreshKind, DiskKind, Disks, MemoryRefreshKind, RefreshKind, System};

/// Inventario de hardware e SO. Nao inclui hostname, serial, MAC nem nome de usuario.
pub fn hardware() -> Hardware {
    let sys = System::new_with_specifics(
        RefreshKind::nothing()
            .with_cpu(CpuRefreshKind::nothing())
            .with_memory(MemoryRefreshKind::nothing().with_ram()),
    );
    let modelo = sys
        .cpus()
        .first()
        .map(|c| c.brand().trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "desconhecido".into());
    let nucleos_logicos = sys.cpus().len().max(1) as u32;
    let cpu = Cpu {
        modelo,
        nucleos_fisicos: System::physical_core_count().map(|n| n as u32),
        nucleos_logicos,
        arquitetura: std::env::consts::ARCH.into(),
        nivel_x86_64: crate::x86::nivel_local(),
    };
    Hardware {
        cpu,
        ram_total_mb: sys.total_memory() / (1024 * 1024),
        discos: discos(),
        so: so(),
    }
}

fn discos() -> Vec<Disco> {
    let lista = Disks::new_with_refreshed_list();
    let mut vistos = std::collections::HashSet::new();
    let mut out = Vec::new();
    for d in lista.list() {
        if d.is_removable() || d.total_space() == 0 {
            continue;
        }
        // varios pontos de montagem do mesmo dispositivo (subvolumes, bind mounts) contam uma vez
        if !vistos.insert(d.name().to_os_string()) {
            continue;
        }
        let tipo = match d.kind() {
            DiskKind::SSD => TipoDisco::Ssd,
            DiskKind::HDD => TipoDisco::Hdd,
            _ => TipoDisco::Desconhecido,
        };
        out.push(Disco { tipo, total_mb: d.total_space() / (1024 * 1024) });
    }
    out
}

fn so() -> So {
    let familia = match std::env::consts::OS {
        "macos" => "macos",
        "windows" => "windows",
        _ => "linux",
    };
    So {
        familia: familia.into(),
        nome: System::name().unwrap_or_else(|| std::env::consts::OS.into()),
        versao: System::os_version().unwrap_or_else(|| "desconhecida".into()),
        kernel: System::kernel_version(),
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn hardware_basico_e_valido_no_contrato() {
        let h = super::hardware();
        assert!(h.cpu.nucleos_logicos >= 1);
        assert!(h.ram_total_mb > 0);
        assert!(!h.so.nome.is_empty());
        let v = serde_json::to_value(&h).unwrap();
        contrato::validar_dados("inventario.hardware", &v).unwrap();
        #[cfg(target_arch = "x86_64")]
        assert!(h.cpu.nivel_x86_64.is_some());
    }
}
