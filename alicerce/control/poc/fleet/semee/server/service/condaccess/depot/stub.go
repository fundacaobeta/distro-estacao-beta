// Package depot: substituto da Beta. Depósito SCEP de identidade/acesso condicional é Premium.
package depot

import (
	"github.com/fleetdm/fleet/v4/server/fleet"
	scep_depot "github.com/fleetdm/fleet/v4/server/mdm/scep/depot"
)

func NewConditionalAccessSCEPDepot(...any) (scep_depot.Depot, error) { return nil, fleet.ErrMissingLicense }
