//! Nivel de microarquitetura x86-64 (v1 a v4), conforme os niveis do psABI.

/// Presenca das extensoes que definem cada nivel.
#[derive(Default, Clone, Copy, Debug)]
pub struct Recursos {
    // v2
    pub cmpxchg16b: bool,
    pub popcnt: bool,
    pub sse3: bool,
    pub ssse3: bool,
    pub sse41: bool,
    pub sse42: bool,
    // v3
    pub avx: bool,
    pub avx2: bool,
    pub bmi1: bool,
    pub bmi2: bool,
    pub f16c: bool,
    pub fma: bool,
    pub lzcnt: bool,
    pub movbe: bool,
    pub xsave: bool,
    // v4
    pub avx512f: bool,
    pub avx512bw: bool,
    pub avx512cd: bool,
    pub avx512dq: bool,
    pub avx512vl: bool,
}

/// Calcula o nivel (1 a 4) a partir dos recursos.
pub fn nivel(r: &Recursos) -> u8 {
    let v2 = r.cmpxchg16b && r.popcnt && r.sse3 && r.ssse3 && r.sse41 && r.sse42;
    let v3 = v2 && r.avx && r.avx2 && r.bmi1 && r.bmi2 && r.f16c && r.fma && r.lzcnt && r.movbe && r.xsave;
    let v4 = v3 && r.avx512f && r.avx512bw && r.avx512cd && r.avx512dq && r.avx512vl;
    match (v2, v3, v4) {
        (_, _, true) => 4,
        (_, true, _) => 3,
        (true, _, _) => 2,
        _ => 1,
    }
}

/// Nivel da CPU em que o agente roda; `None` fora de x86-64.
#[cfg(target_arch = "x86_64")]
pub fn nivel_local() -> Option<u8> {
    let r = Recursos {
        cmpxchg16b: is_x86_feature_detected!("cmpxchg16b"),
        popcnt: is_x86_feature_detected!("popcnt"),
        sse3: is_x86_feature_detected!("sse3"),
        ssse3: is_x86_feature_detected!("ssse3"),
        sse41: is_x86_feature_detected!("sse4.1"),
        sse42: is_x86_feature_detected!("sse4.2"),
        avx: is_x86_feature_detected!("avx"),
        avx2: is_x86_feature_detected!("avx2"),
        bmi1: is_x86_feature_detected!("bmi1"),
        bmi2: is_x86_feature_detected!("bmi2"),
        f16c: is_x86_feature_detected!("f16c"),
        fma: is_x86_feature_detected!("fma"),
        lzcnt: is_x86_feature_detected!("lzcnt"),
        movbe: is_x86_feature_detected!("movbe"),
        xsave: is_x86_feature_detected!("xsave"),
        avx512f: is_x86_feature_detected!("avx512f"),
        avx512bw: is_x86_feature_detected!("avx512bw"),
        avx512cd: is_x86_feature_detected!("avx512cd"),
        avx512dq: is_x86_feature_detected!("avx512dq"),
        avx512vl: is_x86_feature_detected!("avx512vl"),
    };
    Some(nivel(&r))
}

#[cfg(not(target_arch = "x86_64"))]
pub fn nivel_local() -> Option<u8> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn niveis() {
        let mut r = Recursos::default();
        assert_eq!(nivel(&r), 1);
        r.cmpxchg16b = true; r.popcnt = true; r.sse3 = true; r.ssse3 = true; r.sse41 = true; r.sse42 = true;
        assert_eq!(nivel(&r), 2);
        r.avx = true; r.avx2 = true; r.bmi1 = true; r.bmi2 = true; r.f16c = true; r.fma = true;
        r.lzcnt = true; r.movbe = true; r.xsave = true;
        assert_eq!(nivel(&r), 3);
        r.avx512f = true; r.avx512bw = true; r.avx512cd = true; r.avx512dq = true;
        assert_eq!(nivel(&r), 3, "falta avx512vl");
        r.avx512vl = true;
        assert_eq!(nivel(&r), 4);
        r.popcnt = false;
        assert_eq!(nivel(&r), 1, "sem v2 nao ha v3");
    }
}
