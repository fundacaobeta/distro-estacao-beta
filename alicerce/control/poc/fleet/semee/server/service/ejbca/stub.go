// Package ejbca: substituto da Beta. Autoridade certificadora externa é Premium; tudo devolve ErrMissingLicense.
package ejbca

import (
	"context"
	"log/slog"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

type Service struct{}
type Opt func(*Service)

func WithLogger(*slog.Logger) Opt { return func(*Service) {} }
func NewService(...Opt) fleet.EJBCAService { return &Service{} }
func (*Service) VerifyConnection(context.Context, fleet.EJBCA) error { return fleet.ErrMissingLicense }
func (*Service) GetCertificate(context.Context, fleet.EJBCA) (*fleet.EJBCACertificate, error) {
	return nil, fleet.ErrMissingLicense
}
