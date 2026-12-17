// Package hostidentity: substituto da Beta (MIT) para ee/orbit/pkg/hostidentity. A identidade de host por
// certificado SCEP com chave no TPM está desligada: Setup sempre falha, e o orbit só chama Setup quando a
// flag --fleet-managed-host-identity-certificate está ligada (o pacote da Beta nunca a liga).
package hostidentity

import (
	"context"
	"crypto/x509"

	"github.com/fleetdm/fleet/v4/semee/orbit/pkg/securehw"
	"github.com/rs/zerolog"
)

type Credentials struct {
	Certificate     *x509.Certificate
	SecureHWKey     securehw.Key
	CertificatePath string
}

func (c *Credentials) Close() {}

func Setup(
	_ context.Context, _, _, _, _, _ string, _ bool, _ zerolog.Logger, _ func(reason string),
) (*Credentials, error) {
	return nil, securehw.ErrSecureHWUnavailable{
		Message: "identidade de host por certificado e TPM desligada nesta compilação da Beta (sem ee/)",
	}
}
