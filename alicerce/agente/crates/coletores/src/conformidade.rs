//! Conformidade da politica da estacao (`conformidade.politica`).
//!
//! So le arquivos que o `beta-firstboot` deixa (estacao/instalador/firstboot): o manifesto
//! `etc/estacao-beta/instalacao.json` e o resultado `var/lib/estacao-beta/firstboot.concluido`
//! (ou `firstboot.recusado`). O firstboot ja verificou esquema, hash e selo do manifesto antes de
//! aplicar; aqui so se confere que o resultado corresponde ao manifesto e que os arquivos das
//! travas estao no lugar. Nao calcula hash, nao executa comando e nao le dado pessoal.
use contrato::dados::{ConformidadePolitica, EstadoPolitica};
use serde_json::Value;
use std::path::Path;

pub const POLITICA: &str = "estacao-beta";
const MANIFESTO: &str = "etc/estacao-beta/instalacao.json";
const CONCLUIDO: &str = "var/lib/estacao-beta/firstboot.concluido";
const RECUSADO: &str = "var/lib/estacao-beta/firstboot.recusado";
/// Limite de leitura de cada arquivo (o manifesto real tem poucos kB).
const MAX_BYTES: u64 = 256 * 1024;

/// Travas (spec estacao/travas-shadow-ti): id e arquivo que `estacao/politicas/instalar.sh` grava.
/// `obrigatoria = false`: so aparece se existir (o sysctl de userns e opcional por tenant).
const TRAVAS: &[(&str, &str, bool)] = &[
    ("polkit", "etc/polkit-1/rules.d/49-beta-travas.rules", true),
    ("sudoers-ti", "etc/sudoers.d/10-beta-ti", true),
    ("usbguard", "etc/usbguard/usbguard-daemon.conf", true),
    ("fapolicyd", "etc/fapolicyd/rules.d/05-beta-areas-gravaveis.rules", true),
    ("dconf", "etc/dconf/db/beta.d/locks/00-travas", true),
    ("usb-somente-leitura", "etc/udev/rules.d/70-beta-usb-somente-leitura.rules", true),
    ("tmp-noexec", "etc/systemd/system/tmp.mount.d/10-beta-noexec.conf", true),
    ("userns", "etc/sysctl.d/50-beta-userns.conf", false),
];

fn ler_json(raiz: &Path, rel: &str) -> Option<Value> {
    use std::io::Read;
    let f = std::fs::File::open(raiz.join(rel)).ok()?;
    let mut b = Vec::new();
    f.take(MAX_BYTES).read_to_end(&mut b).ok()?;
    serde_json::from_slice(&b).ok()
}

fn existe(raiz: &Path, rel: &str) -> bool {
    raiz.join(rel).exists()
}

fn divergente(codigo: &str) -> ConformidadePolitica {
    ConformidadePolitica {
        politica: POLITICA.into(),
        estado: EstadoPolitica::Divergente,
        codigo: Some(codigo.into()),
        edicao: None,
        versao: None,
        hash_configuracao: None,
        travas_ativas: vec![],
        pendencias: vec![],
    }
}

fn eh_hash(s: &str) -> bool {
    s.len() == 64 && s.bytes().all(|b| matches!(b, b'0'..=b'9' | b'a'..=b'f'))
}

/// Pendencia valida para o esquema: so `[a-z0-9:/._-]`, ate 96 caracteres. O que nao couber e descartado.
fn pendencia_valida(s: &str) -> bool {
    !s.is_empty() && s.len() <= 96 && s.bytes().all(|b| matches!(b, b'a'..=b'z' | b'0'..=b'9' | b':' | b'/' | b'.' | b'_' | b'-'))
}

/// Estado da politica aplicada na estacao, a partir de `raiz` (`/` em producao).
pub fn politica_da_estacao(raiz: &Path) -> ConformidadePolitica {
    if existe(raiz, RECUSADO) {
        return divergente("manifesto-recusado");
    }
    let Some(m) = ler_json(raiz, MANIFESTO) else {
        return divergente("manifesto-ausente");
    };
    let hash = m.get("hash_configuracao").and_then(Value::as_str).filter(|h| eh_hash(h));
    let edicao = m
        .pointer("/configuracao/edicao")
        .and_then(Value::as_str)
        .filter(|e| matches!(*e, "lite" | "comum" | "escolar"));
    let (Some(hash), Some(edicao)) = (hash, edicao) else {
        return divergente("manifesto-invalido");
    };
    let mut r = divergente("firstboot-pendente");
    r.edicao = Some(edicao.into());
    r.hash_configuracao = Some(hash.into());

    let Some(c) = ler_json(raiz, CONCLUIDO) else { return r };
    r.versao = c.get("firstboot_versao").and_then(Value::as_str).filter(|v| !v.is_empty() && v.len() <= 32).map(str::to_string);
    if c.get("hash_configuracao").and_then(Value::as_str) != Some(hash) || c.get("edicao").and_then(Value::as_str) != Some(edicao) {
        r.codigo = Some("hash-diferente".into());
        return r;
    }
    let Some(pol) = c.get("politica").filter(|p| p.is_object()) else {
        r.codigo = Some("politica-nao-aplicada".into());
        return r;
    };

    let mut pendencias = Vec::new();
    for (id, rel, obrigatoria) in TRAVAS {
        if existe(raiz, rel) {
            r.travas_ativas.push((*id).into());
        } else if *obrigatoria {
            pendencias.push(format!("trava-ausente:{id}"));
        }
    }
    if let Some(l) = pol.get("usr_pendente_na_imagem").and_then(Value::as_array) {
        for p in l.iter().filter_map(Value::as_str) {
            let p = format!("imagem:{}", p.trim_start_matches('/'));
            if pendencia_valida(&p) {
                pendencias.push(p);
            }
        }
    }
    pendencias.sort();
    pendencias.dedup();
    pendencias.truncate(32);
    if pendencias.is_empty() {
        r.estado = EstadoPolitica::Aplicada;
        r.codigo = None;
    } else {
        r.codigo = Some("pendencias".into());
        r.pendencias = pendencias;
    }
    r
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    const H: &str = "0dcbfd1472b5ad6a57a382dfd0296c2e2d1ad53da47fd364429728dc6cde6adb";

    fn gravar(raiz: &Path, rel: &str, t: &str) {
        let p = raiz.join(rel);
        fs::create_dir_all(p.parent().unwrap()).unwrap();
        fs::write(p, t).unwrap();
    }

    fn estacao(d: &Path, pendente: &str) {
        gravar(d, MANIFESTO, &format!(r#"{{"hash_configuracao":"{H}","configuracao":{{"edicao":"comum"}},"origem":{{"id_maquina":"x"}}}}"#));
        gravar(
            d,
            CONCLUIDO,
            &format!(r#"{{"hash_configuracao":"{H}","edicao":"comum","firstboot_versao":"1","politica":{{"usr_pendente_na_imagem":[{pendente}]}}}}"#),
        );
        for (_, rel, _) in TRAVAS {
            gravar(d, rel, "x");
        }
    }

    fn valida(c: &ConformidadePolitica) {
        contrato::validar_dados("conformidade.politica", &serde_json::to_value(c).unwrap()).unwrap();
    }

    #[test]
    fn sem_manifesto_e_divergente() {
        let d = tempfile::tempdir().unwrap();
        let c = politica_da_estacao(d.path());
        assert_eq!(c.estado, EstadoPolitica::Divergente);
        assert_eq!(c.codigo.as_deref(), Some("manifesto-ausente"));
        valida(&c);
    }

    #[test]
    fn aplicada_informa_edicao_hash_versao_e_travas() {
        let d = tempfile::tempdir().unwrap();
        estacao(d.path(), "");
        let c = politica_da_estacao(d.path());
        assert_eq!(c.estado, EstadoPolitica::Aplicada);
        assert_eq!((c.edicao.as_deref(), c.versao.as_deref(), c.hash_configuracao.as_deref()), (Some("comum"), Some("1"), Some(H)));
        assert_eq!(c.travas_ativas.len(), TRAVAS.len());
        assert!(c.pendencias.is_empty() && c.codigo.is_none());
        valida(&c);
    }

    #[test]
    fn trava_ausente_e_pendencia_da_imagem_divergem() {
        let d = tempfile::tempdir().unwrap();
        estacao(d.path(), r#""/usr/share/polkit-1/actions/org.estacaobeta.policy""#);
        fs::remove_file(d.path().join("etc/sudoers.d/10-beta-ti")).unwrap();
        let c = politica_da_estacao(d.path());
        assert_eq!(c.estado, EstadoPolitica::Divergente);
        assert!(c.pendencias.contains(&"trava-ausente:sudoers-ti".to_string()));
        assert!(c.pendencias.contains(&"imagem:usr/share/polkit-1/actions/org.estacaobeta.policy".to_string()));
        assert!(!c.travas_ativas.contains(&"sudoers-ti".to_string()));
        valida(&c);
    }

    #[test]
    fn hash_diferente_firstboot_pendente_e_recusado() {
        let d = tempfile::tempdir().unwrap();
        estacao(d.path(), "");
        gravar(d.path(), CONCLUIDO, r#"{"hash_configuracao":"aaaa","edicao":"comum","politica":{}}"#);
        assert_eq!(politica_da_estacao(d.path()).codigo.as_deref(), Some("hash-diferente"));
        fs::remove_file(d.path().join(CONCLUIDO)).unwrap();
        let c = politica_da_estacao(d.path());
        assert_eq!(c.codigo.as_deref(), Some("firstboot-pendente"));
        valida(&c);
        gravar(d.path(), RECUSADO, "{}");
        assert_eq!(politica_da_estacao(d.path()).codigo.as_deref(), Some("manifesto-recusado"));
    }

    #[test]
    fn politica_nao_aplicada_e_manifesto_invalido() {
        let d = tempfile::tempdir().unwrap();
        estacao(d.path(), "");
        gravar(d.path(), CONCLUIDO, &format!(r#"{{"hash_configuracao":"{H}","edicao":"comum","politica":null}}"#));
        assert_eq!(politica_da_estacao(d.path()).codigo.as_deref(), Some("politica-nao-aplicada"));
        gravar(d.path(), MANIFESTO, "{nao e json");
        assert_eq!(politica_da_estacao(d.path()).codigo.as_deref(), Some("manifesto-ausente"));
        gravar(d.path(), MANIFESTO, r#"{"hash_configuracao":"curto"}"#);
        assert_eq!(politica_da_estacao(d.path()).codigo.as_deref(), Some("manifesto-invalido"));
    }
}
