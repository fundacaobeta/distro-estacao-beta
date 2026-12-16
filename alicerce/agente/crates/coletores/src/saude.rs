use contrato::dados::SaudeRecursos;
use sysinfo::{CpuRefreshKind, Disks, MemoryRefreshKind, RefreshKind, System, MINIMUM_CPU_UPDATE_INTERVAL};

/// Le CPU, RAM e disco. Mantem o `System` entre amostras (a CPU e medida entre duas leituras).
pub struct Amostrador {
    sys: System,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Amostra {
    pub cpu_pct: f32,
    pub ram_pct: f32,
    pub disco_pct: f32,
}

impl Amostrador {
    pub fn novo() -> Self {
        let mut sys = System::new_with_specifics(
            RefreshKind::nothing()
                .with_cpu(CpuRefreshKind::nothing().with_cpu_usage())
                .with_memory(MemoryRefreshKind::nothing().with_ram()),
        );
        sys.refresh_cpu_usage();
        Amostrador { sys }
    }

    /// A CPU sai da media desde a leitura anterior. Na primeira amostra, espere
    /// `MINIMUM_CPU_UPDATE_INTERVAL` (`Amostrador::aquecer`).
    pub fn aquecer(&self) {
        std::thread::sleep(MINIMUM_CPU_UPDATE_INTERVAL);
    }

    pub fn amostrar(&mut self) -> Amostra {
        self.sys.refresh_cpu_usage();
        self.sys.refresh_memory_specifics(MemoryRefreshKind::nothing().with_ram());
        let total = self.sys.total_memory().max(1) as f64;
        let ram_pct = (self.sys.used_memory() as f64 / total * 100.0) as f32;
        Amostra {
            cpu_pct: self.sys.global_cpu_usage().clamp(0.0, 100.0),
            ram_pct: ram_pct.clamp(0.0, 100.0),
            disco_pct: disco_pct_max(),
        }
    }
}

impl Default for Amostrador {
    fn default() -> Self {
        Self::novo()
    }
}

/// Maior percentual de uso entre os discos fixos.
fn disco_pct_max() -> f32 {
    Disks::new_with_refreshed_list()
        .list()
        .iter()
        .filter(|d| !d.is_removable() && d.total_space() > 0)
        .map(|d| {
            let t = d.total_space() as f64;
            ((t - d.available_space() as f64) / t * 100.0) as f32
        })
        .fold(0.0, f32::max)
        .clamp(0.0, 100.0)
}

/// Agrega amostras de uma janela em um `saude.recursos`.
#[derive(Default)]
pub struct Acumulador {
    n: u32,
    cpu: f64,
    ram: f64,
    cpu_max: f32,
    ram_max: f32,
    disco_max: f32,
}

impl Acumulador {
    pub fn somar(&mut self, a: Amostra) {
        self.n += 1;
        self.cpu += a.cpu_pct as f64;
        self.ram += a.ram_pct as f64;
        self.cpu_max = self.cpu_max.max(a.cpu_pct);
        self.ram_max = self.ram_max.max(a.ram_pct);
        self.disco_max = self.disco_max.max(a.disco_pct);
    }

    pub fn amostras(&self) -> u32 {
        self.n
    }

    /// Fecha a janela. `None` se nao houve amostras. Zera o acumulador.
    pub fn fechar(&mut self, inicio: &str, fim: &str) -> Option<SaudeRecursos> {
        if self.n == 0 {
            return None;
        }
        let n = self.n as f64;
        let r1 = |x: f64| ((x * 10.0).round() / 10.0) as f32;
        let out = SaudeRecursos {
            janela_inicio: inicio.into(),
            janela_fim: fim.into(),
            amostras: self.n,
            cpu_pct_media: r1(self.cpu / n),
            cpu_pct_max: r1(self.cpu_max as f64),
            ram_pct_media: r1(self.ram / n),
            ram_pct_max: r1(self.ram_max as f64),
            disco_pct_max: r1(self.disco_max as f64),
        };
        *self = Acumulador::default();
        Some(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn acumulador_agrega_e_zera() {
        let mut a = Acumulador::default();
        assert!(a.fechar("i", "f").is_none());
        a.somar(Amostra { cpu_pct: 10.0, ram_pct: 40.0, disco_pct: 50.0 });
        a.somar(Amostra { cpu_pct: 30.0, ram_pct: 60.0, disco_pct: 55.0 });
        let s = a.fechar("2026-12-15T10:00:00Z", "2026-12-15T10:05:00Z").unwrap();
        assert_eq!(s.amostras, 2);
        assert_eq!(s.cpu_pct_media, 20.0);
        assert_eq!(s.cpu_pct_max, 30.0);
        assert_eq!(s.ram_pct_media, 50.0);
        assert_eq!(s.disco_pct_max, 55.0);
        assert_eq!(a.amostras(), 0);
    }

    #[test]
    fn amostra_real_fica_entre_0_e_100() {
        let mut m = Amostrador::novo();
        m.aquecer();
        let a = m.amostrar();
        for v in [a.cpu_pct, a.ram_pct, a.disco_pct] {
            assert!((0.0..=100.0).contains(&v), "{v}");
        }
        assert!(a.ram_pct > 0.0);
    }
}
