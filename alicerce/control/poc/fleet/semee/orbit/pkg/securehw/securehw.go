// Package securehw: substituto da Beta (MIT) para ee/orbit/pkg/securehw. Mantém só os tipos que o orbit
// MIT referencia. Não há acesso a TPM: nenhuma chave é criada e nenhuma assinatura é feita.
package securehw

import "crypto"

type Key interface {
	HTTPSigner() (HTTPSigner, error)
	Public() (crypto.PublicKey, error)
	Close() error
}

type HTTPSigner interface {
	crypto.Signer
	ECCAlgorithm() ECCAlgorithm
}

type ECCAlgorithm int

const (
	ECCAlgorithmP256 ECCAlgorithm = iota + 1
	ECCAlgorithmP384
)

// ErrSecureHWUnavailable é devolvido sempre que o orbit pede identidade de host por hardware.
type ErrSecureHWUnavailable struct{ Message string }

func (e ErrSecureHWUnavailable) Error() string {
	if e.Message != "" {
		return e.Message
	}
	return "hardware seguro indisponível nesta compilação da Beta"
}
