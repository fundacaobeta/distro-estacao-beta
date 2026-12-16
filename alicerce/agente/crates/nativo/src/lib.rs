//! Host de mensagens nativas: stdin/stdout com prefixo de 4 bytes no byte order nativo
//! (little-endian em todas as plataformas suportadas), JSON UTF-8.
//! Quem usa o host fornece um `Destino`; o host valida, completa e entrega.
use contrato::nativo::{Coleta, Mensagem, Operacao, RespostaConfig, RespostaErro, RespostaEventos, VERSAO};
use contrato::{Evento, Origem};
use std::io::{self, Read, Write};

/// Limite de uma mensagem recebida (a extensao agrega por 15 min; 256 eventos cabem folgados).
pub const MAX_MENSAGEM: u32 = 1024 * 1024;

/// Le uma mensagem. `Ok(None)` quando o navegador fechou o canal (EOF antes do prefixo).
pub fn ler_mensagem<R: Read>(r: &mut R) -> io::Result<Option<Vec<u8>>> {
    let mut p = [0u8; 4];
    match r.read_exact(&mut p) {
        Ok(()) => {}
        Err(e) if e.kind() == io::ErrorKind::UnexpectedEof => return Ok(None),
        Err(e) => return Err(e),
    }
    let n = u32::from_ne_bytes(p);
    if n > MAX_MENSAGEM {
        return Err(io::Error::new(io::ErrorKind::InvalidData, format!("mensagem de {n} bytes passa do limite")));
    }
    let mut corpo = vec![0u8; n as usize];
    r.read_exact(&mut corpo)?;
    Ok(Some(corpo))
}

/// O Chromium limita a resposta do host a 1 MB.
pub fn escrever_mensagem<W: Write>(w: &mut W, corpo: &[u8]) -> io::Result<()> {
    if corpo.len() > 1024 * 1024 {
        return Err(io::Error::new(io::ErrorKind::InvalidInput, "resposta passa de 1 MB"));
    }
    w.write_all(&(corpo.len() as u32).to_ne_bytes())?;
    w.write_all(corpo)?;
    w.flush()
}

/// O que o agente fornece ao host.
pub trait Destino {
    fn tenant(&self) -> &str;
    fn dispositivo(&self) -> &str;
    fn catalogo_aprovado(&self) -> Vec<String>;
    fn coleta_saas(&self) -> bool;
    /// Guarda um evento ja validado (na fila ou no spool).
    fn aceitar(&mut self, evento: Evento) -> io::Result<()>;
}

fn erro_json(m: &str) -> Vec<u8> {
    serde_json::to_vec(&RespostaErro { v: VERSAO, erro: m.into() }).expect("serializa")
}

/// Trata uma mensagem e devolve o corpo da resposta.
pub fn processar<D: Destino>(corpo: &[u8], d: &mut D) -> Vec<u8> {
    let msg: Mensagem = match serde_json::from_slice(corpo) {
        Ok(m) => m,
        Err(e) => return erro_json(&format!("mensagem invalida: {e}")),
    };
    if let Err(e) = msg.validar() {
        return erro_json(&e.to_string());
    }
    match msg.op {
        Operacao::Config => serde_json::to_vec(&RespostaConfig {
            v: VERSAO,
            catalogo_aprovado: d.catalogo_aprovado(),
            coleta: Coleta { saas: d.coleta_saas() },
        })
        .expect("serializa"),
        Operacao::Eventos => {
            let mut falha_io = false;
            for e in msg.eventos.unwrap_or_default() {
                let ev = Evento::novo(d.tenant(), d.dispositivo(), Origem::Extensao, &e.tipo, e.dados);
                // a extensao so envia saas.*; qualquer outra coisa (ou dado proibido) e rejeitada
                let ok = d.coleta_saas() && e.tipo.starts_with("saas.") && ev.validar().is_ok();
                // evento invalido e descartado em silencio (reenviar nao adianta); falha ao guardar
                // um evento valido vira erro, para a extensao manter o evento e tentar de novo
                if ok && d.aceitar(ev).is_err() {
                    falha_io = true;
                }
            }
            if falha_io {
                return erro_json("nao foi possivel guardar os eventos");
            }
            serde_json::to_vec(&RespostaEventos { v: VERSAO, ok: true }).expect("serializa")
        }
    }
}

/// Laco do host: le mensagens ate o EOF, respondendo a cada uma.
pub fn servir<R: Read, W: Write, D: Destino>(r: &mut R, w: &mut W, d: &mut D) -> io::Result<()> {
    while let Some(m) = ler_mensagem(r)? {
        escrever_mensagem(w, &processar(&m, d))?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::{json, Value};

    struct Falso {
        eventos: Vec<Evento>,
        saas: bool,
    }
    impl Destino for Falso {
        fn tenant(&self) -> &str { "betim" }
        fn dispositivo(&self) -> &str { "d-1" }
        fn catalogo_aprovado(&self) -> Vec<String> { vec!["exemplo.com.br".into()] }
        fn coleta_saas(&self) -> bool { self.saas }
        fn aceitar(&mut self, e: Evento) -> io::Result<()> { self.eventos.push(e); Ok(()) }
    }

    fn quadro(v: Value) -> Vec<u8> {
        let mut b = Vec::new();
        escrever_mensagem(&mut b, v.to_string().as_bytes()).unwrap();
        b
    }

    fn respostas(mut saida: &[u8]) -> Vec<Value> {
        let mut out = Vec::new();
        while let Some(m) = ler_mensagem(&mut saida).unwrap() {
            out.push(serde_json::from_slice(&m).unwrap());
        }
        out
    }

    #[test]
    fn quadro_tem_prefixo_de_4_bytes() {
        let b = quadro(json!({"v":1,"op":"config"}));
        assert_eq!(u32::from_ne_bytes(b[..4].try_into().unwrap()) as usize, b.len() - 4);
    }

    #[test]
    fn config_e_eventos_de_ponta_a_ponta() {
        let uso = json!({"dominio":"exemplo.com.br","contagem":3,"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"});
        let mut entrada = quadro(json!({"v":1,"op":"config"}));
        entrada.extend(quadro(json!({"v":1,"op":"eventos","eventos":[
            {"tipo":"saas.uso","dados":uso},
            {"tipo":"saas.uso","dados":{"dominio":"exemplo.com.br","contagem":1,"janela_inicio":"a","janela_fim":"b","url":"https://x"}},
            {"tipo":"inventario.hardware","dados":{}}]})));
        let mut d = Falso { eventos: vec![], saas: true };
        let mut saida = Vec::new();
        servir(&mut &entrada[..], &mut saida, &mut d).unwrap();
        let r = respostas(&saida);
        assert_eq!(r[0], json!({"v":1,"catalogo_aprovado":["exemplo.com.br"],"coleta":{"saas":true}}));
        assert_eq!(r[1], json!({"v":1,"ok":true}));
        assert_eq!(d.eventos.len(), 1);
        assert_eq!(d.eventos[0].origem, Origem::Extensao);
        assert_eq!(d.eventos[0].tenant, "betim");
    }

    #[test]
    fn coleta_desligada_rejeita_tudo() {
        let uso = json!({"dominio":"exemplo.com.br","contagem":3,"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"});
        let mut d = Falso { eventos: vec![], saas: false };
        let r: Value = serde_json::from_slice(&processar(
            json!({"v":1,"op":"eventos","eventos":[{"tipo":"saas.uso","dados":uso}]}).to_string().as_bytes(), &mut d)).unwrap();
        assert_eq!(r, json!({"v":1,"ok":true}));
    }

    #[test]
    fn mensagem_ruim_vira_erro_e_nao_derruba() {
        let mut d = Falso { eventos: vec![], saas: true };
        for ruim in [&b"nao e json"[..], br#"{"v":9,"op":"config"}"#, br#"{"v":1,"op":"eventos"}"#] {
            let r: Value = serde_json::from_slice(&processar(ruim, &mut d)).unwrap();
            assert!(r["erro"].is_string(), "{r}");
        }
    }

    #[test]
    fn tamanho_absurdo_e_recusado() {
        let b = (MAX_MENSAGEM + 1).to_ne_bytes();
        assert!(ler_mensagem(&mut &b[..]).is_err());
        assert!(ler_mensagem(&mut &b""[..]).unwrap().is_none());
    }
}
