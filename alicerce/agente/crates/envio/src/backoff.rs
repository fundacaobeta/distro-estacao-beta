use std::time::Duration;

/// Backoff exponencial com limite e jitter de ate 20%.
#[derive(Clone, Debug)]
pub struct Backoff {
    min: Duration,
    max: Duration,
    atual: Duration,
}

impl Backoff {
    pub fn novo(min: Duration, max: Duration) -> Self {
        Backoff { min, max, atual: min }
    }

    /// Espera a usar apos uma falha; dobra a proxima, ate `max`.
    pub fn proximo(&mut self) -> Duration {
        let base = self.atual;
        self.atual = (self.atual * 2).min(self.max);
        let ns = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.subsec_nanos())
            .unwrap_or(0);
        let jitter = base.mul_f64((ns % 1000) as f64 / 1000.0 * 0.2);
        (base + jitter).min(self.max + self.max / 5)
    }

    pub fn zerar(&mut self) {
        self.atual = self.min;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dobra_ate_o_limite_e_zera() {
        let mut b = Backoff::novo(Duration::from_secs(1), Duration::from_secs(8));
        for base in [1.0, 2.0, 4.0, 8.0, 8.0] {
            let e = b.proximo().as_secs_f64();
            assert!(e >= base && e <= base * 1.2 + 1e-9, "esperava ~{base}s com jitter de ate 20%, veio {e}");
        }
        b.zerar();
        assert!(b.proximo() < Duration::from_millis(1300));
    }
}
