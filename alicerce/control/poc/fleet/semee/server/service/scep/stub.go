// Package scep: substituto da Beta. Proxy SCEP/NDES é Premium.
package scep

import (
	"context"
	"log/slog"
	"time"

	"github.com/fleetdm/fleet/v4/server/fleet"
	scepserver "github.com/fleetdm/fleet/v4/server/mdm/scep/server"
)

type config struct{}
type proxy struct{}

func NewSCEPConfigService(*slog.Logger, *time.Duration) fleet.SCEPConfigService { return config{} }
func NewSCEPProxyService(fleet.Datastore, *slog.Logger, *time.Duration) scepserver.ServiceWithIdentifier {
	return proxy{}
}
func IsTerminalNDESChallengeError(error) bool           { return false }
func NDESChallengeErrorToDetail(err error) string       { return err.Error() }
func NDESChallengeErrorToScriptDetail(err error) string { return err.Error() }

func (config) ValidateNDESSCEPAdminURL(context.Context, fleet.NDESSCEPProxyCA) error { return fleet.ErrMissingLicense }
func (config) GetNDESSCEPChallenge(context.Context, fleet.NDESSCEPProxyCA) (string, error) {
	return "", fleet.ErrMissingLicense
}
func (config) ValidateSCEPURL(context.Context, string) error { return fleet.ErrMissingLicense }
func (config) ValidateSmallstepChallengeURL(context.Context, fleet.SmallstepSCEPProxyCA) error {
	return fleet.ErrMissingLicense
}
func (config) GetSmallstepSCEPChallenge(context.Context, fleet.SmallstepSCEPProxyCA) (string, error) {
	return "", fleet.ErrMissingLicense
}
func (proxy) GetCACaps(context.Context, string) ([]byte, error)              { return nil, fleet.ErrMissingLicense }
func (proxy) GetCACert(context.Context, string, string) ([]byte, int, error) { return nil, 0, fleet.ErrMissingLicense }
func (proxy) PKIOperation(context.Context, []byte, string) ([]byte, error)   { return nil, fleet.ErrMissingLicense }
func (proxy) GetNextCACert(context.Context) ([]byte, error)                  { return nil, fleet.ErrMissingLicense }
