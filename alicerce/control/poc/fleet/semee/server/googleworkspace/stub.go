// Package googleworkspace: substituto da Beta. Diretório Google Workspace é Premium.
package googleworkspace

import (
	"context"
	"log/slog"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

type Limits struct{ MaxUsers, MaxGroups, MaxGroupMembers, MaxGroupMemberships int }

func NewDirectoryFactory(Limits) func(context.Context, *fleet.GoogleWorkspaceIntegration, *slog.Logger) (fleet.GoogleWorkspaceDirectory, error) {
	return func(context.Context, *fleet.GoogleWorkspaceIntegration, *slog.Logger) (fleet.GoogleWorkspaceDirectory, error) {
		return nil, fleet.ErrMissingLicense
	}
}
