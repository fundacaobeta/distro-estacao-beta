// Proxy TLS de laboratório: https://localhost:8443 -> http://localhost:8412 (certificado autoassinado gerado na hora).
// Motivo: o painel do Fleet só guarda o token de sessão em cookie "__Host-token" (exige https); em http o login SSO
// volta para /login (ESTUDO.md §14). Em produção o TLS vem do servidor Fleet ou do proxy do tenant.
package main

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"log"
	"math/big"
	"net/http"
	"net/http/httputil"
	"net/url"
	"time"
)

func main() {
	k, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	t := &x509.Certificate{SerialNumber: big.NewInt(1), Subject: pkix.Name{CommonName: "localhost"}, DNSNames: []string{"localhost"},
		NotBefore: time.Now().Add(-time.Hour), NotAfter: time.Now().Add(24 * time.Hour), KeyUsage: x509.KeyUsageDigitalSignature, ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth}}
	der, err := x509.CreateCertificate(rand.Reader, t, t, &k.PublicKey, k)
	if err != nil {
		log.Fatal(err)
	}
	u, _ := url.Parse("http://localhost:8412")
	s := &http.Server{Addr: "127.0.0.1:8443", Handler: httputil.NewSingleHostReverseProxy(u),
		TLSConfig: &tls.Config{Certificates: []tls.Certificate{{Certificate: [][]byte{der}, PrivateKey: k}}}}
	log.Fatal(s.ListenAndServeTLS("", ""))
}
