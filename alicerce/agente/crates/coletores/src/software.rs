//! Inventario de software por sistema, atras de uma trait.
use contrato::dados::{ItemSoftware, OrigemSoftware};

/// Limite de itens por evento, para o evento nao crescer sem controle.
pub const MAX_ITENS: usize = 20_000;

pub trait InventarioSoftware {
    fn nome(&self) -> &'static str;
    fn coletar(&self) -> Result<Vec<ItemSoftware>, String>;
}

/// Escolhe a implementacao do sistema em que o binario foi compilado.
pub fn inventario_do_sistema() -> Box<dyn InventarioSoftware> {
    #[cfg(target_os = "windows")]
    return Box::new(windows::Registro);
    #[cfg(target_os = "macos")]
    return Box::new(macos::Aplicativos);
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    return Box::new(linux::PacotesLinux::padrao());
}

fn ordenar(mut v: Vec<ItemSoftware>) -> Vec<ItemSoftware> {
    v.sort_by(|a, b| a.nome.cmp(&b.nome).then_with(|| a.versao.cmp(&b.versao)));
    v.dedup();
    v.truncate(MAX_ITENS);
    v
}

/// Le `/var/lib/dpkg/status`: so pacotes com estado `installed`.
pub fn parse_dpkg_status(texto: &str) -> Vec<ItemSoftware> {
    let mut out = Vec::new();
    for bloco in texto.split("\n\n") {
        let (mut nome, mut versao, mut instalado) = (None, None, false);
        for linha in bloco.lines() {
            if let Some(v) = linha.strip_prefix("Package: ") {
                nome = Some(v.trim().to_string());
            } else if let Some(v) = linha.strip_prefix("Version: ") {
                versao = Some(v.trim().to_string());
            } else if let Some(v) = linha.strip_prefix("Status: ") {
                instalado = v.trim().ends_with(" installed");
            }
        }
        if let (Some(nome), true) = (nome, instalado) {
            out.push(ItemSoftware { nome, versao, origem: OrigemSoftware::Dpkg });
        }
    }
    ordenar(out)
}

/// Saida de `rpm -qa --qf '%{NAME}\t%{VERSION}-%{RELEASE}\n'`.
pub fn parse_rpm(texto: &str) -> Vec<ItemSoftware> {
    let out = texto
        .lines()
        .filter_map(|l| {
            let (n, v) = l.split_once('\t')?;
            (!n.is_empty()).then(|| ItemSoftware {
                nome: n.into(),
                versao: Some(v.trim().to_string()).filter(|v| !v.is_empty()),
                origem: OrigemSoftware::Rpm,
            })
        })
        .collect();
    ordenar(out)
}

#[cfg(not(any(target_os = "windows", target_os = "macos")))]
mod linux {
    use super::*;
    use std::path::PathBuf;
    use std::process::Command;

    pub struct PacotesLinux {
        dpkg_status: PathBuf,
    }

    impl PacotesLinux {
        pub fn padrao() -> Self {
            PacotesLinux { dpkg_status: "/var/lib/dpkg/status".into() }
        }
    }

    impl InventarioSoftware for PacotesLinux {
        fn nome(&self) -> &'static str {
            "linux (dpkg ou rpm)"
        }

        fn coletar(&self) -> Result<Vec<ItemSoftware>, String> {
            if self.dpkg_status.exists() {
                let t = std::fs::read(&self.dpkg_status).map_err(|e| format!("dpkg status: {e}"))?;
                return Ok(parse_dpkg_status(&String::from_utf8_lossy(&t)));
            }
            let saida = Command::new("rpm")
                .args(["-qa", "--qf", "%{NAME}\t%{VERSION}-%{RELEASE}\n"])
                .output()
                .map_err(|e| format!("nem dpkg nem rpm disponiveis: {e}"))?;
            if !saida.status.success() {
                return Err("rpm -qa falhou".into());
            }
            Ok(parse_rpm(&String::from_utf8_lossy(&saida.stdout)))
        }
    }
}

#[cfg(target_os = "windows")]
mod windows {
    use super::*;
    use winreg::enums::{HKEY_LOCAL_MACHINE, KEY_READ, KEY_WOW64_32KEY, KEY_WOW64_64KEY};
    use winreg::RegKey;

    pub struct Registro;

    const UNINSTALL: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall";

    impl InventarioSoftware for Registro {
        fn nome(&self) -> &'static str {
            "windows (registro Uninstall)"
        }

        fn coletar(&self) -> Result<Vec<ItemSoftware>, String> {
            let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
            let mut out = Vec::new();
            for vista in [KEY_WOW64_64KEY, KEY_WOW64_32KEY] {
                let Ok(raiz) = hklm.open_subkey_with_flags(UNINSTALL, KEY_READ | vista) else { continue };
                for sub in raiz.enum_keys().flatten() {
                    let Ok(k) = raiz.open_subkey_with_flags(&sub, KEY_READ | vista) else { continue };
                    let componente: u32 = k.get_value("SystemComponent").unwrap_or(0);
                    let Ok(nome) = k.get_value::<String, _>("DisplayName") else { continue };
                    if componente == 1 || nome.trim().is_empty() {
                        continue;
                    }
                    let versao = k.get_value::<String, _>("DisplayVersion").ok().filter(|v| !v.is_empty());
                    out.push(ItemSoftware { nome, versao, origem: OrigemSoftware::Registro });
                }
            }
            Ok(ordenar(out))
        }
    }
}

#[cfg(target_os = "macos")]
mod macos {
    use super::*;

    pub struct Aplicativos;

    impl InventarioSoftware for Aplicativos {
        fn nome(&self) -> &'static str {
            "macos (/Applications)"
        }

        fn coletar(&self) -> Result<Vec<ItemSoftware>, String> {
            let mut out = Vec::new();
            let dir = std::fs::read_dir("/Applications").map_err(|e| format!("/Applications: {e}"))?;
            for e in dir.flatten() {
                let p = e.path();
                if p.extension().and_then(|x| x.to_str()) != Some("app") {
                    continue;
                }
                let nome = p.file_stem().and_then(|s| s.to_str()).unwrap_or_default().to_string();
                let versao = plist::Value::from_file(p.join("Contents/Info.plist"))
                    .ok()
                    .and_then(|v| {
                        let d = v.as_dictionary()?;
                        let s = d.get("CFBundleShortVersionString").or_else(|| d.get("CFBundleVersion"))?;
                        s.as_string().map(str::to_string)
                    });
                if !nome.is_empty() {
                    out.push(ItemSoftware { nome, versao, origem: OrigemSoftware::Aplicativos });
                }
            }
            Ok(ordenar(out))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dpkg_so_instalados() {
        let t = "Package: bash\nStatus: install ok installed\nVersion: 5.2-1\n\n\
                 Package: velho\nStatus: deinstall ok config-files\nVersion: 1.0\n\n\
                 Package: nano\nStatus: install ok installed\nVersion: 8.0\nDescription: x\n";
        let v = parse_dpkg_status(t);
        assert_eq!(v.len(), 2);
        assert_eq!(v[0].nome, "bash");
        assert_eq!(v[1].versao.as_deref(), Some("8.0"));
    }

    #[test]
    fn rpm_parse() {
        let v = parse_rpm("bash\t5.2-1.fc40\nnano\t8.0-2\n\nlixo-sem-tab\n");
        assert_eq!(v.len(), 2);
        assert_eq!(v[0].origem, OrigemSoftware::Rpm);
    }

    #[test]
    fn inventario_real_roda_e_e_valido() {
        let inv = inventario_do_sistema();
        // em contêiner minimo pode nao haver dpkg nem rpm: so exigimos que o resultado seja valido se houver
        if let Ok(itens) = inv.coletar() {
            let v = serde_json::json!({ "itens": itens });
            contrato::validar_dados("inventario.software", &v).unwrap();
        }
    }
}
