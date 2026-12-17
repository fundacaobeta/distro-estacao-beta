// Package googlecas: substituto da Beta. Autoridade certificadora externa é Premium; tudo devolve ErrMissingLicense.
package googlecas

import (
	"context"
	"log/slog"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

type Service struct{}
type Opt func(*Service)

func WithLogger(*slog.Logger) Opt { return func(*Service) {} }
var _ = context.Background
var _ = fleet.ErrMissingLicense

func NewService(...Opt) *Service { return &Service{} }
