// Package android: substituto da Beta. Devolve o serviço Android MIT sem as extensões ee/.
package android

import (
	"log/slog"

	"github.com/fleetdm/fleet/v4/server/fleet"
	"github.com/fleetdm/fleet/v4/server/mdm/android"
	"github.com/fleetdm/fleet/v4/server/mdm/android/service/androidmgmt"
)

type Service struct{ android.Service }

func NewService(svc android.Service, _ fleet.AndroidDatastore, _ fleet.Datastore, _ androidmgmt.Client, _ *slog.Logger) (*Service, error) {
	return &Service{svc}, nil
}
