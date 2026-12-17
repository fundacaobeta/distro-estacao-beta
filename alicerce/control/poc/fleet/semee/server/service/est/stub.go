// Package est: substituto da Beta. Autoridade certificadora externa é Premium; tudo devolve ErrMissingLicense.
package est

import (
	"context"
	"log/slog"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

type Service struct{}
type Opt func(*Service)

func WithLogger(*slog.Logger) Opt { return func(*Service) {} }
func NewService(...Opt) fleet.ESTService { return &Service{} }
func (*Service) ValidateESTURL(context.Context, fleet.ESTProxyCA) error { return fleet.ErrMissingLicense }
func (*Service) GetCertificate(context.Context, fleet.ESTProxyCA, string) (*fleet.ESTCertificate, error) {
	return nil, fleet.ErrMissingLicense
}
