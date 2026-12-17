// Package licensing: substituto da Beta. O build sem ee/ é sempre Free e recusa chave de licença.
package licensing

import (
	"errors"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

func LoadLicense(chave string) (*fleet.LicenseInfo, error) {
	if chave != "" {
		return nil, errors.New("build Beta sem ee/: chave de licença não suportada")
	}
	return &fleet.LicenseInfo{Tier: fleet.TierFree}, nil
}
