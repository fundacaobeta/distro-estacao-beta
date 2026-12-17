// Package hostidentity: substituto da Beta. SCEP de identidade de host é Premium.
package hostidentity

import "github.com/fleetdm/fleet/v4/server/fleet"

func RegisterSCEP(...any) error { return fleet.ErrMissingLicense }
