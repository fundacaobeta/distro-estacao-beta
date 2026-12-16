//! Receptor de teste: aceita `POST /v1/eventos` (NDJSON, gzip opcional), valida cada linha com o
//! contrato e grava as validas em um arquivo NDJSON. Nao e um backend de producao.
use flate2::read::GzDecoder;
use std::fs::OpenOptions;
use std::io::{BufRead, BufReader, Read, Write};
use std::net::TcpListener;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

const MAX_CORPO: usize = 16 * 1024 * 1024;

pub struct Config {
    pub saida: PathBuf,
    pub tls: Option<Arc<rustls::ServerConfig>>,
}

/// Atende conexoes ate `parar` ficar verdadeiro (o listener deve estar em modo bloqueante).
pub fn servir(listener: TcpListener, cfg: Config, parar: Arc<AtomicBool>) -> std::io::Result<()> {
    listener.set_nonblocking(true)?;
    let saida = Arc::new(Mutex::new(OpenOptions::new().create(true).append(true).open(&cfg.saida)?));
    while !parar.load(Ordering::Relaxed) {
        match listener.accept() {
            Ok((s, _)) => {
                let (saida, tls) = (saida.clone(), cfg.tls.clone());
                std::thread::spawn(move || {
                    let _ = s.set_nonblocking(false);
                    let _ = s.set_read_timeout(Some(Duration::from_secs(10)));
                    let _ = match tls {
                        Some(t) => match rustls::ServerConnection::new(t) {
                            Ok(c) => atender(rustls::StreamOwned::new(c, s), &saida),
                            Err(_) => Ok(()),
                        },
                        None => atender(s, &saida),
                    };
                });
            }
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => std::thread::sleep(Duration::from_millis(20)),
            Err(e) => return Err(e),
        }
    }
    Ok(())
}

fn resposta<W: Write>(w: &mut W, codigo: u16, texto: &str, corpo: &str) -> std::io::Result<()> {
    write!(w, "HTTP/1.1 {codigo} {texto}\r\nContent-Length: {}\r\nContent-Type: text/plain\r\n\r\n{corpo}", corpo.len())?;
    w.flush()
}

fn atender<S: Read + Write>(s: S, saida: &Mutex<std::fs::File>) -> std::io::Result<()> {
    let mut r = BufReader::new(s);
    loop {
        let mut linha = String::new();
        if r.read_line(&mut linha)? == 0 {
            return Ok(());
        }
        let mut partes = linha.split_whitespace();
        let (metodo, caminho) = (partes.next().unwrap_or("").to_string(), partes.next().unwrap_or("").to_string());
        let (mut tam, mut gzip) = (0usize, false);
        loop {
            let mut h = String::new();
            r.read_line(&mut h)?;
            let h = h.trim_end().to_ascii_lowercase();
            if h.is_empty() {
                break;
            }
            if let Some(v) = h.strip_prefix("content-length:") {
                tam = v.trim().parse().unwrap_or(0);
            }
            if h.starts_with("content-encoding:") && h.contains("gzip") {
                gzip = true;
            }
        }
        if tam > MAX_CORPO {
            return resposta(r.get_mut(), 413, "Payload Too Large", "corpo grande demais");
        }
        let mut corpo = vec![0u8; tam];
        r.read_exact(&mut corpo)?;
        if caminho != "/v1/eventos" {
            resposta(r.get_mut(), 404, "Not Found", "rota desconhecida")?;
            continue;
        }
        if metodo != "POST" {
            resposta(r.get_mut(), 405, "Method Not Allowed", "use POST")?;
            continue;
        }
        let mut texto = String::new();
        let lido = if gzip {
            GzDecoder::new(&corpo[..]).take(MAX_CORPO as u64 * 4).read_to_string(&mut texto)
        } else {
            corpo.as_slice().read_to_string(&mut texto)
        };
        if lido.is_err() {
            resposta(r.get_mut(), 400, "Bad Request", "corpo ilegivel")?;
            continue;
        }
        let mut validas = Vec::new();
        let mut erro = None;
        for (i, l) in texto.lines().filter(|l| !l.trim().is_empty()).enumerate() {
            match contrato::Evento::de_linha(l) {
                Ok(_) => validas.push(l),
                Err(e) => {
                    erro = Some(format!("linha {}: {e}", i + 1));
                    break;
                }
            }
        }
        match erro {
            // lote inteiro recusado: o agente nao deve reenviar um lote que o contrato rejeita
            Some(e) => resposta(r.get_mut(), 422, "Unprocessable Entity", &e)?,
            None => {
                {
                    let mut f = saida.lock().unwrap();
                    for l in &validas {
                        writeln!(f, "{l}")?;
                    }
                    f.flush()?;
                }
                resposta(r.get_mut(), 202, "Accepted", &format!("{}", validas.len()))?;
            }
        }
    }
}
