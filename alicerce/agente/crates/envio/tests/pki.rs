//! PKI de teste gerada em memoria e gravada em diretorio temporario. Nunca versionada.
#![allow(dead_code)]
use rcgen::{BasicConstraints, CertificateParams, DnType, ExtendedKeyUsagePurpose, IsCa, KeyPair, SanType};
use std::net::{IpAddr, Ipv4Addr};
use std::path::{Path, PathBuf};

pub struct Pki {
    pub ca: PathBuf,
    pub servidor_cert: PathBuf,
    pub servidor_chave: PathBuf,
    pub cliente_cert: PathBuf,
    pub cliente_chave: PathBuf,
    /// Uma segunda CA, que nao assinou nada usado pelo servidor.
    pub outra_ca_cliente_cert: PathBuf,
    pub outra_ca_cliente_chave: PathBuf,
}

fn nova_ca(nome: &str) -> (rcgen::Certificate, KeyPair) {
    let k = KeyPair::generate().unwrap();
    let mut p = CertificateParams::new(vec![]).unwrap();
    p.is_ca = IsCa::Ca(BasicConstraints::Unconstrained);
    p.distinguished_name.push(DnType::CommonName, nome);
    (p.self_signed(&k).unwrap(), k)
}

fn folha(ca: &rcgen::Certificate, ck: &KeyPair, cn: &str, eku: ExtendedKeyUsagePurpose) -> (String, String) {
    let k = KeyPair::generate().unwrap();
    let mut p = CertificateParams::new(vec!["localhost".to_string()]).unwrap();
    p.subject_alt_names.push(SanType::IpAddress(IpAddr::V4(Ipv4Addr::LOCALHOST)));
    p.distinguished_name.push(DnType::CommonName, cn);
    p.extended_key_usages = vec![eku];
    let c = p.signed_by(&k, ca, ck).unwrap();
    (c.pem(), k.serialize_pem())
}

fn grava(d: &Path, nome: &str, t: &str) -> PathBuf {
    let p = d.join(nome);
    std::fs::write(&p, t).unwrap();
    p
}

pub fn gerar(d: &Path) -> Pki {
    let (ca, ck) = nova_ca("CA de teste");
    let (sc, sk) = folha(&ca, &ck, "servidor de teste", ExtendedKeyUsagePurpose::ServerAuth);
    let (cc, cck) = folha(&ca, &ck, "dispositivo de teste", ExtendedKeyUsagePurpose::ClientAuth);
    let (ca2, ck2) = nova_ca("outra CA de teste");
    let (oc, ok) = folha(&ca2, &ck2, "intruso", ExtendedKeyUsagePurpose::ClientAuth);
    Pki {
        ca: grava(d, "ca.pem", &ca.pem()),
        servidor_cert: grava(d, "servidor.pem", &sc),
        servidor_chave: grava(d, "servidor.key", &sk),
        cliente_cert: grava(d, "cliente.pem", &cc),
        cliente_chave: grava(d, "cliente.key", &cck),
        outra_ca_cliente_cert: grava(d, "intruso.pem", &oc),
        outra_ca_cliente_chave: grava(d, "intruso.key", &ok),
    }
}
