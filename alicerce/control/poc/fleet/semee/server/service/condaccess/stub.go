// Package condaccess: substituto da Beta. Acesso condicional é Premium.
package condaccess

import (
	"context"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

func RegisterIdP(...any) error                   { return fleet.ErrMissingLicense }
func RegisterSCEP(context.Context, ...any) error { return fleet.ErrMissingLicense }
