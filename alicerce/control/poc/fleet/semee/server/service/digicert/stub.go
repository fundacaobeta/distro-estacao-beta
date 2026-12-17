// Package digicert: substituto da Beta. Autoridade certificadora externa é Premium; tudo devolve ErrMissingLicense.
package digicert

import (
	"context"
	"log/slog"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

type Service struct{}
type Opt func(*Service)

func WithLogger(*slog.Logger) Opt { return func(*Service) {} }
func NewService(...Opt) fleet.DigiCertService { return &Service{} }
func (*Service) VerifyProfileID(context.Context, fleet.DigiCertCA) error { return fleet.ErrMissingLicense }
func (*Service) GetCertificate(context.Context, fleet.DigiCertCA) (*fleet.DigiCertCertificate, error) {
	return nil, fleet.ErrMissingLicense
}
