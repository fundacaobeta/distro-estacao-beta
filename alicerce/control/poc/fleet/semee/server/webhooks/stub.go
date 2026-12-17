// Package webhooks: substituto da Beta. Usa o mapeador MIT de vulnerabilidades.
package webhooks

import fleetwebhooks "github.com/fleetdm/fleet/v4/server/webhooks"

func NewMapper() fleetwebhooks.VulnMapper { return fleetwebhooks.NewMapper() }
