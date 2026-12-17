// Package service: substituto da Beta para ee/server/service. Só é chamado com licença Premium,
// que este build nunca carrega. As migrações de software Premium viram no-op.
package service

import (
	"context"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

func NewService(_ ...any) (fleet.Service, error) { return nil, fleet.ErrMissingLicense }
func AutoUpdateFleetMaintainedApps(context.Context, ...any) error      { return nil }
func ReconcileAppStoreAppConfigurations(context.Context, ...any) error { return nil }
func UninstallSoftwareMigration(context.Context, ...any) error         { return nil }
func UpgradeCodeMigration(context.Context, ...any) error               { return nil }
