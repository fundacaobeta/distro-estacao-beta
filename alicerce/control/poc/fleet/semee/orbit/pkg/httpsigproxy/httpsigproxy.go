// Package httpsig: substituto da Beta (MIT) para ee/orbit/pkg/httpsigproxy. O proxy local que assina as
// requisições HTTP (RFC 9421) está desligado: NewProxy sempre falha.
package httpsig

import (
	"errors"
	"net/url"

	"github.com/remitly-oss/httpsig-go"
)

type Proxy struct {
	ParsedURL       *url.URL
	CertificatePath string
}

func NewProxy(_ string, _ string, _ string, _ bool, _ *httpsig.Signer) (*Proxy, error) {
	return nil, errors.New("proxy de assinatura HTTP desligado nesta compilação da Beta (sem ee/)")
}

func (p *Proxy) Serve() error { return errors.New("proxy desligado") }
func (p *Proxy) Close() error { return nil }
