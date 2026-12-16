//! Coletores multiplataforma. Hardware e saude usam `sysinfo` (MIT); o inventario de software
//! fica atras da trait `InventarioSoftware`, com uma implementacao por sistema.
pub mod hardware;
pub mod saude;
pub mod software;
pub mod x86;

pub use hardware::hardware;
pub use saude::{Acumulador, Amostrador};
pub use software::{inventario_do_sistema, InventarioSoftware};
