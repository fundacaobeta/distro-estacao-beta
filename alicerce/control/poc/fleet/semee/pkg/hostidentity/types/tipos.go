// Package types: substituto da Beta (MIT) para ee/pkg/hostidentity/types. Só o formato da linha
// da tabela host_identity_scep_certificates, para o datastore MIT compilar. Nenhum código ee/.
package types

import "time"

type HostIdentityCertificate struct {
	SerialNumber  uint64    `db:"serial"`
	CommonName    string    `db:"name"`
	HostID        *uint     `db:"host_id"`
	NotValidAfter time.Time `db:"not_valid_after"`
	PublicKeyRaw  []byte    `db:"public_key_raw"`
	CreatedAt     time.Time `db:"created_at"`
}
