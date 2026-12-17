// Package httpsig: substituto da Beta. Assinatura HTTP com certificado de host é Premium.
// VerifyHostIdentity falha fechado: um host que diga ter certificado é recusado.
package httpsig

import (
	"context"
	"log/slog"
	"net/http"

	"github.com/fleetdm/fleet/v4/semee/pkg/hostidentity/types"
	"github.com/fleetdm/fleet/v4/server/fleet"
)

type MiddlewareFunc func(http.Handler) http.Handler

func Middleware(fleet.Datastore, bool, *slog.Logger) (MiddlewareFunc, error) {
	return nil, fleet.ErrMissingLicense
}
func FromContext(context.Context) (types.HostIdentityCertificate, bool) {
	return types.HostIdentityCertificate{}, false
}
func IsSigAuthEndpoint(string) bool { return false }
func VerifyHostIdentity(context.Context, fleet.Datastore, *fleet.Host) error {
	return fleet.ErrMissingLicense
}
