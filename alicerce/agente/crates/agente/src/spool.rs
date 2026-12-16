//! Lado do agente para as mensagens nativas: o navegador inicia um processo `beta-agente-host` por
//! conexao, e esse processo deixa os eventos validados em um spool (`<dir_dados>/entrada/`).
//! O daemon recolhe o spool a cada ciclo de envio. Assim, o host e o daemon nunca abrem a fila ao mesmo tempo.
use crate::Config;
use contrato::Evento;
use std::fs;
use std::io;
use std::path::PathBuf;

/// Teto de arquivos pendentes no spool; acima disso o host recusa (a extensao tenta depois).
pub const MAX_ARQUIVOS: usize = 5000;

pub struct Spool {
    pub tenant: String,
    pub dispositivo: String,
    pub dir: PathBuf,
    pub catalogo: Vec<String>,
    pub coleta_saas: bool,
}

impl Spool {
    pub fn da_config(c: &Config) -> io::Result<Spool> {
        Ok(Spool {
            tenant: c.tenant.clone(),
            dispositivo: crate::nucleo::id_dispositivo(c)?,
            dir: c.dir_entrada(),
            catalogo: c.extensao.catalogo_aprovado.clone(),
            coleta_saas: c.extensao.coleta_saas,
        })
    }
}

impl nativo::Destino for Spool {
    fn tenant(&self) -> &str { &self.tenant }
    fn dispositivo(&self) -> &str { &self.dispositivo }
    fn catalogo_aprovado(&self) -> Vec<String> { self.catalogo.clone() }
    fn coleta_saas(&self) -> bool { self.coleta_saas }

    fn aceitar(&mut self, e: Evento) -> io::Result<()> {
        fs::create_dir_all(&self.dir)?;
        if fs::read_dir(&self.dir)?.count() >= MAX_ARQUIVOS {
            return Err(io::Error::other("spool cheio"));
        }
        // escreve em .tmp e renomeia, para o daemon nunca ler arquivo pela metade
        let tmp = self.dir.join(format!("{}.tmp", e.id));
        fs::write(&tmp, e.para_linha())?;
        fs::rename(&tmp, self.dir.join(format!("{}.ndj", e.id)))
    }
}
