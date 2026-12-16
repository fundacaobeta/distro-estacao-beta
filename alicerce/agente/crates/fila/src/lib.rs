//! Fila local duravel em arquivos NDJSON rotativos.
//!
//! - Cada evento e uma linha. As linhas vao para segmentos `<seq>-<classe>.ndj`; cada segmento tem uma
//!   unica classe de prioridade, e ha um segmento ativo por classe.
//! - Um segmento e selado ao atingir `max_segmento_bytes` (ou em `selar`). O envio so le segmentos
//!   selados e so os apaga em `confirmar`: entrega "pelo menos uma vez".
//! - Limite de tamanho: ao passar de `limite_bytes`, descarta o segmento mais antigo da classe menos
//!   importante (saude, depois estado do agente, depois SaaS, por fim inventario e conformidade).
//! - Apos um travamento, os segmentos que estavam ativos viram selados na reabertura. Uma ultima
//!   linha truncada e ignorada na leitura (`ler_linhas` descarta linhas que nao fecham com `\n`).
use std::collections::BTreeMap;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

/// Prioridade de descarte: classe menor e descartada primeiro.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Classe {
    Saude = 0,
    Estado = 1,
    Saas = 2,
    Inventario = 3,
}

impl Classe {
    pub fn do_tipo(tipo: &str) -> Classe {
        match tipo {
            "saude.recursos" => Classe::Saude,
            "agente.estado" => Classe::Estado,
            t if t.starts_with("saas.") => Classe::Saas,
            _ => Classe::Inventario,
        }
    }
    fn de_num(n: u8) -> Option<Classe> {
        [Classe::Saude, Classe::Estado, Classe::Saas, Classe::Inventario].get(n as usize).copied()
    }
}

#[derive(Clone, Debug)]
pub struct Config {
    pub dir: PathBuf,
    /// Tamanho maximo da fila em disco (por exemplo 50 MB).
    pub limite_bytes: u64,
    pub max_segmento_bytes: u64,
}

impl Config {
    pub fn padrao(dir: impl Into<PathBuf>) -> Self {
        Config { dir: dir.into(), limite_bytes: 50 * 1024 * 1024, max_segmento_bytes: 256 * 1024 }
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Estatisticas {
    pub eventos: u64,
    pub bytes: u64,
    pub segmentos: u64,
    /// Eventos descartados pelo limite de tamanho desde que a fila foi aberta.
    pub descartados: u64,
}

#[derive(Debug)]
struct Seg {
    classe: Classe,
    bytes: u64,
    eventos: u64,
    selado: bool,
}

struct Ativo {
    seq: u64,
    arq: File,
}

/// Segmentos selados entregues para envio. Devolva a `confirmar` depois do envio com sucesso.
#[derive(Debug)]
pub struct Lote {
    seqs: Vec<u64>,
    pub linhas: Vec<String>,
}

pub struct Fila {
    cfg: Config,
    segs: BTreeMap<u64, Seg>,
    ativos: [Option<Ativo>; 4],
    prox_seq: u64,
    descartados: u64,
}

fn nome_seg(seq: u64, c: Classe) -> String {
    format!("{seq:012}-{}.ndj", c as u8)
}

fn parse_nome(n: &str) -> Option<(u64, Classe)> {
    let base = n.strip_suffix(".ndj")?;
    let (s, c) = base.split_once('-')?;
    Some((s.parse().ok()?, Classe::de_num(c.parse().ok()?)?))
}

fn ler_linhas(p: &Path) -> io::Result<Vec<String>> {
    let t = fs::read(p)?;
    let t = String::from_utf8_lossy(&t);
    // so linhas completas (terminadas em \n); a ultima, se truncada, e descartada
    let completo = match t.rfind('\n') {
        Some(i) => &t[..=i],
        None => "",
    };
    Ok(completo.lines().filter(|l| !l.trim().is_empty()).map(str::to_string).collect())
}

impl Fila {
    pub fn abrir(cfg: Config) -> io::Result<Fila> {
        fs::create_dir_all(&cfg.dir)?;
        let mut segs = BTreeMap::new();
        let mut max = 0;
        for e in fs::read_dir(&cfg.dir)? {
            let e = e?;
            let Some((seq, classe)) = e.file_name().to_str().and_then(parse_nome) else { continue };
            let eventos = ler_linhas(&e.path()).map(|l| l.len() as u64).unwrap_or(0);
            segs.insert(seq, Seg { classe, bytes: e.metadata()?.len(), eventos, selado: true });
            max = max.max(seq);
        }
        Ok(Fila { cfg, segs, ativos: [None, None, None, None], prox_seq: max + 1, descartados: 0 })
    }

    pub fn estatisticas(&self) -> Estatisticas {
        Estatisticas {
            eventos: self.segs.values().map(|s| s.eventos).sum(),
            bytes: self.segs.values().map(|s| s.bytes).sum(),
            segmentos: self.segs.len() as u64,
            descartados: self.descartados,
        }
    }

    /// Grava um evento (uma linha JSON, sem quebra de linha) e aplica o limite de tamanho.
    pub fn empilhar(&mut self, tipo: &str, linha: &str) -> io::Result<()> {
        if linha.contains('\n') {
            return Err(io::Error::new(io::ErrorKind::InvalidInput, "linha NDJSON nao pode ter quebra de linha"));
        }
        let classe = Classe::do_tipo(tipo);
        let i = classe as usize;
        let cheio = self.ativos[i]
            .as_ref()
            .map(|a| self.segs[&a.seq].bytes >= self.cfg.max_segmento_bytes)
            .unwrap_or(false);
        if cheio {
            self.selar_classe(i);
        }
        if self.ativos[i].is_none() {
            let seq = self.prox_seq;
            self.prox_seq += 1;
            let arq = OpenOptions::new().create_new(true).append(true).open(self.cfg.dir.join(nome_seg(seq, classe)))?;
            self.segs.insert(seq, Seg { classe, bytes: 0, eventos: 0, selado: false });
            self.ativos[i] = Some(Ativo { seq, arq });
        }
        let a = self.ativos[i].as_mut().expect("ativo criado acima");
        let mut buf = String::with_capacity(linha.len() + 1);
        buf.push_str(linha);
        buf.push('\n');
        a.arq.write_all(buf.as_bytes())?;
        a.arq.flush()?;
        let s = self.segs.get_mut(&a.seq).expect("segmento registrado");
        s.bytes += buf.len() as u64;
        s.eventos += 1;
        self.aplicar_limite()
    }

    fn selar_classe(&mut self, i: usize) {
        if let Some(a) = self.ativos[i].take() {
            let _ = a.arq.sync_data();
            if let Some(s) = self.segs.get_mut(&a.seq) {
                s.selado = true;
            }
        }
    }

    /// Sela todos os segmentos ativos para que o envio os enxergue.
    pub fn selar(&mut self) {
        for i in 0..4 {
            self.selar_classe(i);
        }
    }

    fn aplicar_limite(&mut self) -> io::Result<()> {
        while self.estatisticas().bytes > self.cfg.limite_bytes {
            // menor classe primeiro; dentro da classe, o mais antigo (menor seq)
            let alvo = self.segs.iter().min_by_key(|(seq, s)| (s.classe, **seq)).map(|(q, s)| (*q, s.classe));
            let Some((seq, classe)) = alvo else { break };
            if self.ativos[classe as usize].as_ref().is_some_and(|a| a.seq == seq) {
                self.selar_classe(classe as usize);
            }
            self.remover(seq, true)?;
        }
        Ok(())
    }

    fn remover(&mut self, seq: u64, contar_descarte: bool) -> io::Result<()> {
        if let Some(s) = self.segs.remove(&seq) {
            if contar_descarte {
                self.descartados += s.eventos;
            }
            match fs::remove_file(self.cfg.dir.join(nome_seg(seq, s.classe))) {
                Err(e) if e.kind() != io::ErrorKind::NotFound => return Err(e),
                _ => {}
            }
        }
        Ok(())
    }

    /// Le o proximo lote de segmentos selados (mais antigos primeiro), ate `max_bytes`
    /// (sempre pelo menos um segmento).
    pub fn proximo_lote(&self, max_bytes: u64) -> io::Result<Option<Lote>> {
        let (mut seqs, mut linhas, mut total) = (Vec::new(), Vec::new(), 0u64);
        for (seq, s) in self.segs.iter().filter(|(_, s)| s.selado) {
            if !seqs.is_empty() && total + s.bytes > max_bytes {
                break;
            }
            linhas.extend(ler_linhas(&self.cfg.dir.join(nome_seg(*seq, s.classe)))?);
            seqs.push(*seq);
            total += s.bytes;
        }
        Ok((!seqs.is_empty()).then_some(Lote { seqs, linhas }))
    }

    /// Apaga os segmentos do lote entregue com sucesso.
    pub fn confirmar(&mut self, lote: Lote) -> io::Result<()> {
        for seq in lote.seqs {
            self.remover(seq, false)?;
        }
        Ok(())
    }

    /// Descarta um lote que o servidor recusou de forma definitiva (por exemplo HTTP 4xx).
    pub fn descartar(&mut self, lote: Lote) -> io::Result<()> {
        for seq in lote.seqs {
            self.remover(seq, true)?;
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cfg(d: &Path, limite: u64, seg: u64) -> Config {
        Config { dir: d.into(), limite_bytes: limite, max_segmento_bytes: seg }
    }

    #[test]
    fn empilha_sela_le_e_confirma() {
        let d = tempfile::tempdir().unwrap();
        let mut f = Fila::abrir(cfg(d.path(), 1 << 20, 1 << 10)).unwrap();
        f.empilhar("saude.recursos", r#"{"a":1}"#).unwrap();
        f.empilhar("inventario.hardware", r#"{"b":2}"#).unwrap();
        assert!(f.proximo_lote(1 << 20).unwrap().is_none(), "ativos ainda nao aparecem");
        f.selar();
        let l = f.proximo_lote(1 << 20).unwrap().unwrap();
        assert_eq!(l.linhas.len(), 2);
        f.confirmar(l).unwrap();
        assert_eq!(f.estatisticas().eventos, 0);
        assert_eq!(fs::read_dir(d.path()).unwrap().count(), 0);
    }

    #[test]
    fn sobrevive_a_reabertura_e_a_linha_truncada() {
        let d = tempfile::tempdir().unwrap();
        {
            let mut f = Fila::abrir(cfg(d.path(), 1 << 20, 1 << 10)).unwrap();
            f.empilhar("agente.estado", r#"{"a":1}"#).unwrap();
            f.empilhar("agente.estado", r#"{"a":2}"#).unwrap();
        } // sem selar: simula o fim do processo
        let seg = fs::read_dir(d.path()).unwrap().next().unwrap().unwrap().path();
        let mut a = OpenOptions::new().append(true).open(seg).unwrap();
        a.write_all(br#"{"a":3"#).unwrap(); // linha truncada por queda de energia
        let mut f = Fila::abrir(cfg(d.path(), 1 << 20, 1 << 10)).unwrap();
        let l = f.proximo_lote(1 << 20).unwrap().unwrap();
        assert_eq!(l.linhas, vec![r#"{"a":1}"#, r#"{"a":2}"#]);
        f.empilhar("agente.estado", r#"{"a":4}"#).unwrap(); // nao colide com o segmento existente
    }

    #[test]
    fn rotaciona_por_tamanho() {
        let d = tempfile::tempdir().unwrap();
        let mut f = Fila::abrir(cfg(d.path(), 1 << 20, 64)).unwrap();
        for i in 0..20 {
            f.empilhar("saas.uso", &format!(r#"{{"i":{i:04}}}"#)).unwrap();
        }
        assert!(f.estatisticas().segmentos > 2);
        assert_eq!(f.estatisticas().eventos, 20);
    }

    #[test]
    fn descarte_preserva_inventario_e_derruba_saude_antiga_primeiro() {
        let d = tempfile::tempdir().unwrap();
        let mut f = Fila::abrir(cfg(d.path(), 400, 64)).unwrap();
        f.empilhar("inventario.hardware", &format!(r#"{{"inv":"{}"}}"#, "x".repeat(40))).unwrap();
        f.empilhar("inventario.software", &format!(r#"{{"inv":"{}"}}"#, "y".repeat(40))).unwrap();
        for i in 0..100 {
            f.empilhar("saude.recursos", &format!(r#"{{"saude":{i:04}}}"#)).unwrap();
        }
        let e = f.estatisticas();
        assert!(e.bytes <= 400, "{e:?}");
        assert!(e.descartados > 0);
        f.selar();
        let linhas = f.proximo_lote(1 << 20).unwrap().unwrap().linhas;
        assert_eq!(linhas.iter().filter(|l| l.contains("inv")).count(), 2, "inventario foi preservado");
        // a saude que sobrou e a mais recente
        let ultimo = linhas.iter().filter(|l| l.contains("saude")).last().unwrap();
        assert!(ultimo.contains("0099"));
    }

    #[test]
    fn descarta_inventario_so_quando_nao_resta_nada_menos_importante() {
        let d = tempfile::tempdir().unwrap();
        let mut f = Fila::abrir(cfg(d.path(), 200, 64)).unwrap();
        for i in 0..20 {
            f.empilhar("inventario.hardware", &format!(r#"{{"i":{i:04}}}"#)).unwrap();
        }
        assert!(f.estatisticas().bytes <= 200);
        assert!(f.estatisticas().descartados > 0);
    }

    #[test]
    fn rejeita_quebra_de_linha() {
        let d = tempfile::tempdir().unwrap();
        let mut f = Fila::abrir(cfg(d.path(), 1 << 20, 64)).unwrap();
        assert!(f.empilhar("saas.uso", "a\nb").is_err());
    }
}
