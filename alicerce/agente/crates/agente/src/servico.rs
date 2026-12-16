//! Windows Service (`windows-service`). Registre com `empacotamento/windows/instalar-servico.ps1`.
use agente::{Agente, Config};
use std::ffi::OsString;
use std::sync::mpsc;
use std::sync::Mutex;
use std::time::Duration;
use windows_service::service::{
    ServiceControl, ServiceControlAccept, ServiceExitCode, ServiceState, ServiceStatus, ServiceType,
};
use windows_service::service_control_handler::{self, ServiceControlHandlerResult};
use windows_service::{define_windows_service, service_dispatcher};

const NOME: &str = "BetaAgente";
static CONFIG: Mutex<Option<Config>> = Mutex::new(None);

define_windows_service!(ffi_servico, servico_main);

pub fn rodar(cfg: Config) -> Result<(), windows_service::Error> {
    *CONFIG.lock().unwrap() = Some(cfg);
    service_dispatcher::start(NOME, ffi_servico)
}

fn servico_main(_args: Vec<OsString>) {
    let _ = executar();
}

fn executar() -> Result<(), windows_service::Error> {
    let (tx, rx) = mpsc::channel::<()>();
    let handler = move |ev| match ev {
        ServiceControl::Stop | ServiceControl::Shutdown => {
            let _ = tx.send(());
            ServiceControlHandlerResult::NoError
        }
        ServiceControl::Interrogate => ServiceControlHandlerResult::NoError,
        _ => ServiceControlHandlerResult::NotImplemented,
    };
    let status = service_control_handler::register(NOME, handler)?;
    let estado = |s: ServiceState, aceita: ServiceControlAccept| ServiceStatus {
        service_type: ServiceType::OWN_PROCESS,
        current_state: s,
        controls_accepted: aceita,
        exit_code: ServiceExitCode::Win32(0),
        checkpoint: 0,
        wait_hint: Duration::default(),
        process_id: None,
    };
    status.set_service_status(estado(ServiceState::Running, ServiceControlAccept::STOP | ServiceControlAccept::SHUTDOWN))?;
    let cfg = CONFIG.lock().unwrap().take();
    if let Some(cfg) = cfg {
        match Agente::novo(cfg) {
            Ok(mut a) => a.executar(rx),
            Err(e) => eprintln!("{e}"),
        }
    }
    status.set_service_status(estado(ServiceState::Stopped, ServiceControlAccept::empty()))?;
    Ok(())
}
